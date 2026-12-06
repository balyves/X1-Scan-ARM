// SPDX-License-Identifier: MIT
import Foundation
import X1Image

/// What every pixel of a conversion needs, resolved once per image (lot 3a):
/// the mode, the base, and the levels measured by Auto; and the tones after
/// it (lot 3b). The GPU kernel and the CPU reference (`ConversionCPU`) read
/// the same values, so that the screen and the export agree.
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
    /// The tones after the conversion (lot 3b); identity: lot 3a's rendering.
    public var tones = ToneParameters.identity
    /// The colour after the tones (lot 3b, step D); identity: none.
    public var color = ColorParameters.identity
    /// The working values Auto measured them on (lot 3b, step C): the clipped
    /// shares of a density window are read from them. Nil: not measured.
    public var histograms: LevelHistograms?
    /// FlexColor's levels (lot 4, `FlexColorLevels`): per channel, the
    /// exponent from the stretched value to linear light. Set: the working
    /// value is FlexColor's (√T, or 1 − √T for a negative), `low` and `high`
    /// its black and white, and neither the density window nor Density apply.
    public var levelExponents: [Double]?

    /// FlexColor's levels are in use.
    public var usesFlexColorLevels: Bool { levelExponents != nil }

    public init(mode: Mode, base: [Double] = [1, 1, 1], low: [Double] = [0, 0, 0], high: [Double] = [1, 1, 1],
                tones: ToneParameters = .identity) {
        self.mode = mode
        self.base = base
        self.low = low
        self.high = high
        self.tones = tones
    }

    /// These measures with `tones` applied (lot 3b): the density window
    /// chosen (step C), then moved by Density, the tones' parameters set.
    public func developed(_ tones: ToneSettings, color: ColorSettings = .neutral) -> ConversionParameters {
        guard mode != .off else { return self }
        // FlexColor's levels set the black and white themselves: no window, no Density (lot 4).
        let windowed = usesFlexColorLevels ? self : tones.window.map { self.windowed($0) } ?? self
        var developed = usesFlexColorLevels ? windowed : windowed.shifted(density: tones.density)
        developed.tones = ToneParameters(tones)
        developed.color = ColorParameters(color)
        return developed
    }

    /// The neutral density window these levels print (lot 3b, step C): the
    /// mean of the three channels' bounds, in D above the base for a
    /// negative, in densities of the film for a positive (its white at the
    /// lower density). Nil without a conversion.
    public var densityWindow: DensityWindow? {
        guard !usesFlexColorLevels else { return nil }
        switch mode {
        case .off:
            return nil
        case .positive:
            // Not bounded at 1: Density can raise a level above full transmission (a negative density).
            let white = high.map { Self.unboundedDensity($0) }
            let black = low.map { Self.unboundedDensity($0) }
            return DensityWindow(low: Self.mean(white), high: Self.mean(black))
        case .colorNegative, .blackAndWhiteNegative:
            return DensityWindow(low: Self.mean(low), high: Self.mean(high))
        }
    }

    /// These levels moved so that their neutral window is `window`, each
    /// channel's offset from the neutral bounds kept (neutrality; plan of
    /// lot 3b, question 3).
    public func windowed(_ window: DensityWindow) -> ConversionParameters {
        guard let current = densityWindow else { return self }
        var moved = self
        let dLow = window.low - current.low, dHigh = window.high - current.high
        if mode == .positive {
            // The lower density is the white (high transmission), the higher one the black.
            moved.high = high.map { max($0, FilmMath.minimumTransmission) * pow(10, -dLow) }
            moved.low = low.map { max($0, FilmMath.minimumTransmission) * pow(10, -dHigh) }
        } else {
            moved.low = low.map { $0 + dLow }
            moved.high = high.map { $0 + dHigh }
        }
        return moved
    }

    /// The window `displayed` (Density included, as the two-handle slider
    /// shows it) without Density's move: what the recipe keeps.
    public func storedWindow(displayed: DensityWindow, density: Double) -> DensityWindow {
        // A negative's window moves by +density; a positive's densities by −density (`shifted`).
        let move = mode == .positive ? -density : density
        return DensityWindow(low: displayed.low - move, high: displayed.high - move)
    }

    /// The shares of the analysis area's pixels clipped to black and to
    /// white by these levels (lot 3b, step C), the channel most clipped;
    /// with a soft toe or shoulder, only what lies beyond it. Nil when not
    /// measured. Since lot 3c only a reference for the tests: the screen
    /// shows `RenderClipping`, which counts the tones and the colour too.
    public var clippedShares: (black: Double, white: Double)? {
        guard let histograms, histograms.total > 0, mode != .off else { return nil }
        let soft = ToneParameters.softKnee
        var black = 0.0, white = 0.0
        for c in 0..<3 {
            let span = max(high[c] - low[c], 1e-6)
            let blackLimit = low[c] - (tones.softShadows ? soft * span : 0)
            let whiteLimit = high[c] + (tones.softHighlights ? soft * span : 0)
            let shares = histograms.shares(channel: c, below: blackLimit, above: whiteLimit)
            black = max(black, shares.below)
            white = max(white, shares.above)
        }
        return (black, white)
    }

    /// −log10 of a transmission above the 16-bit floor, without the bound at 1.
    static func unboundedDensity(_ t: Double) -> Double {
        -log10(t.isFinite ? max(t, FilmMath.minimumTransmission) : FilmMath.minimumTransmission)
    }

    private static func mean(_ values: [Double]) -> Double {
        values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count)
    }

    /// The window moved by `density` D (Tones › Density, lot 3b): positive
    /// makes the print denser (darker). A negative's working values are
    /// densities, moved by `density`; a positive's are transmissions,
    /// multiplied by 10^density.
    public func shifted(density: Double) -> ConversionParameters {
        guard density != 0, mode != .off else { return self }
        var shifted = self
        if mode == .positive {
            let factor = pow(10, density)
            shifted.low = low.map { $0 * factor }
            shifted.high = high.map { $0 * factor }
        } else {
            shifted.low = low.map { $0 + density }
            shifted.high = high.map { $0 + density }
        }
        return shifted
    }

    public static let off = ConversionParameters(mode: .off)

    /// The working value of channel `c` of a pixel of transmissions `t` (0...1).
    @inline(__always)
    public func working(_ t: (Double, Double, Double), channel c: Int) -> Double {
        if usesFlexColorLevels { return flexColorWorking(t, channel: c) }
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

    /// FlexColor's encoded value (lot 4): √T for a positive, 1 − √T for a
    /// negative, on the mean of the channels for a B&W negative.
    @inline(__always)
    func flexColorWorking(_ t: (Double, Double, Double), channel c: Int) -> Double {
        let value: Double = switch mode {
        case .blackAndWhiteNegative: (t.0 + t.1 + t.2) / 3
        default: c == 0 ? t.0 : c == 1 ? t.1 : t.2
        }
        let root = min(max(value, 0), 1).squareRoot()
        return mode == .positive || mode == .off ? root : 1 - root
    }

    /// The converted pixel, linear 0...1 (CPU reference of the GPU kernel).
    ///
    /// Negatives: density above the base, stretched between `low` and `high`
    /// (Auto), read as an sRGB-encoded value and decoded to linear.
    /// Positives: the transmission stretched linearly. Then the tones (lot
    /// 3b, `toned`), in the order of docs/decisions.md.
    public func apply(_ t: (Double, Double, Double)) -> (Double, Double, Double) {
        guard mode != .off else { return t }
        var out = (0.0, 0.0, 0.0)
        for c in 0..<3 {
            let span = max(high[c] - low[c], 1e-6)
            let n = min(max(tones.softened((working(t, channel: c) - low[c]) / span), 0), 1)
            let value = toned(n, channel: c)
            switch c {
            case 0: out.0 = value
            case 1: out.1 = value
            default: out.2 = value
            }
        }
        return color.apply(out)
    }

    /// One channel's stretched value `n` (0…1) to linear light: lot 3a's
    /// rendering (or FlexColor's levels, n^exponent, lot 4), then exposure (a
    /// gain on linear light), the curve (on the encoded value), the midtones
    /// (a strict gamma on linear light).
    @inline(__always)
    func toned(_ n: Double, channel c: Int = 0) -> Double {
        if let levelExponents {
            let linear = pow(max(n, 0), levelExponents[c])
            return tonedLight(linear, encoded: FilmMath.srgbEncode(linear))
        }
        let linear = mode == .positive ? n : FilmMath.srgbDecode(n)
        return tonedLight(linear, encoded: mode == .positive ? FilmMath.srgbEncode(n) : n)
    }

    /// The tones on the identity rendering's linear light `linear`, whose
    /// sRGB-encoded value is `encoded`.
    @inline(__always)
    func tonedLight(_ linear: Double, encoded identityEncoded: Double) -> Double {
        guard !tones.isIdentity else { return linear }
        var light = linear
        var encoded = identityEncoded
        if tones.exposureGain != 1 {
            light = min(light * tones.exposureGain, 1)
            encoded = FilmMath.srgbEncode(light)
        }
        if let curve = tones.curve {
            light = FilmMath.srgbDecode(ToneCurve.evaluate(curve, encoded))
        }
        if tones.midtoneExponent != 1 {
            light = pow(light, tones.midtoneExponent)
        }
        return light
    }
}

/// The automatic measures of the conversion (lot 3a): the analysis area,
/// the estimated base, the provisional levels.
public enum ConversionAnalysis {
    /// Samples at or above this value in any channel are left out of the
    /// estimated base and of a negative's levels: light passing beside the
    /// film, perforations, slits of the holder (user's decisions of
    /// 2026-11-29). About 95 % of full scale.
    public static let saturationLimit: UInt16 = 62_258
    /// Samples at or below this value in every channel are left out of the
    /// levels: opaque parts outside the film (the holder's mask), which
    /// would become white in a positive. About 0.2 % of full scale.
    public static let blackLimit: UInt16 = 131
    /// Fraction of the brightest pixels averaged into the estimated base.
    public static let baseFraction = 0.001
    /// At most this many pixels are read by a measure (a regular grid).
    public static let analysisPixels = 1_000_000
    /// At most about this many of the pixels counted are kept for the
    /// clipped shares of the rendering (lot 3c): one in k on a large frame.
    /// The CI's virtual GPU took minutes for a million (2026-12-06). A share
    /// measured on 262 144 pixels differs from the whole's by about 0.02
    /// point at 1 % (one standard deviation of a random draw; a regular grid
    /// usually does better), 0.06 at 10 %: the 0.1-point agreement with lot
    /// 3b's shares holds for the usual shares, under about 10 %.
    public static let clippingPixels = 262_144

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
        if let levels = settings.activeFlexColorLevels {
            // FlexColor's levels (lot 4): no base, no Auto; the pixels are still counted
            // for the clipped shares of the rendering.
            parameters.levelExponents = (0..<3).map { levels.exponent(channel: $0) }
        } else if settings.filmType.isNegative {
            parameters.base = settings.base?.transmission ?? estimateBase(image) ?? [1, 1, 1]
        }
        // Bands outside the film along the edges (the holder's mask, light beside the
        // film) are found and left out first, so that a small margin is enough.
        let film = filmArea(image, within: frame ?? PixelRect(x: 0, y: 0, width: image.width, height: image.height))
        let region = analysisRegion(width: image.width, height: image.height, frame: film,
                                    margin: settings.analysisMargin)
        let levels = measure(image, parameters: parameters, region: region,
                             black: settings.blackPercentile, white: settings.whitePercentile)
        if let flexColor = settings.activeFlexColorLevels {
            let bounds = (0..<3).map { flexColor.bounds(channel: $0) }
            parameters.low = bounds.map(\.black)
            parameters.high = bounds.map(\.white)
        } else {
            parameters.low = levels.low
            parameters.high = levels.high
        }
        parameters.histograms = levels.histograms
        return parameters
    }

    /// Outer share of each side searched for a band outside the film.
    static let bandSearch = 0.15
    /// A band is uniform (its lines' mean log luminance varies less than this) …
    /// 0.2 in lot 3a, set on 3F files read without undoing their gamma of about 2,
    /// where log luminances spread half as much: 0.4 on linear pixels (lot 3b,
    /// step B3: the holder's edge on a B&W 3F set the white at 2.4 D otherwise).
    static let bandUniformity = 0.4
    /// … and ends with a jump larger than this (log10 of the luminance: a factor of 2).
    static let bandJump = 0.3

    /// `frame` without the bands outside the film along its edges (lot 3a,
    /// user's tests of 2026-11-29: the holder's edge, about 5 % transmission,
    /// neutral, set the white of the levels). A band is uniform from the
    /// edge, then the luminance jumps; everything up to where the inside's
    /// level is reached is left out. Edges without such a band stay.
    public static func filmArea(_ image: RGB16Image, within frame: PixelRect) -> PixelRect {
        // Inside the image whatever the caller gives.
        let x0 = max(frame.x, 0), y0 = max(frame.y, 0)
        let x1 = min(frame.x + frame.width, image.width), y1 = min(frame.y + frame.height, image.height)
        guard x1 > x0, y1 > y0 else { return PixelRect(x: min(max(frame.x, 0), image.width), y: min(max(frame.y, 0), image.height), width: 0, height: 0) }
        let frame = PixelRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
        guard frame.width >= 20, frame.height >= 20 else { return frame }
        let columns = lineMeans(image, frame: frame, alongColumns: true)
        let rows = lineMeans(image, frame: frame, alongColumns: false)
        let left = band(columns), right = band(columns.reversed())
        let top = band(rows), bottom = band(rows.reversed())
        let width = frame.width - left - right, height = frame.height - top - bottom
        guard width >= frame.width / 2, height >= frame.height / 2 else { return frame }  // not a film edge
        return PixelRect(x: frame.x + left, y: frame.y + top, width: width, height: height)
    }

    /// Mean log10 luminance of each column (or row) of `frame`, on a regular grid.
    static func lineMeans(_ image: RGB16Image, frame: PixelRect, alongColumns: Bool) -> [Double] {
        let lines = alongColumns ? frame.width : frame.height
        let across = alongColumns ? frame.height : frame.width
        let step = max(1, across / 200)
        var means = [Double](repeating: 0, count: lines)
        image.samples.withUnsafeBufferPointer { s in
            for line in 0..<lines {
                var sum = 0.0, count = 0
                var k = 0
                while k < across {
                    let x = alongColumns ? frame.x + line : frame.x + k
                    let y = alongColumns ? frame.y + k : frame.y + line
                    let i = (y * image.width + x) * 3
                    sum += Double(Int(s[i]) + Int(s[i + 1]) + Int(s[i + 2]))
                    count += 1
                    k += step
                }
                means[line] = log10(max(sum / Double(max(count, 1)), 1))
            }
        }
        return means
    }

    /// Lines to leave out from the start of `means`: 0 without a band.
    static func band<C: Collection>(_ means: C) -> Int where C.Element == Double, C.Index == Int {
        let values = Array(means)
        let search = max(2, Int(Double(values.count) * bandSearch))
        guard values.count > 2 * search else { return 0 }
        // The steepest jump in the outer strip.
        var jump = 0, size = 0.0
        for i in 0..<(search - 1) where abs(values[i + 1] - values[i]) > size {
            size = abs(values[i + 1] - values[i])
            jump = i
        }
        // Spread over a few lines (a soft edge): measure the jump across 1 % of the side.
        let span = max(1, values.count / 100)
        let before = values[max(jump - span, 0)], after = values[min(jump + 1 + span, values.count - 1)]
        guard abs(after - before) >= bandJump else { return 0 }
        let outer = values[0...max(jump - span, 0)]
        let mean = outer.reduce(0, +) / Double(outer.count)
        guard outer.allSatisfy({ abs($0 - mean) <= bandUniformity }) else { return 0 }
        // Inward through the soft edge, until the inside's level (the median of the
        // next strip), at most 3 % of the side past the jump: a scene that changes
        // near the edge is not eaten.
        let inside = values[search..<(2 * search)].sorted()[search / 2]
        let limit = min(jump + 1 + 3 * span, 2 * search)
        var end = jump + 1
        while end < limit, abs(values[end] - inside) > 0.05 { end += 1 }
        return end
    }

    /// Histogram bins of the levels, over the range of the working value.
    static let bins = 16_384
    /// Range of the working value: transmissions for a positive, densities above the base for a negative.
    static func range(_ mode: ConversionParameters.Mode) -> ClosedRange<Double> {
        mode == .positive || mode == .off ? 0...1 : -1...5
    }

    /// The range of `parameters`' working value: FlexColor's encoded value is 0…1.
    static func range(_ parameters: ConversionParameters) -> ClosedRange<Double> {
        parameters.usesFlexColorLevels ? 0...1 : range(parameters.mode)
    }

    /// Per channel, the working values at the `black` and `white` percentiles of `region`.
    static func levels(_ image: RGB16Image, parameters: ConversionParameters, region: PixelRect,
                       black: Double, white: Double) -> (low: [Double], high: [Double]) {
        let measured = measure(image, parameters: parameters, region: region, black: black, white: white)
        return (measured.low, measured.high)
    }

    /// The levels and the histograms they come from (lot 3b, step C: the clipped shares).
    static func measure(_ image: RGB16Image, parameters: ConversionParameters, region: PixelRect,
                        black: Double, white: Double) -> (low: [Double], high: [Double], histograms: LevelHistograms?) {
        let range = range(parameters)
        let width = range.upperBound - range.lowerBound
        var histograms = [[Int]](repeating: [Int](repeating: 0, count: bins), count: 3)
        let step = step(for: region)
        var count = 0
        // The pixels counted, kept (lot 3c): the clipped shares of the rendering are measured
        // on them; one in `keepEvery` when the grid holds more than `clippingPixels`.
        let columns = (region.width + step - 1) / step, rows = (region.height + step - 1) / step
        let keepEvery = max(1, Int((Double(columns * rows) / Double(clippingPixels)).rounded(.up)))
        var pixels: [UInt16] = []
        pixels.reserveCapacity((columns * rows / keepEvery + 1) * 3)
        var first: [UInt16] = []  // the first pixel counted: kept if the lattice met none

        image.samples.withUnsafeBufferPointer { s in
            var y = region.y
            while y < region.y + region.height {
                var x = region.x
                while x < region.x + region.width {
                    let i = (y * image.width + x) * 3
                    let r = s[i], g = s[i + 1], b = s[i + 2]
                    // Light beside the film and opaque parts outside it are not the image
                    // (user's tests of 2026-11-29): left out, so that a small margin is enough.
                    // On a negative only: a slide's deep shadows and bright highlights are the image.
                    let saturated = r >= saturationLimit || g >= saturationLimit || b >= saturationLimit
                    let opaque = r <= blackLimit && g <= blackLimit && b <= blackLimit
                    if parameters.mode != .positive && (saturated || opaque) { x += step; continue }
                    let t = (Double(r) / 65_535, Double(g) / 65_535, Double(b) / 65_535)
                    for c in 0..<3 {
                        let w = parameters.working(t, channel: c)
                        let bin = Int(((w - range.lowerBound) / width * Double(bins)).rounded(.down))
                        histograms[c][min(max(bin, 0), bins - 1)] += 1
                    }
                    // One in k along a diagonal lattice (the column's index plus the row's): never
                    // the same columns on every row, which biased a horizontal ramp (review of 2026-12-06).
                    if first.isEmpty { first = [r, g, b] }
                    if ((x - region.x) / step + (y - region.y) / step) % keepEvery == 0 {
                        pixels.append(r)
                        pixels.append(g)
                        pixels.append(b)
                    }
                    count += 1
                    x += step
                }
                y += step
            }
        }
        if pixels.isEmpty { pixels = first }  // counted pixels all off the lattice: never none kept
        var low = [0.0, 0.0, 0.0], high = [1.0, 1.0, 1.0]
        guard count > 0 else { return (low, parameters.mode == .positive ? high : [2, 2, 2], nil) }
        for c in 0..<3 {
            low[c] = percentile(histograms[c], total: count, fraction: black, range: range)
            high[c] = percentile(histograms[c], total: count, fraction: white, range: range)
            if high[c] - low[c] < 0.01 { high[c] = low[c] + 0.01 }
        }
        return (low, high, LevelHistograms(counts: histograms, total: count, range: range, pixels: pixels))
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

/// The histograms of the working values Auto measured (lot 3b, step C), per
/// channel, over `range`: the clipped shares of a density window come from
/// them without reading the image again. A class, shared by every copy of
/// the parameters; equal when the counts are.
public final class LevelHistograms: Sendable, Hashable {
    public let counts: [[Int]]
    public let total: Int
    public let range: ClosedRange<Double>
    /// The pixels counted, RGB 16-bit interleaved, all of them or one in k
    /// (at most about `ConversionAnalysis.clippingPixels`; lot 3c):
    /// the clipped shares of the rendering (`RenderClipping`), shown by the
    /// histogram and by Tones › Range, are measured on them. Empty when not kept.
    public let pixels: [UInt16]

    public init(counts: [[Int]], total: Int, range: ClosedRange<Double>, pixels: [UInt16] = []) {
        self.counts = counts
        self.total = total
        self.range = range
        self.pixels = pixels
    }

    /// The shares of the counted values of `channel` below `below` and above
    /// `above` (each bin taken at its centre).
    public func shares(channel: Int, below: Double, above: Double) -> (below: Double, above: Double) {
        guard channel < counts.count, total > 0 else { return (0, 0) }
        let bins = counts[channel]
        let width = (range.upperBound - range.lowerBound) / Double(bins.count)
        var under = 0, over = 0
        for (bin, n) in bins.enumerated() where n > 0 {
            let centre = range.lowerBound + (Double(bin) + 0.5) * width
            if centre < below { under += n } else if centre > above { over += n }
        }
        return (Double(under) / Double(total), Double(over) / Double(total))
    }

    public static func == (a: LevelHistograms, b: LevelHistograms) -> Bool {
        a === b || (a.total == b.total && a.range == b.range && a.counts == b.counts)
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(total)
    }
}
