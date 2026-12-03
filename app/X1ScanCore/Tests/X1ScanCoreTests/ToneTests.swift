// SPDX-License-Identifier: MIT
import Foundation
import Testing
@testable import X1ScanCore
import X1Image

/// Lot 3b, step B1: each tone formula against its definition (CPU
/// reference), then the GPU kernel against the CPU reference.
struct ToneTests {
    /// v from 0 to 1 in `count` steps.
    static func ramp(_ count: Int = 1_001) -> [Double] {
        (0..<count).map { (i: Int) -> Double in Double(i) / Double(count - 1) }
    }

    static func isRising(_ f: (Double) -> Double) -> Bool {
        let values: [Double] = ramp().map(f)
        return zip(values, values.dropFirst()).allSatisfy { (pair: (Double, Double)) -> Bool in pair.1 >= pair.0 - 1e-12 }
    }

    @Test func renderingsPassThroughTheirPointsAndRise() {
        for rendering in ToneRendering.allCases {
            let points = ToneCurve.points(rendering)
            let spline = ToneCurve.Spline(points)
            for point in points { #expect(abs(spline(point.x) - point.y) < 1e-12, "\(rendering) at \(point.x)") }
            #expect(Self.isRising { spline($0) }, "\(rendering) never goes down")
        }
        // Contrasted is steeper than Standard in the middle, Soft gentler.
        let standard = ToneCurve.Spline(ToneCurve.points(.standard))
        let contrasted = ToneCurve.Spline(ToneCurve.points(.contrasted))
        let soft = ToneCurve.Spline(ToneCurve.points(.soft))
        #expect(contrasted(0.2) < standard(0.2) && standard(0.2) < soft(0.2))
        #expect(contrasted(0.8) > standard(0.8) && standard(0.8) > soft(0.8))
    }

    @Test func linearIsNoCurve() {
        #expect(ToneCurve.table(for: .neutral) == nil)
        #expect(ToneParameters(.neutral).isIdentity)
        let spline = ToneCurve.Spline(ToneCurve.points(.linear))
        #expect(Self.ramp().allSatisfy { abs(spline($0) - $0) < 1e-12 })
    }

    @Test func contrastKeepsBlackGreyWhite() {
        for amount in [-100.0, -40, 40, 100] {
            for v in [0.0, 0.5, 1.0] { #expect(abs(ToneCurve.contrast(v, amount: amount) - v) < 1e-12) }
            #expect(Self.isRising { ToneCurve.contrast($0, amount: amount) })
        }
        // Slope 1 + 0.6 c in the middle.
        let h = 1e-6
        let slope = (ToneCurve.contrast(0.5 + h, amount: 100) - ToneCurve.contrast(0.5 - h, amount: 100)) / (2 * h)
        #expect(abs(slope - 1.6) < 1e-6)
        #expect(ToneCurve.contrast(0.25, amount: 50) < 0.25 && ToneCurve.contrast(0.75, amount: 50) > 0.75)
    }

    @Test func highlightsAndShadowsStayInTheirHalf() {
        #expect(abs(ToneCurve.highlights(0.75, amount: 100) - (0.75 + ToneCurve.bumpHeight)) < 1e-12)
        #expect(abs(ToneCurve.shadows(0.25, amount: -100) - (0.25 - ToneCurve.bumpHeight)) < 1e-12)
        for v in [0.0, 0.2, 0.5] { #expect(ToneCurve.highlights(v, amount: 100) == v) }
        for v in [0.5, 0.8, 1.0] { #expect(ToneCurve.shadows(v, amount: 100) == v) }
        for amount in [-100.0, 100] {
            #expect(Self.isRising { ToneCurve.highlights($0, amount: amount) })
            #expect(Self.isRising { ToneCurve.shadows($0, amount: amount) })
        }
    }

    @Test func whitesAndBlacksMoveTheEnds() {
        #expect(abs(ToneCurve.ends(0.9, whites: 100, blacks: 0) - 1) < 1e-12, "the top 10 % clipped")
        #expect(abs(ToneCurve.ends(1, whites: -100, blacks: 0) - 0.9) < 1e-12, "the output's white lowered")
        #expect(abs(ToneCurve.ends(0, whites: 0, blacks: 100) - 0.1) < 1e-12, "the output's black lifted")
        #expect(ToneCurve.ends(0.1, whites: 0, blacks: -100) == 0, "the bottom 10 % clipped")
        #expect(ToneCurve.ends(0.37, whites: 0, blacks: 0) == 0.37)
    }

    /// Every slider at its extremes together still gives a rising curve within 0…1.
    @Test func extremeCombinationsRise() throws {
        for rendering in ToneRendering.allCases {
            for sign in [-1.0, 1.0] {
                var tones = ToneSettings()
                tones.rendering = rendering
                tones.contrast = 100 * sign
                tones.highlights = 100 * sign
                tones.shadows = -100 * sign
                tones.whites = 100 * sign
                tones.blacks = 100 * sign
                let table = try #require(ToneCurve.table(for: tones))
                #expect(table.count == ToneCurve.size)
                #expect(zip(table, table.dropFirst()).allSatisfy { (pair: (Float, Float)) -> Bool in pair.1 >= pair.0 })
                #expect(table.allSatisfy { (0...1).contains($0) })
            }
        }
    }

    @Test func midtonesAreAStrictGamma() {
        var tones = ToneSettings()
        tones.midtones = 100
        #expect(ToneParameters(tones).midtoneExponent == 0.5)
        tones.midtones = -100
        #expect(ToneParameters(tones).midtoneExponent == 2)
        let parameters = ConversionParameters(mode: .positive, tones: ToneParameters(tones))
        #expect(abs(parameters.toned(0.5) - 0.25) < 1e-12, "L^(1/γ), γ = 0.5: 0.5 → 0.25")
        #expect(parameters.toned(0) == 0 && parameters.toned(1) == 1, "black and white kept")
    }

    @Test func exposureIsAGainOnLinearLight() {
        var tones = ToneSettings()
        tones.exposure = 1
        let parameters = ConversionParameters(mode: .positive, tones: ToneParameters(tones))
        #expect(abs(parameters.toned(0.2) - 0.4) < 1e-12)
        #expect(parameters.toned(0.7) == 1, "clipped at white")
        tones.exposure = -2
        let darker = ConversionParameters(mode: .colorNegative, tones: ToneParameters(tones))
        #expect(abs(darker.toned(0.6) - FilmMath.srgbDecode(0.6) / 4) < 1e-12)
    }

    /// Neutral tones render exactly as lot 3a did (the same code path).
    @Test func neutralTonesAreLot3a() {
        for mode in [ConversionParameters.Mode.positive, .colorNegative, .blackAndWhiteNegative] {
            let parameters = ConversionParameters(mode: mode).developed(.neutral)
            for n in Self.ramp(257) {
                let expected = mode == .positive ? n : FilmMath.srgbDecode(n)
                #expect(parameters.toned(n) == expected)
            }
        }
    }

    @Test func densityMakesTheImageDarker() {
        let negative = ConversionParameters(mode: .colorNegative, base: [0.8, 0.45, 0.25],
                                            low: [0.1, 0.1, 0.1], high: [1.9, 1.9, 1.9])
        let shifted = negative.shifted(density: 0.2)
        #expect(abs(shifted.low[0] - 0.3) < 1e-12 && abs(shifted.high[2] - 2.1) < 1e-12)
        let t = (0.1, 0.05, 0.02)
        #expect(shifted.apply(t).0 < negative.apply(t).0)
        let positive = ConversionParameters(mode: .positive, low: [0.01, 0.01, 0.01], high: [0.8, 0.8, 0.8])
        let darker = positive.shifted(density: 0.1)
        #expect(abs(darker.high[0] - 0.8 * pow(10, 0.1)) < 1e-12)
        #expect(darker.apply((0.4, 0.4, 0.4)).0 < positive.apply((0.4, 0.4, 0.4)).0)
        var tones = ToneSettings()
        tones.density = 0.2
        #expect(negative.developed(tones).low == shifted.low)
        #expect(ConversionParameters.off.developed(tones) == .off)
    }

    /// Step C: a density window moves the levels to its neutral bounds,
    /// each channel's offset kept; on a positive, in densities of the film.
    @Test func windowMovesTheLevelsKeepingTheOffsets() throws {
        let negative = ConversionParameters(mode: .colorNegative, base: [0.8, 0.45, 0.25],
                                            low: [0.1, 0.2, 0.3], high: [1.1, 1.3, 1.5])
        let auto = try #require(negative.densityWindow)
        #expect(abs(auto.low - 0.2) < 1e-12 && abs(auto.high - 1.3) < 1e-12)
        let wider = negative.windowed(DensityWindow(low: 0, high: 1.8))
        let lows: [Double] = wider.low, highs: [Double] = wider.high
        #expect(abs(lows[0] + 0.1) < 1e-12 && abs(lows[2] - 0.1) < 1e-12)
        #expect(abs(highs[0] - 1.6) < 1e-12 && abs(highs[2] - 2.0) < 1e-12)
        let positive = ConversionParameters(mode: .positive, low: [0.01, 0.02, 0.04], high: [0.5, 0.6, 0.7])
        let target = DensityWindow(low: 0.1, high: 2.5)
        let moved = try #require(positive.windowed(target).densityWindow)
        #expect(abs(moved.low - 0.1) < 1e-9 && abs(moved.high - 2.5) < 1e-9)
        let ratio: Double = positive.windowed(target).high[0] / positive.windowed(target).high[1]
        #expect(abs(ratio - 0.5 / 0.6) < 1e-12, "the channels' ratios kept")
        #expect(ConversionParameters.off.densityWindow == nil)
    }

    /// Step C: the window shown includes Density; the recipe keeps it without.
    @Test func storedWindowUndoesDensity() throws {
        for measures in RenderEngineTests.modes {
            var tones = ToneSettings()
            tones.window = DensityWindow(low: 0.3, high: 1.6)
            tones.density = 0.2
            let shown = try #require(measures.developed(tones).densityWindow)
            let stored = measures.storedWindow(displayed: shown, density: 0.2)
            #expect(abs(stored.low - 0.3) < 1e-9 && abs(stored.high - 1.6) < 1e-9, "\(measures.mode)")
        }
    }

    /// Step C (final review): on a positive, Density can lift the white above
    /// full transmission; the window shown reads it (a negative density) and
    /// the round trip through the recipe is exact.
    @Test func positiveWindowAboveFullTransmission() throws {
        let positive = ConversionParameters(mode: .positive, low: [0.01, 0.012, 0.015], high: [0.9, 0.85, 0.8])
        var tones = ToneSettings()
        tones.density = 0.3
        let shown = try #require(positive.developed(tones).densityWindow)
        let auto = try #require(positive.densityWindow)
        #expect(abs(shown.low - (auto.low - 0.3)) < 1e-9, "the white moves to a negative density")
        #expect(shown.low < 0)
        let moved = DensityWindow(low: shown.low, high: shown.high + 0.2)  // only the black handle moved
        tones.window = positive.storedWindow(displayed: moved, density: 0.3)
        let again = try #require(positive.developed(tones).densityWindow)
        #expect(abs(again.low - moved.low) < 1e-9, "the white does not jump")
        #expect(abs(again.high - moved.high) < 1e-9)
    }

    /// Step C: the soft ends are quadratic knees, slope 1 inside and 0 at
    /// their outer end, rising, the middle untouched.
    @Test func softEndsRollOff() {
        var p = ToneParameters()
        p.softShadows = true
        p.softHighlights = true
        let k = ToneParameters.softKnee
        #expect(p.softened(0.5) == 0.5 && p.softened(1 - k) == 1 - k && p.softened(k) == k)
        #expect(p.softened(1 + k) == 1 && p.softened(1.5) == 1)
        #expect(p.softened(-k) == 0 && p.softened(-1) == 0)
        let atWhite: Double = p.softened(1), atBlack: Double = p.softened(0)
        #expect(abs(atWhite - (1 - k / 4)) < 1e-12)
        #expect(abs(atBlack - k / 4) < 1e-12)
        let rising = Self.isRising { (n: Double) -> Double in p.softened(n * 1.6 - 0.3) }
        #expect(rising)
        let hard = ToneParameters()
        #expect(hard.softened(1.2) == 1.2, "off: the value goes on to the clamp")
    }

    /// Step C: the clipped shares, read from Auto's histograms; the soft
    /// ends clip only beyond their knee.
    @Test func clippedSharesComeFromTheHistograms() throws {
        // 100 values per bin over 0…2 D, 200 bins: 1 % per 0.02 D.
        let counts: [[Int]] = [[Int]](repeating: [Int](repeating: 100, count: 200), count: 3)
        let histograms = LevelHistograms(counts: counts, total: 20_000, range: 0...2)
        var parameters = ConversionParameters(mode: .colorNegative, base: [1, 1, 1], low: [0.2, 0.2, 0.2], high: [1.8, 1.8, 1.8])
        parameters.histograms = histograms
        let hard = try #require(parameters.clippedShares)
        #expect(abs(hard.black - 0.10) < 1e-9 && abs(hard.white - 0.10) < 1e-9)
        var tones = ToneSettings()
        tones.softShadows = true
        tones.softHighlights = true
        let soft = try #require(parameters.developed(tones).clippedShares)
        // The knee reaches 0.15 × 1.6 = 0.24 D beyond each end.
        #expect(abs(soft.black - 0.0) < 1e-9 && abs(soft.white - 0.0) < 1e-9)
        var narrow = ToneSettings()
        narrow.window = DensityWindow(low: 0.6, high: 1.4)
        let clipped = try #require(parameters.developed(narrow).clippedShares)
        #expect(abs(clipped.black - 0.30) < 1e-9 && abs(clipped.white - 0.30) < 1e-9)
        #expect(LevelHistograms(counts: counts, total: 20_000, range: 0...2) == histograms)
    }

    /// Step D: the three ranges' weights add up to 1, each at its place.
    @Test func rangeWeightsAddUpToOne() {
        for v in Self.ramp(201) {
            let w = ColorParameters.rangeWeights(v)
            let sum: Double = w.shadows + w.midtones + w.highlights
            #expect(abs(sum - 1) < 1e-12)
        }
        let black = ColorParameters.rangeWeights(0), grey = ColorParameters.rangeWeights(0.5)
        let white = ColorParameters.rangeWeights(1)
        #expect(abs(black.shadows - 1) < 1e-12 && abs(grey.midtones - 1) < 1e-12 && abs(white.highlights - 1) < 1e-12)
        let quarter = ColorParameters.rangeWeights(0.25)
        #expect(abs(quarter.shadows - 0.5) < 1e-12 && quarter.highlights == 0)
    }

    /// Step D: one point is 0.025 D on its channel; the ranges act on their
    /// tones only; the saturation turns around the luminance.
    @Test func printerPointsAndSaturation() {
        var color = ColorSettings()
        color.global.cyan = 1
        let cyan = ColorParameters(color).apply((0.2, 0.2, 0.2))
        #expect(abs(cyan.0 - 0.2 * pow(10, -0.025)) < 1e-12 && cyan.1 == 0.2 && cyan.2 == 0.2)
        var yellow = ColorSettings()
        yellow.global.yellow = -4
        let bluer = ColorParameters(yellow).apply((0.2, 0.2, 0.2))
        #expect(abs(bluer.2 - 0.2 * pow(10, 0.1)) < 1e-12, "minus yellow adds blue")
        // Shadows only: a dark grey moves, white does not.
        var shadows = ColorSettings()
        shadows.shadows.magenta = 10
        let dark = ColorParameters(shadows).apply((0.002, 0.002, 0.002))
        #expect(dark.1 < 0.002 * 0.6 && dark.0 == 0.002)
        let white = ColorParameters(shadows).apply((1, 1, 1))
        #expect(white == (1, 1, 1))
        // Saturation: −100 grey, neutral untouched, +100 twice the distance to grey.
        var grey = ColorSettings()
        grey.saturation = -100
        let flat = ColorParameters(grey).apply((0.6, 0.3, 0.1))
        let y: Double = 0.2126 * 0.6 + 0.7152 * 0.3 + 0.0722 * 0.1
        #expect(abs(flat.0 - y) < 1e-12 && abs(flat.1 - y) < 1e-12 && abs(flat.2 - y) < 1e-12)
        var vivid = ColorSettings()
        vivid.saturation = 100
        let strong = ColorParameters(vivid).apply((0.4, 0.3, 0.3))
        let y2: Double = 0.2126 * 0.4 + 0.7152 * 0.3 + 0.0722 * 0.3
        #expect(abs(strong.0 - (y2 + 2 * (0.4 - y2))) < 1e-12)
        #expect(ColorParameters(vivid).apply((0.5, 0.5, 0.5)) == (0.5, 0.5, 0.5))
        #expect(ColorParameters(ColorSettings()).isIdentity)
    }

    /// Step D2: each range's points read and written by `ColorSettings[range]`.
    @Test func colorRangesAreReadAndWritten() {
        var color = ColorSettings()
        for (i, range) in ColorRange.allCases.enumerated() {
            color[range] = PrinterPoints(cyan: Double(i + 1), magenta: 0, yellow: -1)
        }
        #expect(color.global.cyan == 1 && color.highlights.cyan == 2 && color.midtones.cyan == 3 && color.shadows.cyan == 4)
        #expect(color[.shadows] == color.shadows && color[.global].yellow == -1)
    }

    @Test func srgbEncodeInvertsDecode() {
        for v in Self.ramp(513) { #expect(abs(FilmMath.srgbEncode(FilmMath.srgbDecode(v)) - v) < 1e-12) }
    }

    /// Tone settings exercised on the GPU, one by one then together.
    static var toneCases: [ToneSettings] {
        var cases: [ToneSettings] = []
        func with(_ change: (inout ToneSettings) -> Void) {
            var tones = ToneSettings()
            change(&tones)
            cases.append(tones)
        }
        with { $0.exposure = 1.3 }
        with { $0.exposure = -2 }
        for rendering in ToneRendering.allCases { with { $0.rendering = rendering } }
        with { $0.contrast = 100 }
        with { $0.contrast = -100 }
        with { $0.highlights = 80 }
        with { $0.shadows = -80 }
        with { $0.whites = 60 }
        with { $0.blacks = -60 }
        with { $0.midtones = 70 }
        with { $0.midtones = -100 }
        with { $0.density = 0.3 }
        with { $0.window = DensityWindow(low: 0.2, high: 1.4) }
        with { $0.softShadows = true }
        with { $0.softHighlights = true }
        with {
            $0.window = DensityWindow(low: -0.1, high: 2.6)
            $0.softShadows = true
            $0.softHighlights = true
            $0.density = 0.1
            $0.rendering = .standard
        }
        with {
            $0.exposure = 0.7
            $0.rendering = .contrasted
            $0.contrast = 25
            $0.highlights = -40
            $0.shadows = 35
            $0.whites = 20
            $0.blacks = -15
            $0.midtones = 30
            $0.density = -0.15
        }
        return cases
    }

    /// Tone cases with neutral colour, then colour cases (step D).
    static var developCases: [(ToneSettings, ColorSettings)] {
        var cases: [(ToneSettings, ColorSettings)] = toneCases.map { (tones: ToneSettings) -> (ToneSettings, ColorSettings) in
            (tones, ColorSettings())
        }
        func with(_ change: (inout ColorSettings) -> Void) {
            var color = ColorSettings()
            change(&color)
            cases.append((ToneSettings(), color))
        }
        with { $0.global = PrinterPoints(cyan: 3, magenta: -2, yellow: 5) }
        with { $0.shadows = PrinterPoints(cyan: -8, magenta: 4, yellow: 0) }
        with { $0.midtones = PrinterPoints(cyan: 0, magenta: 6.5, yellow: -3) }
        with { $0.highlights = PrinterPoints(cyan: 10, magenta: 0, yellow: -10) }
        with { $0.saturation = -100 }
        with { $0.saturation = 60 }
        var tones = ToneSettings()
        tones.rendering = .contrasted
        tones.softHighlights = true
        var color = ColorSettings()
        color.global = PrinterPoints(cyan: -20, magenta: 20, yellow: 1)
        color.midtones = PrinterPoints(cyan: 2, magenta: 2, yellow: 2)
        color.saturation = 35
        cases.append((tones, color))
        return cases
    }

    /// The GPU and the CPU reference agree within 2 steps of 16 bits for every
    /// tone setting and film type (plan of lot 3b).
    @Test(.enabled(if: RenderEngine.shared != nil, "no Metal device"))
    func gpuMatchesTheCPUReference() throws {
        let engine = try #require(RenderEngine.shared)
        let image = RenderEngineTests.noise(width: 257, height: 131, seed: 11)
        for measures in RenderEngineTests.modes {
            for (tones, color) in Self.developCases {
                let parameters = measures.developed(tones, color: color)
                let gpu = try #require(engine.convert(image.samples, parameters: parameters))
                let cpu = ConversionCPU.render(image, parameters: parameters).samples
                var worst = 0
                for (a, b) in zip(gpu, cpu) { worst = max(worst, abs(Int(a) - Int(b))) }
                #expect(worst <= 2, "\(measures.mode), \(tones), \(color): \(worst) steps")
            }
        }
    }
}
