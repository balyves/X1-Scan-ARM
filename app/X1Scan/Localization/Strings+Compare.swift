// SPDX-License-Identifier: MIT
import Foundation
import X1ScanCore

/// Texts of before / after (lot 3c, step D), in the String Catalog with their French translation.
extension Strings {
    static func compareModeName(_ mode: CompareMode) -> String {
        switch mode {
        case .simple: String(localized: "compare.mode.simple", defaultValue: "Simple", comment: "Before / after mode: the rendering, the before while B is held")
        case .sideBySide: String(localized: "compare.mode.sideBySide", defaultValue: "Side by Side", comment: "Before / after mode: two images side by side")
        case .split: String(localized: "compare.mode.split", defaultValue: "Split", comment: "Before / after mode: one image, a separator between before and after")
        }
    }
    static var compareMenuTitle: String {
        String(localized: "compare.menu", defaultValue: "Before and After", comment: "View submenu and status bar menu: before / after modes")
    }
    static var compareSwap: String {
        String(localized: "compare.swap", defaultValue: "Swap Sides", comment: "Menu item: Side by Side, the before on the other side")
    }
    static func beforeSourceName(_ source: BeforeSource) -> String {
        switch source {
        case .original: String(localized: "compare.source.original", defaultValue: "Before: Image as Scanned", comment: "Menu item: the before shows the image as scanned (the negative)")
        case .baseConversion: String(localized: "compare.source.base", defaultValue: "Before: Base Conversion", comment: "Menu item: the before shows the conversion with neutral tones and colour")
        }
    }
    /// The label over the before: what it shows.
    static func beforeLabel(_ source: BeforeSource, negative: Bool) -> String {
        switch source {
        case .baseConversion: String(localized: "compare.label.base", defaultValue: "Before · base conversion", comment: "Label over the before image: the conversion with neutral tones and colour")
        case .original where negative: String(localized: "compare.label.negative", defaultValue: "Before · negative", comment: "Label over the before image of a negative")
        case .original: String(localized: "compare.label.original", defaultValue: "Before · original", comment: "Label over the before image of a positive: the image analysed")
        }
    }
    static var afterLabel: String {
        String(localized: "compare.label.after", defaultValue: "After · rendering", comment: "Label over the after image: the rendering")
    }
    static var separatorLeft: String {
        String(localized: "compare.separator.left", defaultValue: "Move the separator left", comment: "VoiceOver action of the image in Split mode")
    }
    static var separatorRight: String {
        String(localized: "compare.separator.right", defaultValue: "Move the separator right", comment: "VoiceOver action of the image in Split mode")
    }
    static var cycleCompareAction: String {
        String(localized: "compare.cycle.action", defaultValue: "Next before and after mode", comment: "VoiceOver action of the image: Y")
    }
    static var canvasLabel: String {
        String(localized: "canvas.label", defaultValue: "Image", comment: "VoiceOver label of the image area")
    }
    static func compareModeAnnouncement(_ mode: CompareMode) -> String {
        let name = compareModeName(mode)
        return String(localized: "compare.mode.announce", defaultValue: "Before and after: \(name)",
                      comment: "VoiceOver announcement after Y: the before / after mode now shown")
    }
    static var baseConversionNeedsConversion: String {
        String(localized: "compare.base.help", defaultValue: "Needs a converted image (Develop › Conversion).",
               comment: "Tooltip of the status bar menu's base conversion item without a conversion")
    }
}
