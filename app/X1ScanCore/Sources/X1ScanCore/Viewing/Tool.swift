// SPDX-License-Identifier: MIT

/// Tools of the vertical tool bar.
public enum Tool: String, Sendable, Hashable, CaseIterable, Codable {
    /// Move the image (hand).
    case hand
    /// Click to zoom in, Option-click to zoom out.
    case zoom
    /// Draw, move and resize the crop frame (lot 1). Never sent to the scanner:
    /// applied to the exported file.
    case crop
    /// The straightening rule (lot 1): a line along what should be horizontal or vertical.
    case straighten
    /// The base pipette (lot 3a): a click on the clear edge of a negative
    /// measures its film base, with a pixel loupe. Never sent to the scanner.
    case basePipette
    /// The neutral grey pipette (lot 3b, step D3): a click on what should be
    /// grey sets Develop › Colour's global C/M/Y points. Never sent to the scanner.
    case greyPipette

    /// A pipette: its loupe, its banner, Return keeps, Esc cancels.
    public var isPipette: Bool { self == .basePipette || self == .greyPipette }

    /// Single-key shortcut, as in image editors.
    public var key: Character {
        switch self {
        case .hand: "h"
        case .zoom: "z"
        case .crop: "c"
        case .straighten: "r"
        case .basePipette: "i"
        case .greyPipette: "n"  // neutral, the same letter in French and English (plan of lot 3b)
        }
    }

    /// Only these work at this stage.
    public var isImplemented: Bool { true }
}

/// The selected tool, and the hand that Space gives while it is held.
public struct ToolState: Sendable, Hashable {
    public var selected: Tool = .hand
    public var spaceHeld = false
    /// Space held with ⌘ or ⌥ (lot 3c, the user's request of 2026-12-05): the Zoom instead of the Hand, in with ⌘, out with ⌥
    /// (the click reads ⌥ as for the Zoom tool).
    public var spaceZoom = false
    /// Z held (lot 3c): the tool Z replaced, given back when Z is released
    /// after being held or used (`returnsAfterZoomKey`); a short press keeps the Zoom.
    public var springZoom: SpringZoom?

    public struct SpringZoom: Sendable, Hashable {
        public var previous: Tool
        /// When Z went down, in the events' clock (seconds).
        public var pressedAt: Double
        /// The Zoom clicked meanwhile.
        public var used = false

        public init(previous: Tool, pressedAt: Double) {
            self.previous = previous
            self.pressedAt = pressedAt
        }
    }

    /// Held at least this long, Z gives the previous tool back on release.
    public static let springHold = 0.35

    public init() {}

    /// The tool that handles the mouse right now.
    public var effective: Tool { spaceHeld ? (spaceZoom ? .zoom : .hand) : selected }

    /// Z released at `time`: the tool to go back to, nil to keep the Zoom
    /// (a short press without a click, as a tool key).
    public func returnsAfterZoomKey(at time: Double) -> Tool? {
        guard let spring = springZoom, spring.previous != .zoom else { return nil }
        return spring.used || time - spring.pressedAt >= Self.springHold ? spring.previous : nil
    }

    /// The crop options are shown at the top of the panel.
    public var showsCropOptions: Bool { selected == .crop || selected == .straighten }
}
