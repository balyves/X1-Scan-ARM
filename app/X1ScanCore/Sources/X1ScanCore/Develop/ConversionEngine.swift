// SPDX-License-Identifier: MIT
import Foundation
import X1Image

/// What every pixel of a conversion needs, resolved once per image (lot 3a):
/// the mode, the base, and the provisional levels. The GPU kernel and the
/// CPU reference (`ConversionCPU`) read the same values, so that the screen
/// and the export agree.
public struct ConversionParameters: Sendable, Hashable {
    public enum Mode: Int32, Sendable, Hashable {
        /// No conversion: the scanner's values as they are.
        case off = 0
        case positive = 1
        case colorNegative = 2
        case blackAndWhiteNegative = 3
    }

    public var mode: Mode
    /// Base transmissions, R, G, B (negatives); 1 1 1 otherwise.
    public var base: [Double]
    /// Working values mapped to black and to white, per channel: the
    /// transmission for a positive, the density above the base for a negative.
    public var low: [Double]
    public var high: [Double]

    public init(mode: Mode, base: [Double] = [1, 1, 1], low: [Double] = [0, 0, 0], high: [Double] = [1, 1, 1]) {
        self.mode = mode
        self.base = base
        self.low = low
        self.high = high
    }

    public static let off = ConversionParameters(mode: .off)

    /// The working value of channel `c` of a pixel of transmissions `t` (0...1).
    @inline(__always)
    public func working(_ t: (Double, Double, Double), channel c: Int) -> Double {
        switch mode {
        case .off, .positive:
            return c == 0 ? t.0 : c == 1 ? t.1 : t.2
        case .colorNegative:
            let value = c == 0 ? t.0 : c == 1 ? t.1 : t.2
            return log10(base[c] / FilmMath.clampTransmission(value))
        case .blackAndWhiteNegative:
            let mean = (t.0 + t.1 + t.2) / 3
            let baseMean = (base[0] + base[1] + base[2]) / 3
            return log10(baseMean / FilmMath.clampTransmission(mean))
        }
    }

    /// The converted pixel, linear 0...1 (CPU reference of the GPU kernel).
    ///
    /// Negatives: density above the base, stretched between `low` and `high`,
    /// read as an sRGB-encoded value and decoded to linear. Positives: the
    /// transmission stretched linearly. **Provisional** starting point (lot
    /// 3a): the tones and Auto of lot 3b replace the stretch.
    public func apply(_ t: (Double, Double, Double)) -> (Double, Double, Double) {
        guard mode != .off else { return t }
        var out = (0.0, 0.0, 0.0)
        for c in 0..<3 {
            let span = max(high[c] - low[c], 1e-6)
            let n = min(max((working(t, channel: c) - low[c]) / span, 0), 1)
            let value = mode == .positive ? n : FilmMath.srgbDecode(n)
            switch c {
            case 0: out.0 = value
            case 1: out.1 = value
            default: out.2 = value
            }
        }
        return out
    }
}

/// The automatic measures of the conversion (lot 3a): the analysis area,
/// the estimated base, the provisional levels.
public enum ConversionAnalysis {
    /// Samples at or above this value in any channel are left out of the
    /// estimated base: light passing beside the film, perforations, slits of
    /// the holder (user's decision of 2026-11-29). About 95 % of full scale.
    public static let saturationLimit: UInt16 = 62_258
    /// Fraction of the brightest pixels averaged into the estimated base.
    public static let baseFraction = 0.001
    /// At most this many pixels are read by a measure (a regular grid).
    public static let analysisPixels = 1_000_000

    /// The area the levels are measured on: `frame` (the crop, in source
    /// pixels; nil: the whole image) shrunk by `margin` of its width and height on each side.
    public static func analysisRegion(width: Int, height: Int, frame: PixelRect?, margin: Double) -> PixelRect {
        let area = frame ?? PixelRect(x: 0, y: 0, width: width, height: height)
        let m = min(max(margin, 0), 0.45)
        let dx = Int((Double(area.width) * m).rounded()), dy = Int((Double(area.height) * m).rounded())
        let x0 = max(area.x + dx, 0), y0 = max(area.y + dy, 0)
        let x1 = min(area.x + area.width - dx, width), y1 = min(area.y + area.height - dy, height)
        guard x1 > x0, y1 > y0 else { return PixelRect(x: max(min(area.x, width - 1), 0), y: max(min(area.y, height - 1), 0), width: 1, height: 1) }
        return PixelRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
    }

    /// The step of the regular grid that reads at most `analysisPixels` of `region`.
    static func step(for region: PixelRect) -> Int {
        let count = Double(region.width) * Double(region.height)
        return max(1, Int((count / Double(analysisPixels)).squareRoot().rounded(.up)))
    }

    /// The base of a negative estimated from the whole image: the mean of the
    /// brightest `baseFraction` of the pixels, leaving out those near
    /// saturation. The clear edge of the film, when it is in the image, is
    /// what passes the most light. Nil when no pixel qualifies.
    public static func estimateBase(_ image: RGB16Image) -> [Double]? {
        let region = PixelRect(x: 0, y: 0, width: image.width, height: image.height)
        let step = step(for: region)
        var sums: [Int] = []
        var pixels: [Int] = []
        image.samples.withUnsafeBufferPointer { s in
            var y = 0
            while y < image.height {
                var x = 0
                while x < image.width {
                    let i = (y * image.width + x) * 3
                    let r = s[i], g = s[i + 1], b = s[i + 2]
                    if r < saturationLimit && g < saturationLimit && b < saturationLimit {
                        sums.append(Int(r) + Int(g) + Int(b))
                        pixels.append(i)
                    }
                    x += step
                }
                y += step
            }
        }
        guard !sums.isEmpty else { return nil }
        let keep = max(1, Int((Double(sums.count) * baseFraction).rounded(.up)))
        let threshold = sums.sorted(by: >)[keep - 1]
        var total = [0.0, 0.0, 0.0]
        var count = 0
        for (sum, i) in zip(sums, pixels) where sum >= threshold {
            for c in 0..<3 { total[c] += Double(image.samples[i + c]) / 65_535 }
            count += 1
        }
        guard count > 0, total.allSatisfy({ $0 > 0 }) else { return nil }
        return total.map { FilmMath.clampTransmission($0 / Double(count)) }
    }

    /// The parameters of `settings` for `image`: the base (measured, from the
    /// roll, or estimated) and the levels measured in `analysisRegion`.
    /// `frame`: the crop in source pixels (nil: the whole image).
    public static func parameters(for image: RGB16Image, settings: ConversionSettings,
                                  frame: PixelRect?) -> ConversionParameters {
        guard settings.enabled, image.width > 0, image.height > 0 else { return .off }
        let mode: ConversionParameters.Mode = switch settings.filmType {
        case .positive: .positive
        case .colorNegative: .colorNegative
        case .blackAndWhiteNegative: .blackAndWhiteNegative
        }
        var parameters = ConversionParameters(mode: mode)
        if settings.filmType.isNegative {
            parameters.base = settings.base?.transmission ?? estimateBase(image) ?? [1, 1, 1]
        }
        let region = analysisRegion(width: image.width, height: image.height, frame: frame,
                                    margin: settings.analysisMargin)
        let levels = self.levels(image, parameters: parameters, region: region,
                                 black: settings.blackPercentile, white: settings.whitePercentile)
        parameters.low = levels.low
        parameters.high = levels.high
        return parameters
    }

    /// Histogram bins of the levels, over the range of the working value.
    static let bins = 16_384
    /// Range of the working value: transmissions for a positive, densities above the base for a negative.
    static func range(_ mode: ConversionParameters.Mode) -> ClosedRange<Double> {
        mode == .positive || mode == .off ? 0...1 : -1...5
    }

    /// Per channel, the working values at the `black` and `white` percentiles of `region`.
    static func levels(_ image: RGB16Image, parameters: ConversionParameters, region: PixelRect,
                       black: Double, white: Double) -> (low: [Double], high: [Double]) {
        let range = range(parameters.mode)
        let width = range.upperBound - range.lowerBound
        var histograms = [[Int]](repeating: [Int](repeating: 0, count: bins), count: 3)
        let step = step(for: region)
        var count = 0
        image.samples.withUnsafeBufferPointer { s in
            var y = region.y
            while y < region.y + region.height {
                var x = region.x
                while x < region.x + region.width {
                    let i = (y * image.width + x) * 3
                    let t = (Double(s[i]) / 65_535, Double(s[i + 1]) / 65_535, Double(s[i + 2]) / 65_535)
                    for c in 0..<3 {
                        let w = parameters.working(t, channel: c)
                        let bin = Int(((w - range.lowerBound) / width * Double(bins)).rounded(.down))
                        histograms[c][min(max(bin, 0), bins - 1)] += 1
                    }
                    count += 1
                    x += step
                }
                y += step
            }
        }
        var low = [0.0, 0.0, 0.0], high = [1.0, 1.0, 1.0]
        for c in 0..<3 {
            low[c] = percentile(histograms[c], total: count, fraction: black, range: range)
            high[c] = percentile(histograms[c], total: count, fraction: white, range: range)
            if high[c] - low[c] < 0.01 { high[c] = low[c] + 0.01 }
        }
        return (low, high)
    }

    /// The value below which `fraction` of the counted values lie (the bin's centre).
    static func percentile(_ histogram: [Int], total: Int, fraction: Double, range: ClosedRange<Double>) -> Double {
        let target = Double(total) * min(max(fraction, 0), 1)
        var seen = 0
        let width = (range.upperBound - range.lowerBound) / Double(histogram.count)
        for (bin, n) in histogram.enumerated() {
            seen += n
            if Double(seen) >= target && seen > 0 { return range.lowerBound + (Double(bin) + 0.5) * width }
        }
        return range.upperBound
    }
}

/// The CPU reference of the conversion: what the GPU must reproduce (tests),
/// and the fallback when no Metal device exists.
public enum ConversionCPU {
    public static func render(_ image: RGB16Image, parameters: ConversionParameters) -> RGB16Image {
        guard parameters.mode != .off else { return image }
        var out = image.samples
        out.withUnsafeMutableBufferPointer { o in
            image.samples.withUnsafeBufferPointer { s in
                var i = 0
                while i < s.count {
                    let t = (Double(s[i]) / 65_535, Double(s[i + 1]) / 65_535, Double(s[i + 2]) / 65_535)
                    let v = parameters.apply(t)
                    o[i] = UInt16((v.0 * 65_535).rounded())
                    o[i + 1] = UInt16((v.1 * 65_535).rounded())
                    o[i + 2] = UInt16((v.2 * 65_535).rounded())
                    i += 3
                }
            }
        }
        return RGB16Image(width: image.width, height: image.height, samples: out)
    }
}
