// SPDX-License-Identifier: MIT
import Foundation

/// The named tone renderings (lot 3b): curves applied after the inversion,
/// the same for every film type. `linear` is lot 3a's rendering, the
/// default (user's decision of 2026-11-30).
public enum ToneRendering: String, Sendable, Hashable, Codable, CaseIterable {
    case linear
    case standard
    case contrasted
    case soft

    /// The next rendering in the menu's order, wrapping around (the ‹ › arrows).
    public var next: ToneRendering {
        let all = Self.allCases
        return all[(all.firstIndex(of: self)! + 1) % all.count]
    }

    /// The previous rendering in the menu's order, wrapping around.
    public var previous: ToneRendering {
        let all = Self.allCases
        return all[(all.firstIndex(of: self)! + all.count - 1) % all.count]
    }
}

/// The density window the tones print (lot 3b, step C): its bounds in
/// densities above the base (a negative) or densities of the film (a
/// positive). Nil in `ToneSettings`: the window measured by Auto.
public struct DensityWindow: Sendable, Hashable, Codable {
    public var low: Double
    public var high: Double

    /// The densities a window can reach.
    public static let limits: ClosedRange<Double> = -0.5...5
    /// The narrowest window.
    public static let minimumWidth = 0.05

    public init(low: Double, high: Double) {
        let l = DevelopRanges.clamp(low, to: Self.limits, default: 0)
        let h = DevelopRanges.clamp(high, to: Self.limits, default: 1)
        self.low = min(l, Self.limits.upperBound - Self.minimumWidth)
        self.high = max(h, self.low + Self.minimumWidth)
    }

    public var width: Double { high - low }

    private enum CodingKeys: String, CodingKey { case low, high }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(low: try c.decode(Double.self, forKey: .low), high: try c.decode(Double.self, forKey: .high))
    }
}

/// The bounds of every tone and colour setting (lot 3b, plan validated on
/// 2026-11-30), and how a value read from a file is brought inside them.
public enum DevelopRanges {
    /// Exposure, in stops (IL / EV), a gain in linear light before the curves.
    public static let exposure: ClosedRange<Double> = -2...2
    /// Density, in D: moves the density window.
    public static let density: ClosedRange<Double> = -0.5...0.5
    /// Contrast, Highlights, Shadows, Whites, Blacks, Midtones, Saturation.
    public static let slider: ClosedRange<Double> = -100...100
    /// Cyan, magenta, yellow, in printer points (1 point = `pointDensity` D).
    public static let points: ClosedRange<Double> = -20...20
    /// One printer point, in density (about 1/12 of a stop).
    public static let pointDensity = 0.025

    /// `value` inside `range`; `fallback` when it is not a number.
    public static func clamp(_ value: Double, to range: ClosedRange<Double>, default fallback: Double) -> Double {
        guard value.isFinite else { return fallback }
        return min(max(value, range.lowerBound), range.upperBound)
    }
}

/// The tones of a recipe (lot 3b), applied after the conversion, in this
/// order: exposure, rendering curve and tone settings, midtones
/// (docs/decisions.md, "Lot 3b: order of operations"). Every value at its
/// default leaves the image as lot 3a rendered it.
public struct ToneSettings: Sendable, Hashable, Codable {
    /// Stops, −2…+2.
    public var exposure = 0.0
    public var rendering = ToneRendering.linear
    /// D, −0.5…+0.5.
    public var density = 0.0
    /// −100…+100 each.
    public var contrast = 0.0
    public var highlights = 0.0
    public var shadows = 0.0
    public var whites = 0.0
    public var blacks = 0.0
    /// −100…+100: a strict gamma, γ = 2^(midtones / 100).
    public var midtones = 0.0
    /// The density window; nil: the one Auto measures.
    public var window: DensityWindow?
    /// Toe and shoulder of the curve softened (step C).
    public var softShadows = false
    public var softHighlights = false

    public init() {}

    public static let neutral = ToneSettings()

    /// Nothing changes the image.
    public var isNeutral: Bool { self == .neutral }

    /// Every number brought inside its range (a value from a file or a field).
    public mutating func clampValues() {
        exposure = DevelopRanges.clamp(exposure, to: DevelopRanges.exposure, default: 0)
        density = DevelopRanges.clamp(density, to: DevelopRanges.density, default: 0)
        contrast = DevelopRanges.clamp(contrast, to: DevelopRanges.slider, default: 0)
        highlights = DevelopRanges.clamp(highlights, to: DevelopRanges.slider, default: 0)
        shadows = DevelopRanges.clamp(shadows, to: DevelopRanges.slider, default: 0)
        whites = DevelopRanges.clamp(whites, to: DevelopRanges.slider, default: 0)
        blacks = DevelopRanges.clamp(blacks, to: DevelopRanges.slider, default: 0)
        midtones = DevelopRanges.clamp(midtones, to: DevelopRanges.slider, default: 0)
    }

    private enum CodingKeys: String, CodingKey {
        case exposure, rendering, density, contrast, highlights, shadows, whites, blacks, midtones, window,
             softShadows, softHighlights
    }

    /// Missing keys take their default; numbers out of range are brought
    /// inside it; an unknown rendering makes the recipe unreadable (written
    /// by a newer version, which also writes a newer recipe version).
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        exposure = try c.decodeIfPresent(Double.self, forKey: .exposure) ?? 0
        rendering = try c.decodeIfPresent(ToneRendering.self, forKey: .rendering) ?? .linear
        density = try c.decodeIfPresent(Double.self, forKey: .density) ?? 0
        contrast = try c.decodeIfPresent(Double.self, forKey: .contrast) ?? 0
        highlights = try c.decodeIfPresent(Double.self, forKey: .highlights) ?? 0
        shadows = try c.decodeIfPresent(Double.self, forKey: .shadows) ?? 0
        whites = try c.decodeIfPresent(Double.self, forKey: .whites) ?? 0
        blacks = try c.decodeIfPresent(Double.self, forKey: .blacks) ?? 0
        midtones = try c.decodeIfPresent(Double.self, forKey: .midtones) ?? 0
        window = try c.decodeIfPresent(DensityWindow.self, forKey: .window)
        softShadows = try c.decodeIfPresent(Bool.self, forKey: .softShadows) ?? false
        softHighlights = try c.decodeIfPresent(Bool.self, forKey: .softHighlights) ?? false
        clampValues()
    }
}

/// A cyan / magenta / yellow balance, in printer points: +1 cyan takes
/// `DevelopRanges.pointDensity` D of red away, +1 magenta of green, +1
/// yellow of blue.
public struct PrinterPoints: Sendable, Hashable, Codable {
    public var cyan = 0.0
    public var magenta = 0.0
    public var yellow = 0.0

    public init(cyan: Double = 0, magenta: Double = 0, yellow: Double = 0) {
        self.cyan = cyan
        self.magenta = magenta
        self.yellow = yellow
    }

    public static let zero = PrinterPoints()
    public var isZero: Bool { self == .zero }

    /// Every value inside ±20 points, to the tenth (the pipette's precision).
    public mutating func clampValues() {
        func tidy(_ v: Double) -> Double {
            (DevelopRanges.clamp(v, to: DevelopRanges.points, default: 0) * 10).rounded() / 10
        }
        cyan = tidy(cyan)
        magenta = tidy(magenta)
        yellow = tidy(yellow)
    }

    private enum CodingKeys: String, CodingKey { case cyan, magenta, yellow }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        cyan = try c.decodeIfPresent(Double.self, forKey: .cyan) ?? 0
        magenta = try c.decodeIfPresent(Double.self, forKey: .magenta) ?? 0
        yellow = try c.decodeIfPresent(Double.self, forKey: .yellow) ?? 0
        clampValues()
    }
}

/// The part of the tones a C/M/J balance acts on (Develop › Colour, lot 3b
/// step D2): every tone, or one of the three ranges.
public enum ColorRange: String, Sendable, Hashable, CaseIterable {
    case global
    case highlights
    case midtones
    case shadows
}

extension ColorSettings {
    /// The points of `range`.
    public subscript(range: ColorRange) -> PrinterPoints {
        get {
            switch range {
            case .global: global
            case .highlights: highlights
            case .midtones: midtones
            case .shadows: shadows
            }
        }
        set {
            switch range {
            case .global: global = newValue
            case .highlights: highlights = newValue
            case .midtones: midtones = newValue
            case .shadows: shadows = newValue
            }
        }
    }
}

/// The colour of a recipe (lot 3b), applied after the tones: the C/M/J
/// balance (global, then by range), then the saturation.
public struct ColorSettings: Sendable, Hashable, Codable {
    public var global = PrinterPoints()
    public var highlights = PrinterPoints()
    public var midtones = PrinterPoints()
    public var shadows = PrinterPoints()
    /// −100…+100.
    public var saturation = 0.0

    public init() {}

    public static let neutral = ColorSettings()

    public var isNeutral: Bool { self == .neutral }

    private enum CodingKeys: String, CodingKey { case global, highlights, midtones, shadows, saturation }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        global = try c.decodeIfPresent(PrinterPoints.self, forKey: .global) ?? .zero
        highlights = try c.decodeIfPresent(PrinterPoints.self, forKey: .highlights) ?? .zero
        midtones = try c.decodeIfPresent(PrinterPoints.self, forKey: .midtones) ?? .zero
        shadows = try c.decodeIfPresent(PrinterPoints.self, forKey: .shadows) ?? .zero
        saturation = DevelopRanges.clamp(try c.decodeIfPresent(Double.self, forKey: .saturation) ?? 0,
                                         to: DevelopRanges.slider, default: 0)
    }
}
