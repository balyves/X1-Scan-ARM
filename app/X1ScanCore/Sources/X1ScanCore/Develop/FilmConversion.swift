// SPDX-License-Identifier: MIT
import CoreGraphics
import Foundation

/// The film type of Prepare › Original is also the conversion's (lot 3a):
/// a positive (slide) is stretched, a colour negative inverted in densities
/// with its base removed, a black and white negative averaged then inverted.
extension FilmType {
    public var isNegative: Bool { self != .positive }
}

/// The interpretation of the scanner's colours before the conversion. Only
/// the neutral one exists until the scanner profile (lot 2b): no profile, no
/// film interpretation. The place where lot 2b plugs its profile in.
public enum InputProfile: String, Sendable, Hashable, Codable {
    /// "Neutral (no profile)": the scanner's values used as they are.
    case neutral
}

/// The clear film base of a negative: what the unexposed film lets through.
/// Kept as linear transmissions (0...1) per channel, R, G, B.
public struct FilmBase: Sendable, Hashable, Codable {
    public enum Origin: String, Sendable, Hashable, Codable {
        /// Estimated from the brightest pixels of the image (no pipette yet).
        case estimated
        /// Measured with the base pipette on the clear film edge (lot 3a, step D).
        case measured
        /// Taken from the roll ("Apply this base to the roll", lot 3a).
        case roll
    }

    /// Linear transmissions, R, G, B, each in (0, 1].
    public var transmission: [Double]
    public var origin: Origin
    /// Where it was measured: the centre, in source pixels; nil when estimated.
    public var point: CGPoint?
    /// Side of the square measured, in source pixels (5 by default); nil when estimated.
    public var size: Int?
    /// The roll it was applied to, for `.roll` and for a measure applied to the roll.
    public var roll: String?

    public init(transmission: [Double], origin: Origin, point: CGPoint? = nil, size: Int? = nil, roll: String? = nil) {
        precondition(transmission.count == 3, "a base has three channels")
        self.transmission = transmission.map { FilmMath.clampTransmission($0) }
        self.origin = origin
        self.point = point
        self.size = size
        self.roll = roll
    }

    /// Densities of the base, R, G, B (log10 of 1 / transmission).
    public var densities: [Double] { transmission.map(FilmMath.density) }

    private enum CodingKeys: String, CodingKey { case transmission, origin, point, size, roll }

    /// A recipe file can be edited by hand or written by a newer version:
    /// three finite transmissions above 0 are required, then bounded, so that
    /// a damaged base is refused (the recipe is reported unreadable) instead
    /// of reaching the conversion.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let values = try c.decode([Double].self, forKey: .transmission)
        guard values.count == 3, values.allSatisfy({ $0.isFinite && $0 > 0 }) else {
            throw DecodingError.dataCorruptedError(forKey: .transmission, in: c,
                                                   debugDescription: "a base needs three transmissions above 0")
        }
        transmission = values.map(FilmMath.clampTransmission)
        origin = try c.decode(Origin.self, forKey: .origin)
        point = try c.decodeIfPresent(CGPoint.self, forKey: .point)
        size = try c.decodeIfPresent(Int.self, forKey: .size)
        roll = try c.decodeIfPresent(String.self, forKey: .roll)
    }
}

/// The conversion of a recipe (lot 3a): film type, base, analysis margin.
/// Applied after the geometry and before the tones (lot 3b), in that order
/// (docs/decisions.md, "Order of operations").
public struct ConversionSettings: Sendable, Hashable, Codable {
    public var filmType: FilmType = .positive
    /// False: the image is shown raw (a negative stays a negative), the
    /// settings kept ("Undo conversion").
    public var enabled = true
    /// The film base; nil: estimated from the image when needed.
    public var base: FilmBase?
    /// Fraction of the frame's width and height left out on each side by the
    /// automatic measures (levels): 0...0.10, 0.03 by default.
    public var analysisMargin: Double = ConversionSettings.defaultMargin
    public var profile: InputProfile = .neutral
    /// Percentiles of the provisional starting levels (lot 3a); fixed here,
    /// a setting from lot 3b. Kept in the recipe so that a recipe renders the
    /// same later.
    public var blackPercentile: Double = ConversionSettings.defaultBlackPercentile
    public var whitePercentile: Double = ConversionSettings.defaultWhitePercentile
    /// FlexColor's levels taken from a 3F or a preset (lot 4); while on, they
    /// replace Auto's levels and the density window. Nil: none.
    public var flexColorLevels: FlexColorLevels?

    /// The FlexColor levels in use: set and on.
    public var activeFlexColorLevels: FlexColorLevels? { flexColorLevels.flatMap { $0.enabled ? $0 : nil } }

    public static let defaultMargin = 0.03
    public static let marginRange: ClosedRange<Double> = 0...0.10
    public static let defaultBlackPercentile = 0.001
    public static let defaultWhitePercentile = 0.999

    public init(filmType: FilmType = .positive, enabled: Bool = true, base: FilmBase? = nil) {
        self.filmType = filmType
        self.enabled = enabled
        self.base = base
    }

    public mutating func setMargin(_ value: Double) {
        let clamped = min(max(value.isFinite ? value : Self.defaultMargin, Self.marginRange.lowerBound), Self.marginRange.upperBound)
        analysisMargin = (clamped * 10_000).rounded() / 10_000  // 0.035, not 0.035000000000000003
    }

    private enum CodingKeys: String, CodingKey {
        case filmType, enabled, base, analysisMargin, profile, blackPercentile, whitePercentile, flexColorLevels
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        filmType = try c.decodeIfPresent(FilmType.self, forKey: .filmType) ?? .positive
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        base = try c.decodeIfPresent(FilmBase.self, forKey: .base)
        var margin = try c.decodeIfPresent(Double.self, forKey: .analysisMargin) ?? Self.defaultMargin
        margin = min(max(margin, Self.marginRange.lowerBound), Self.marginRange.upperBound)
        analysisMargin = margin
        profile = try c.decodeIfPresent(InputProfile.self, forKey: .profile) ?? .neutral
        blackPercentile = try c.decodeIfPresent(Double.self, forKey: .blackPercentile) ?? Self.defaultBlackPercentile
        whitePercentile = try c.decodeIfPresent(Double.self, forKey: .whitePercentile) ?? Self.defaultWhitePercentile
        flexColorLevels = try c.decodeIfPresent(FlexColorLevels.self, forKey: .flexColorLevels)
    }
}

/// Densities and transmissions (lot 3a). A sample of 16 bits is a linear
/// transmission: 65 535 is everything the scanner lets through.
public enum FilmMath {
    /// The smallest transmission used: one step of 16 bits (density 4.8).
    public static let minimumTransmission = 1.0 / 65_535.0

    public static func clampTransmission(_ t: Double) -> Double {
        t.isFinite ? min(max(t, minimumTransmission), 1) : minimumTransmission
    }

    /// Optical density: log10(1 / transmission).
    public static func density(_ transmission: Double) -> Double {
        -log10(clampTransmission(transmission))
    }

    /// The sRGB curve's decoding (IEC 61966-2-1): an encoded value 0...1 to linear.
    public static func srgbDecode(_ v: Double) -> Double {
        let x = min(max(v, 0), 1)
        return x <= 0.040_45 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4)
    }
}
