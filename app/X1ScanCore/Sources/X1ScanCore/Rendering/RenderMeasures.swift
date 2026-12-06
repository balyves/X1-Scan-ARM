// SPDX-License-Identifier: MIT
import Foundation
import X1Image

/// The histogram of the rendered image (lot 3c, step A): the pixels as
/// exported (conversion, tones, colour), binned on their sRGB-encoded value,
/// as an 8-bit export shows them, so that the shadows are not crowded into
/// the first bins. Four channels: R, G, B and the luminance (Rec. 709
/// weights on linear light, then encoded).
public enum RenderedHistogram {
    /// Bin of each linear 16-bit value: the top 8 bits of its encoded value.
    static let encodedBin: [UInt8] = (0...65_535).map { (value: Int) -> UInt8 in
        let encoded = FilmMath.srgbEncode(Double(value) / 65_535)
        return UInt8(min(Int(encoded * 256), 255))
    }

    /// Rec. 709 luminance weights on linear light, as the colour of lot 3b uses.
    static let luminanceWeights = (red: 0.2126, green: 0.7152, blue: 0.0722)

    /// Counts every pixel of `samples` (linear RGB 16-bit, interleaved).
    public static func make(_ samples: [UInt16]) -> Histogram {
        var red = [Int](repeating: 0, count: Histogram.binCount)
        var green = red, blue = red, luminance = red
        let end = samples.count - samples.count % 3
        let w = luminanceWeights
        samples.withUnsafeBufferPointer { s in
            encodedBin.withUnsafeBufferPointer { bin in
                var i = 0
                while i < end {
                    let r = s[i], g = s[i + 1], b = s[i + 2]
                    red[Int(bin[Int(r)])] += 1
                    green[Int(bin[Int(g)])] += 1
                    blue[Int(bin[Int(b)])] += 1
                    let y = w.red * Double(r) + w.green * Double(g) + w.blue * Double(b)
                    luminance[Int(bin[min(Int(y.rounded()), 65_535)])] += 1
                    i += 3
                }
            }
        }
        return Histogram(bins: [red, green, blue, luminance], pixelCount: end / 3)
    }
}

/// The pixels the rendered histogram counts (lot 3c, step A): those of the
/// frame on a regular grid, at most `maximumPixels`, so that a setting
/// moved on a large scan costs the same as on a preview, whatever the zoom.
public enum RenderSample {
    /// 262 144 (512 × 512): enough for 256 bins; the CI's virtual GPU took
    /// minutes for a million (2026-12-06).
    public static let maximumPixels = 262_144

    /// The pixels of `region` (nil: the whole image) of `samples` (RGB
    /// interleaved, `width` per row; the rows received so far), one every
    /// `step` in both directions, RGB interleaved.
    public static func extract(_ samples: [UInt16], width: Int, region: PixelRect?,
                               maximumPixels: Int = RenderSample.maximumPixels) -> [UInt16] {
        guard width > 0 else { return [] }
        let rows = samples.count / (width * 3)
        let area = region ?? PixelRect(x: 0, y: 0, width: width, height: rows)
        let left = min(max(area.x, 0), width), right = min(max(area.x + area.width, left), width)
        let top = min(max(area.y, 0), rows), bottom = min(max(area.y + area.height, top), rows)
        guard right > left, bottom > top else { return [] }
        let count = Double(right - left) * Double(bottom - top)
        let step = max(1, Int((count / Double(max(maximumPixels, 1))).squareRoot().rounded(.up)))
        var out: [UInt16] = []
        out.reserveCapacity(((right - left + step - 1) / step) * ((bottom - top + step - 1) / step) * 3)
        samples.withUnsafeBufferPointer { s in
            var y = top
            while y < bottom {
                var x = left
                while x < right {
                    let i = (y * width + x) * 3
                    out.append(s[i])
                    out.append(s[i + 1])
                    out.append(s[i + 2])
                    x += step
                }
                y += step
            }
        }
        return out
    }
}

/// The shares of pixels the rendering clips (lot 3c, step A): rendered
/// to 0 (black) or to 65 535 (white), in the channel most clipped. The one
/// source of the clipped shares of the histogram and of Develop › Tones ›
/// Range (user's request of 2026-12-04: both must agree), measured on the
/// pixels Auto measured its levels on (`LevelHistograms.pixels`), with every
/// setting: the range, the soft ends, the tones and the colour.
public enum RenderClipping {
    public struct Shares: Sendable, Hashable {
        public var black: Double
        public var white: Double

        public init(black: Double, white: Double) {
            self.black = black
            self.white = white
        }
    }

    /// The shares of `rendered` (RGB 16-bit interleaved) at 0 and at 65 535,
    /// each the largest of the three channels; nil without a pixel.
    public static func shares(of rendered: [UInt16]) -> Shares? {
        let count = rendered.count / 3
        guard count > 0 else { return nil }
        var low = [0, 0, 0], high = [0, 0, 0]
        rendered.withUnsafeBufferPointer { s in
            for i in 0..<(count * 3) {
                let value = s[i]
                if value == 0 { low[i % 3] += 1 } else if value == 65_535 { high[i % 3] += 1 }
            }
        }
        let n = Double(count)
        return Shares(black: Double(low.max() ?? 0) / n, white: Double(high.max() ?? 0) / n)
    }

    /// The shares `parameters` (developed) clip among the pixels Auto
    /// measured; nil without a conversion or without those pixels. On the
    /// GPU when `engine` is given and works, otherwise the CPU reference.
    public static func shares(_ parameters: ConversionParameters,
                              engine: RenderEngine? = RenderEngine.shared) -> Shares? {
        guard parameters.mode != .off, let pixels = parameters.histograms?.pixels, !pixels.isEmpty else { return nil }
        return shares(of: RenderMeasures.render(pixels, parameters: parameters, engine: engine))
    }
}

/// What the Information area measures on the rendering, together (lot 3c).
public enum RenderMeasures {
    /// `samples` (RGB 16-bit interleaved, any length) rendered with
    /// `parameters`: by the GPU kernel when `engine` works, otherwise by the
    /// CPU reference (`ConversionCPU`), as `Conversion.render`.
    public static func render(_ samples: [UInt16], parameters: ConversionParameters,
                              engine: RenderEngine? = RenderEngine.shared) -> [UInt16] {
        guard parameters.mode != .off else { return samples }
        if let engine, let converted = engine.convert(samples, parameters: parameters) { return converted }
        let image = RGB16Image(width: samples.count / 3, height: 1, samples: Array(samples.prefix(samples.count / 3 * 3)))
        return ConversionCPU.render(image, parameters: parameters).samples
    }

    /// The rendered histogram of `sample` (`RenderSample`) and the clipped
    /// shares (`RenderClipping`); `parameters` nil: no conversion, the
    /// sample counted as it is and no shares.
    public static func measure(sample: [UInt16], parameters: ConversionParameters?,
                               engine: RenderEngine? = RenderEngine.shared) -> (histogram: Histogram, clipping: RenderClipping.Shares?) {
        guard let parameters, parameters.mode != .off else { return (RenderedHistogram.make(sample), nil) }
        let rendered = render(sample, parameters: parameters, engine: engine)
        return (RenderedHistogram.make(rendered), RenderClipping.shares(parameters, engine: engine))
    }
}
