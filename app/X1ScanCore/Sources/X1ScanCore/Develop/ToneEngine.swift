// SPDX-License-Identifier: MIT
import Foundation

/// The tone curve of a recipe (lot 3b, step B): the named rendering, then
/// Contrast, Highlights and Shadows, then Whites and Blacks, composed into
/// one table of `size` values over the encoded value v (0 black, 1 white;
/// docs/decisions.md, "Lot 3b: tones and colour"). The GPU kernel and the
/// CPU reference read the same table, in 32-bit floats, with the same
/// linear interpolation.
public enum ToneCurve {
    /// Entries of the table, v = i / (size − 1).
    public static let size = 4_096

    /// Control points of the named renderings, (0, 0) and (1, 1) included
    /// (question 1 of the plan, validated on 2026-11-30).
    public static func points(_ rendering: ToneRendering) -> [(x: Double, y: Double)] {
        switch rendering {
        case .linear: [(0, 0), (1, 1)]
        case .standard: [(0, 0), (0.25, 0.21), (0.5, 0.5), (0.75, 0.80), (1, 1)]
        case .contrasted: [(0, 0), (0.25, 0.16), (0.5, 0.5), (0.75, 0.86), (1, 1)]
        case .soft: [(0, 0), (0.25, 0.29), (0.5, 0.5), (0.75, 0.72), (1, 1)]
        }
    }

    /// A monotone cubic spline through `points` (Fritsch-Carlson), sorted by x:
    /// it never overshoots, so a rising curve stays rising.
    public struct Spline: Sendable {
        let xs: [Double]
        let ys: [Double]
        let tangents: [Double]

        public init(_ points: [(x: Double, y: Double)]) {
            precondition(points.count >= 2, "a spline needs two points")
            let xs = points.map(\.x), ys = points.map(\.y)
            self.xs = xs
            self.ys = ys
            let n = points.count
            let secants: [Double] = (0..<(n - 1)).map { (k: Int) -> Double in (ys[k + 1] - ys[k]) / (xs[k + 1] - xs[k]) }
            var m = [Double](repeating: 0, count: n)
            m[0] = secants[0]
            m[n - 1] = secants[n - 2]
            for k in 1..<max(n - 1, 1) {
                m[k] = secants[k - 1] * secants[k] <= 0 ? 0 : (secants[k - 1] + secants[k]) / 2
            }
            for k in 0..<(n - 1) {
                if secants[k] == 0 {
                    m[k] = 0
                    m[k + 1] = 0
                    continue
                }
                let a = m[k] / secants[k], b = m[k + 1] / secants[k]
                let s = a * a + b * b
                if s > 9 {
                    let tau = 3 / s.squareRoot()
                    m[k] = tau * a * secants[k]
                    m[k + 1] = tau * b * secants[k]
                }
            }
            tangents = m
        }

        public func callAsFunction(_ x: Double) -> Double {
            if x <= xs[0] { return ys[0] }
            if x >= xs[xs.count - 1] { return ys[ys.count - 1] }
            var k = 0
            while k < xs.count - 2 && x > xs[k + 1] { k += 1 }
            let h = xs[k + 1] - xs[k]
            let t = (x - xs[k]) / h
            let t2 = t * t, t3 = t2 * t
            let h00 = 2 * t3 - 3 * t2 + 1, h10 = t3 - 2 * t2 + t
            let h01 = -2 * t3 + 3 * t2, h11 = t3 - t2
            return h00 * ys[k] + h10 * h * tangents[k] + h01 * ys[k + 1] + h11 * h * tangents[k + 1]
        }
    }

    /// Contrast (−100…+100): an S around 0.5 that keeps 0, 0.5 and 1;
    /// slope 1 + 0.6 c in the middle, 1 − 0.6 c at the ends (c = amount / 100).
    public static func contrast(_ v: Double, amount: Double) -> Double {
        let s = 0.6 * amount / 100
        return v - s * sin(2 * .pi * v) / (2 * .pi)
    }

    /// Largest shift of Highlights or Shadows at ±100, in v. Below 1 / (2π)
    /// the curve stays rising.
    public static let bumpHeight = 0.12

    /// Highlights (−100…+100): a bump on 0.5…1, largest at 0.75.
    public static func highlights(_ v: Double, amount: Double) -> Double {
        guard v > 0.5, v < 1 else { return v }
        let b = sin(2 * .pi * (v - 0.5))
        return v + bumpHeight * amount / 100 * b * b
    }

    /// Shadows (−100…+100): a bump on 0…0.5, largest at 0.25.
    public static func shadows(_ v: Double, amount: Double) -> Double {
        guard v > 0, v < 0.5 else { return v }
        let b = sin(2 * .pi * v)
        return v + bumpHeight * amount / 100 * b * b
    }

    /// Largest move of an end by Whites or Blacks at ±100, in v.
    public static let endShift = 0.10

    /// Whites and Blacks (−100…+100 each): positive Whites clip the top
    /// (the input's white comes down), negative Whites lower the output's
    /// white; positive Blacks lift the output's black, negative Blacks clip
    /// the bottom (the input's black goes up).
    public static func ends(_ v: Double, whites: Double, blacks: Double) -> Double {
        let inLow = blacks < 0 ? endShift * -blacks / 100 : 0
        let outLow = blacks > 0 ? endShift * blacks / 100 : 0
        let inHigh = whites > 0 ? 1 - endShift * whites / 100 : 1
        let outHigh = whites < 0 ? 1 - endShift * -whites / 100 : 1
        let n = min(max((v - inLow) / (inHigh - inLow), 0), 1)
        return outLow + (outHigh - outLow) * n
    }

    /// The whole curve of `tones` at v, in 64-bit floats (the table's source).
    public static func curve(_ v: Double, tones: ToneSettings, spline: Spline) -> Double {
        var y = spline(v)
        y = contrast(y, amount: tones.contrast)
        y = highlights(y, amount: tones.highlights)
        y = shadows(y, amount: tones.shadows)
        y = ends(y, whites: tones.whites, blacks: tones.blacks)
        return min(max(y, 0), 1)
    }

    /// The curve does nothing: Linear, and no Contrast, Highlights, Shadows, Whites, Blacks.
    public static func isIdentity(_ tones: ToneSettings) -> Bool {
        tones.rendering == .linear && tones.contrast == 0 && tones.highlights == 0 && tones.shadows == 0
            && tones.whites == 0 && tones.blacks == 0
    }

    /// The table of `tones`; nil when the curve does nothing.
    public static func table(for tones: ToneSettings) -> [Float]? {
        guard !isIdentity(tones) else { return nil }
        let spline = Spline(points(tones.rendering))
        return (0..<size).map { Float(curve(Double($0) / Double(size - 1), tones: tones, spline: spline)) }
    }

    /// The table read at v (clamped to 0…1), linearly interpolated: what the kernel does.
    @inline(__always)
    public static func evaluate(_ table: [Float], _ v: Double) -> Double {
        let x = min(max(v, 0), 1) * Double(size - 1)
        let i = min(Int(x), size - 2)
        let f = x - Double(i)
        return Double(table[i]) + (Double(table[i + 1]) - Double(table[i])) * f
    }
}

/// What the tones need per pixel, resolved once (lot 3b): the exposure's
/// gain, the curve's table, the midtones' exponent. Density moves the
/// conversion's window instead (`ConversionParameters.shifted(density:)`).
public struct ToneParameters: Sendable, Hashable {
    /// 2^exposure, applied to linear light before the curve.
    public var exposureGain: Double = 1
    /// The curve on the encoded value; nil: none.
    public var curve: [Float]?
    /// 1 / γ, γ = 2^(midtones / 100): L' = L^(1/γ) on linear light, after the curve.
    public var midtoneExponent: Double = 1
    /// Soft toe and shoulder (step C): the window's ends rolled off instead
    /// of clipped, on the stretched value before everything else.
    public var softShadows = false
    public var softHighlights = false

    public init() {}

    public init(_ tones: ToneSettings) {
        exposureGain = pow(2, tones.exposure)
        curve = ToneCurve.table(for: tones)
        midtoneExponent = 1 / pow(2, tones.midtones / 100)
        softShadows = tones.softShadows
        softHighlights = tones.softHighlights
    }

    public static let identity = ToneParameters()

    /// The curve and the gamma do nothing (the soft ends act apart, `softened`).
    public var isIdentity: Bool { exposureGain == 1 && curve == nil && midtoneExponent == 1 }

    /// Half the width of a soft end, in the stretched value (step C): the
    /// shoulder runs from 1 − k to 1 + k, the toe from −k to k.
    public static let softKnee = 0.15

    /// The stretched value `n` (not yet clamped) with its soft toe and
    /// shoulder: a quadratic knee of slope 1 at its inner end and 0 at its
    /// outer end, so that what lay up to `softKnee` beyond the window still
    /// shows, compressed, and nothing inside moves elsewhere.
    @inline(__always)
    public func softened(_ n: Double) -> Double {
        let k = Self.softKnee
        if softHighlights && n > 1 - k {
            return n >= 1 + k ? 1 : n - (n - (1 - k)) * (n - (1 - k)) / (4 * k)
        }
        if softShadows && n < k {
            return n <= -k ? 0 : n + (k - n) * (k - n) / (4 * k)
        }
        return n
    }
}

extension FilmMath {
    /// The sRGB curve's encoding (IEC 61966-2-1): linear 0...1 to an encoded value.
    public static func srgbEncode(_ v: Double) -> Double {
        let x = min(max(v, 0), 1)
        return x <= 0.003_130_8 ? x * 12.92 : 1.055 * pow(x, 1 / 2.4) - 0.055
    }
}

/// What the colour needs per pixel (lot 3b, step D), resolved once: the
/// C/M/Y points per channel (cyan acts on red, magenta on green, yellow on
/// blue), global and per range, and the saturation's factor. Applied on
/// linear light after the tones (docs/decisions.md, "Lot 3b: tones and
/// colour").
public struct ColorParameters: Sendable, Hashable {
    /// Points per channel R, G, B.
    public var global: [Double] = [0, 0, 0]
    public var shadows: [Double] = [0, 0, 0]
    public var midtones: [Double] = [0, 0, 0]
    public var highlights: [Double] = [0, 0, 0]
    /// 1 + saturation / 100: 0 grey, 1 unchanged, 2 twice the chroma.
    public var saturationFactor: Double = 1

    public init() {}

    public init(_ color: ColorSettings) {
        func points(_ p: PrinterPoints) -> [Double] { [p.cyan, p.magenta, p.yellow] }
        global = points(color.global)
        shadows = points(color.shadows)
        midtones = points(color.midtones)
        highlights = points(color.highlights)
        saturationFactor = 1 + color.saturation / 100
    }

    public static let identity = ColorParameters()

    public var isIdentity: Bool { self == .identity }

    /// Rec. 709 luminance weights of linear light (the neutral axis of the saturation, and the range's v).
    public static let luminance = (0.2126, 0.7152, 0.0722)

    /// The weights of the three ranges at the encoded value v (0 black, 1
    /// white): shadows cos²(πv) on 0…0.5, midtones sin²(πv), highlights
    /// cos²(πv) on 0.5…1; they add up to 1.
    @inline(__always)
    public static func rangeWeights(_ v: Double) -> (shadows: Double, midtones: Double, highlights: Double) {
        let x = min(max(v, 0), 1)
        let c = cos(Double.pi * x), s = sin(Double.pi * x)
        return x <= 0.5 ? (c * c, s * s, 0) : (0, s * s, c * c)
    }

    /// A pixel's linear light with the colour applied (CPU reference of the kernel).
    public func apply(_ light: (Double, Double, Double)) -> (Double, Double, Double) {
        guard !isIdentity else { return light }
        let y = Self.luminance.0 * light.0 + Self.luminance.1 * light.1 + Self.luminance.2 * light.2
        let w = Self.rangeWeights(FilmMath.srgbEncode(y))
        var out = [light.0, light.1, light.2]
        for c in 0..<3 {
            let points = global[c] + w.shadows * shadows[c] + w.midtones * midtones[c] + w.highlights * highlights[c]
            out[c] = min(out[c] * pow(10, -DevelopRanges.pointDensity * points), 1)
        }
        if saturationFactor != 1 {
            let grey = Self.luminance.0 * out[0] + Self.luminance.1 * out[1] + Self.luminance.2 * out[2]
            for c in 0..<3 { out[c] = min(max(grey + saturationFactor * (out[c] - grey), 0), 1) }
        }
        return (out[0], out[1], out[2])
    }
}
