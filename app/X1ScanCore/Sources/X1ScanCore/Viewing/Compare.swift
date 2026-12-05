// SPDX-License-Identifier: MIT
import Foundation

/// Before / after (lot 3c, step D): how the image area compares the
/// rendering with what it started from. Display only: nothing changes in
/// the image, the exports or the recipe.
public enum CompareMode: String, Sendable, Hashable, CaseIterable {
    /// The rendering; the before while B is held.
    case simple
    /// Before and after side by side, zoom and scrolling shared; the tools act on the after.
    case sideBySide
    /// One image, the before on one side of a separator that can be dragged.
    case split

    /// The next mode, for Y: Simple → Side by Side → Split → Simple.
    public var next: CompareMode {
        let all = Self.allCases
        return all[(all.firstIndex(of: self)! + 1) % all.count]
    }
}

/// What the before of a negative shows: the base conversion by default
/// (the film converted, with neutral tones and colour, Linear rendering, to
/// judge what the tones and colour do; user's tests of 2026-12-05), or the
/// image as scanned (the raw negative). A positive's before is always its
/// original, the image analysed.
public enum BeforeSource: String, Sendable, Hashable, CaseIterable {
    case original
    case baseConversion
}

/// The separator of the Split mode, as a share of the image area's width
/// from its left edge: the before on the left.
public enum CompareSplit {
    public static let initial = 0.5
    /// Never closer than this to an edge, so that it can always be grabbed again.
    public static let edge = 0.02

    public static func clamped(_ share: Double) -> Double {
        guard share.isFinite else { return initial }
        return min(max(share, edge), 1 - edge)
    }
}
