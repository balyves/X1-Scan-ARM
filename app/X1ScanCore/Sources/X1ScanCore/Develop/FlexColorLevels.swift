// SPDX-License-Identifier: MIT
import Foundation

/// FlexColor's levels (lot 4, step B; docs/decisions.md, "Lot 4: FlexColor
/// heritage", option B): black, white and grey per channel, as FlexColor's
/// histogram tool stores them, applied the way it does
/// [hypothesis, docs/hypotheses.md]:
///
/// - FlexColor works on values encoded with a gamma of 2: p = √T for a
///   positive, p = 1 − √T for a negative (levels set on the inverted image;
///   a B&W negative on the mean of the channels);
/// - each channel is stretched linearly in p between its black and white,
///   then raised to 1 / f (its grey's midtone factor), and the result,
///   still encoded with a gamma of 2, is linear light o².
///
/// So the linear light of a channel is n^(2 / f), n the stretched value.
/// The master's grey is not here: it is the recipe's Midtones (lot 4,
/// step B). The master's black and white are the envelope of the channels
/// [hypothesis] and are kept for the record only.
public struct FlexColorLevels: Sendable, Hashable, Codable {
    /// Applied (Develop › Conversion › FlexColor levels); off: Auto's levels.
    public var enabled = true
    /// 8-bit levels (0…255, fractional), [master, R, G, B].
    public var shadow: [Double]
    public var highlight: [Double]
    /// [master, R, G, B], 0…255, 128 neutral.
    public var gray: [Int]

    /// The encoding FlexColor's levels work on (a gamma of 2) [hypothesis].
    public static let workingGamma = 2.0
    /// Narrowest span between a channel's black and white, in 8-bit levels.
    public static let minimumSpan = 1.0

    public init(shadow: [Double], highlight: [Double], gray: [Int] = [128, 128, 128, 128], enabled: Bool = true) {
        self.enabled = enabled
        self.shadow = Self.four(shadow, fallback: 0)
        self.highlight = Self.four(highlight, fallback: 255)
        self.gray = Self.four(gray.map(Double.init), fallback: 128).map { Int($0.rounded()) }
    }

    /// The levels of a FlexColor setting; nil without its shadow and highlight.
    public init?(_ settings: FlexColorSettings) {
        guard let shadow = settings.shadow, let highlight = settings.highlight else { return nil }
        self.init(shadow: shadow.map(FlexColorSettings.level), highlight: highlight.map(FlexColorSettings.level),
                  gray: settings.gray ?? [128, 128, 128, 128])
    }

    /// Four values within 0…255; `fallback` for a missing or invalid one.
    private static func four(_ values: [Double], fallback: Double) -> [Double] {
        (0..<4).map { (i: Int) -> Double in
            guard i < values.count, values[i].isFinite else { return fallback }
            return min(max(values[i], 0), 255)
        }
    }

    /// Channel `c` (0 R, 1 G, 2 B): its black and white as fractions of
    /// the encoded value, the white at least `minimumSpan` above the black.
    public func bounds(channel c: Int) -> (black: Double, white: Double) {
        let black = min(shadow[c + 1], 255 - Self.minimumSpan)
        let white = max(highlight[c + 1], black + Self.minimumSpan)
        return (black / 255, white / 255)
    }

    /// Channel `c`'s exponent from the stretched value to linear light:
    /// 2 / f, f the midtone factor of its grey.
    public func exponent(channel c: Int) -> Double {
        Self.workingGamma / FlexColorSettings.midtoneFactor(gray: gray[c + 1])
    }

    private enum CodingKeys: String, CodingKey { case enabled, shadow, highlight, gray }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(shadow: try c.decode([Double].self, forKey: .shadow),
                  highlight: try c.decode([Double].self, forKey: .highlight),
                  gray: try c.decodeIfPresent([Int].self, forKey: .gray) ?? [128, 128, 128, 128],
                  enabled: try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true)
    }
}
