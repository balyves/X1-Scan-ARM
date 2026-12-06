// SPDX-License-Identifier: MIT
import Foundation
import Testing
@testable import X1ScanCore
import X1Image

/// Lot 3c, step A: the rendered histogram, its sample, the clipped shares
/// (one source for the histogram and Tones › Range) and the rendering curve,
/// each against its CPU reference.
struct RenderMeasuresTests {
    /// A ramp of densities 0…2.2 D above a tinted base, with some noise:
    /// every level of a negative is reached, as many pixels for each.
    static func film(width: Int = 240, height: Int = 160) -> RGB16Image {
        var state: UInt32 = 11
        var samples: [UInt16] = []
        samples.reserveCapacity(width * height * 3)
        for y in 0..<height {
            for x in 0..<width {
                let density: Double = 2.2 * Double(x) / Double(width - 1) + 0.1 * Double(y) / Double(height)
                for c in 0..<3 {
                    state = state &* 1_664_525 &+ 1_013_904_223
                    let jitter: Double = Double(state >> 16) / 65_535 * 0.04 - 0.02
                    let tint: Double = [0.9, 0.6, 0.35][c]
                    let t: Double = min(max(tint * pow(10, -(density + jitter)), 0), 1)
                    samples.append(UInt16((t * 60_000).rounded()))
                }
            }
        }
        return RGB16Image(width: width, height: height, samples: samples)
    }

    static func negativeParameters() -> ConversionParameters {
        let image = film()
        var settings = ConversionSettings(filmType: .colorNegative, enabled: true)
        settings.analysisMargin = 0
        return ConversionAnalysis.parameters(for: image, settings: settings, frame: nil)
    }

    @Test func encodedBinsFollowTheSRGBCurve() {
        #expect(RenderedHistogram.encodedBin[0] == 0)
        #expect(RenderedHistogram.encodedBin[65_535] == 255)
        // Linear 0.214 is encoded 0.5: the middle bins.
        let middle = Int(RenderedHistogram.encodedBin[Int(0.214 * 65_535)])
        #expect((127...128).contains(middle))
        let rising = zip(RenderedHistogram.encodedBin, RenderedHistogram.encodedBin.dropFirst()).allSatisfy { $0 <= $1 }
        #expect(rising)
    }

    @Test func renderedHistogramCountsFourChannels() throws {
        // A neutral light grey, a pure red, black.
        let grey = UInt16(0.5 * 65_535)
        let samples: [UInt16] = [grey, grey, grey, 65_535, 0, 0, 0, 0, 0]
        let histogram = RenderedHistogram.make(samples)
        #expect(histogram.pixelCount == 3)
        let luminance = try #require(histogram.luminance)
        let g = Int(RenderedHistogram.encodedBin[Int(grey)])
        for channel in 0..<3 { #expect(histogram.bins[channel][g] == 1) }
        #expect(luminance[g] == 1, "a grey's luminance is its value")
        #expect(histogram.bins[0][255] == 1 && histogram.bins[1][0] == 2 && histogram.bins[2][0] == 2)
        // Red alone: luminance 0.2126, encoded about 0.50.
        let red = Int(RenderedHistogram.encodedBin[Int((0.2126 * 65_535).rounded())])
        #expect(red != g && luminance[red] == 1)
        #expect(luminance.reduce(0, +) == 3)
    }

    /// The triangles follow the bars: the end bins, the channel most piled.
    @Test func endSharesOfTheBars() throws {
        let samples: [UInt16] = [0, 30_000, 30_000, 30_000, 65_535, 30_000, 30_000, 30_000, 30_000, 0, 0, 65_535]
        let ends = try #require(RenderedHistogram.make(samples).endShares)
        #expect(ends.black == 0.5, "red at 0 in 2 pixels of 4")
        #expect(ends.white == 0.25)
        #expect(RenderedHistogram.make([]).endShares == nil)
    }

    @Test func luminanceKeepsTheColourScale() {
        // The luminance never sets the top of the scale: R, G and B do.
        var red = [Int](repeating: 0, count: 256), luminance = red
        red[10] = 10
        luminance[20] = 1_000
        let zero = [Int](repeating: 0, count: 256)
        let histogram = Histogram(bins: [red, zero, zero, luminance], pixelCount: 10)
        let normalized = histogram.normalized()
        #expect(normalized[0][10] == 1)
        #expect(normalized[3][20] == 1, "cut at the top")
    }

    @Test func sampleTakesTheFrameOnAGrid() {
        let image = RenderEngineTests.noise(width: 100, height: 80)
        #expect(RenderSample.extract(image.samples, width: 100, region: nil) == image.samples)
        let region = PixelRect(x: 10, y: 5, width: 20, height: 10)
        let framed = RenderSample.extract(image.samples, width: 100, region: region)
        #expect(framed.count == 20 * 10 * 3)
        #expect(Array(framed.prefix(3)) == Array(image.samples[(5 * 100 + 10) * 3..<(5 * 100 + 10) * 3 + 3]))
        let reduced = RenderSample.extract(image.samples, width: 100, region: nil, maximumPixels: 1_000)
        #expect(reduced.count / 3 <= 1_000 && reduced.count / 3 >= 500)
        // Clipped to the image and to the rows received.
        let outside = RenderSample.extract(Array(image.samples.prefix(100 * 3 * 40)), width: 100,
                                           region: PixelRect(x: 90, y: 30, width: 50, height: 50))
        #expect(outside.count == 10 * 10 * 3)
        #expect(RenderSample.extract([], width: 100, region: nil).isEmpty)
    }

    @Test func sharesOfTheChannelMostClipped() throws {
        let samples: [UInt16] = [0, 10, 65_535, 0, 0, 65_535, 5, 5, 5, 0, 65_535, 9]
        let shares = try #require(RenderClipping.shares(of: samples))
        #expect(shares.black == 0.75)  // red at 0 in 3 pixels of 4
        #expect(shares.white == 0.5)   // blue at 65 535 in 2
        #expect(RenderClipping.shares(of: []) == nil)
    }

    /// The pixels Auto measured are kept, and only those (lot 3c).
    @Test func autoKeepsThePixelsItMeasured() throws {
        let parameters = Self.negativeParameters()
        let histograms = try #require(parameters.histograms)
        #expect(histograms.pixels.count == histograms.total * 3, "a small frame: all of them")
        // A large frame: one in k, at most about clippingPixels.
        var big = ConversionSettings(filmType: .colorNegative, enabled: true)
        big.analysisMargin = 0
        let large = ConversionAnalysis.parameters(for: Self.film(width: 900, height: 700), settings: big, frame: nil)
        let kept = try #require(large.histograms)
        let keptCount: Int = kept.pixels.count / 3
        #expect(keptCount <= ConversionAnalysis.clippingPixels + 1_000, "about the cap: the lattice rounds per row")
        #expect(keptCount >= ConversionAnalysis.clippingPixels / 2)
        #expect(kept.total > keptCount)
        // One in k still agrees with lot 3b's shares, counted on every pixel, within 0.1 point.
        let window = try #require(large.densityWindow)
        var narrow = ToneSettings()
        narrow.window = DensityWindow(low: window.low + 0.2, high: window.high - 0.3)
        for tones in [ToneSettings(), narrow] {
            let developed = large.developed(tones)
            let lot3b = try #require(developed.clippedShares)
            let sampled = try #require(RenderClipping.shares(developed, engine: nil))
            #expect(abs(sampled.black - lot3b.black) <= 0.001, "black \(sampled.black) vs \(lot3b.black)")
            #expect(abs(sampled.white - lot3b.white) <= 0.001, "white \(sampled.white) vs \(lot3b.white)")
        }
    }

    /// The clipped shares of the histogram and of Tones › Range are one
    /// measure; with the tones that do not reshape the ends (none, the soft
    /// ends, another window) it agrees with lot 3b's shares within 0.1 point
    /// (user's request of 2026-12-04).
    @Test func clippingAgreesWithTheRangeShares() throws {
        let parameters = Self.negativeParameters()
        var soft = ToneSettings()
        soft.softShadows = true
        soft.softHighlights = true
        var narrow = ToneSettings()
        let window = try #require(parameters.densityWindow)
        narrow.window = DensityWindow(low: window.low + 0.2, high: window.high - 0.3)
        var dense = ToneSettings()
        dense.density = 0.3
        for tones in [ToneSettings(), soft, narrow, dense] {
            let developed = parameters.developed(tones)
            let lot3b = try #require(developed.clippedShares)
            let cpu = try #require(RenderClipping.shares(developed, engine: nil))
            #expect(abs(cpu.black - lot3b.black) <= 0.001, "black \(cpu.black) vs \(lot3b.black)")
            #expect(abs(cpu.white - lot3b.white) <= 0.001, "white \(cpu.white) vs \(lot3b.white)")
        }
        // The narrow window clips something, so that the comparison means something.
        let clipped = try #require(RenderClipping.shares(parameters.developed(narrow), engine: nil))
        #expect(clipped.black > 0.01 && clipped.white > 0.01)
    }

    /// Whites, Exposure and the colour clip too: the shares follow the whole rendering.
    @Test func clippingFollowsTheTones() throws {
        let parameters = Self.negativeParameters()
        let plain = try #require(RenderClipping.shares(parameters, engine: nil))
        var whites = ToneSettings()
        whites.whites = 80
        let pushed = try #require(RenderClipping.shares(parameters.developed(whites), engine: nil))
        #expect(pushed.white > plain.white + 0.02)
        var blacks = ToneSettings()
        blacks.blacks = -80
        let crushed = try #require(RenderClipping.shares(parameters.developed(blacks), engine: nil))
        #expect(crushed.black > plain.black + 0.02)
        #expect(RenderClipping.shares(.off) == nil)
        var unmeasured = parameters
        unmeasured.histograms = nil
        #expect(RenderClipping.shares(unmeasured) == nil)
    }

    /// The GPU and the CPU reference give the same measures (2 steps of 16 bits apart at most).
    @Test(.enabled(if: RenderEngine.shared != nil, "no Metal device"))
    func gpuMeasuresMatchTheCPUReference() throws {
        let parameters = Self.negativeParameters()
        var tones = ToneSettings()
        tones.rendering = .contrasted
        tones.whites = 30
        tones.exposure = 0.3
        var color = ColorSettings()
        color.global = PrinterPoints(cyan: 4, magenta: -3, yellow: 2)
        color.saturation = 20
        let developed = parameters.developed(tones, color: color)
        let sample = RenderSample.extract(Self.film().samples, width: 240, region: nil)
        let gpu = RenderMeasures.measure(sample: sample, parameters: developed)
        let cpu = RenderMeasures.measure(sample: sample, parameters: developed, engine: nil)
        let g = try #require(gpu.clipping), c = try #require(cpu.clipping)
        #expect(abs(g.black - c.black) <= 0.001 && abs(g.white - c.white) <= 0.001)
        #expect(gpu.histogram.pixelCount == cpu.histogram.pixelCount)
        for channel in 0..<4 {
            let moved = zip(gpu.histogram.bins[channel], cpu.histogram.bins[channel]).reduce(0) { $0 + abs($1.0 - $1.1) }
            #expect(Double(moved) <= 0.02 * Double(cpu.histogram.pixelCount), "channel \(channel): \(moved)")
        }
    }

    @Test func withoutConversionTheSampleIsCountedAsItIs() {
        let sample: [UInt16] = [0, 0, 0, 65_535, 65_535, 65_535]
        let measured = RenderMeasures.measure(sample: sample, parameters: nil)
        #expect(measured.clipping == nil)
        #expect(measured.histogram == RenderedHistogram.make(sample))
    }

    @Test func renderingCurveOfIdentityTonesIsTheDiagonal() throws {
        for mode in [ConversionParameters.Mode.positive, .colorNegative, .blackAndWhiteNegative] {
            let curve = try #require(RenderingCurve.values(ConversionParameters(mode: mode)))
            #expect(curve.count == 256)
            for (i, y) in curve.enumerated() { #expect(abs(y - Double(i) / 255) < 1e-9) }
        }
        #expect(RenderingCurve.values(.off) == nil)
    }

    /// The curve is what the rendering does to a neutral pixel.
    @Test func renderingCurveMatchesTheRendering() throws {
        var tones = ToneSettings()
        tones.rendering = .standard
        tones.contrast = 30
        tones.exposure = 0.4
        tones.midtones = 20
        tones.softHighlights = true
        // Base 1, window 0…1 D: the working value is the density, stretched as it is.
        let parameters = ConversionParameters(mode: .colorNegative, base: [1, 1, 1], low: [0, 0, 0], high: [1, 1, 1])
            .developed(tones)
        let curve = try #require(RenderingCurve.values(parameters, count: 11))
        for i in 0...10 {
            let n = Double(i) / 10
            let t = pow(10, -n)
            let out = parameters.apply((t, t, t))
            #expect(abs(curve[i] - FilmMath.srgbEncode(out.0)) < 1e-9, "x \(n)")
        }
    }

    @Test func renderingCurveFollowsTheRendering() throws {
        let base = ConversionParameters(mode: .colorNegative, base: [1, 1, 1], low: [0, 0, 0], high: [1, 1, 1])
        var values: [[Double]] = []
        for rendering in [ToneRendering.standard, .contrasted, .soft] {
            var tones = ToneSettings()
            tones.rendering = rendering
            values.append(try #require(RenderingCurve.values(base.developed(tones))))
        }
        #expect(values[1][64] < values[0][64] && values[0][64] < values[2][64], "a quarter: contrasted darker, soft lighter")
    }
}
