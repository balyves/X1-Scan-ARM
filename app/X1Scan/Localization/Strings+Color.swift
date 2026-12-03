// SPDX-License-Identifier: MIT
import Foundation
import X1ScanCore

/// Texts of Develop › Colour (lot 3b, step D), in the String Catalog with their French translation.
extension Strings {
    static var panelSectionColor: String {
        String(localized: "panel.section.color", defaultValue: "Colour", comment: "Panel section (Develop tab): C/M/Y balance, saturation, neutral grey pipette")
    }
    static var colorNeedsConversion: String {
        String(localized: "color.needConversion", defaultValue: "Convert the image in Conversion to adjust the colour.", comment: "Develop panel, Colour section without a converted image: what to do")
    }
    static var colorBalance: String {
        String(localized: "color.balance", defaultValue: "Balance", comment: "Develop › Colour label: the menu of the range the C/M/Y sliders act on")
    }
    static var colorBalanceHelp: String {
        String(localized: "color.balance.help", defaultValue: "The tones the cyan, magenta and yellow below act on: all of them, or the highlights, midtones or shadows only.", comment: "Tooltip of Develop › Colour › Balance")
    }
    static func colorRangeName(_ range: ColorRange) -> String {
        switch range {
        case .global: String(localized: "color.range.global", defaultValue: "Global", comment: "Develop › Colour › Balance menu item: every tone")
        case .highlights: String(localized: "color.range.highlights", defaultValue: "Highlights", comment: "Develop › Colour › Balance menu item")
        case .midtones: String(localized: "color.range.midtones", defaultValue: "Midtones", comment: "Develop › Colour › Balance menu item")
        case .shadows: String(localized: "color.range.shadows", defaultValue: "Shadows", comment: "Develop › Colour › Balance menu item")
        }
    }
    static var colorCyan: String {
        String(localized: "color.cyan", defaultValue: "Cyan", comment: "Develop › Colour label: cyan printer points")
    }
    static var colorMagenta: String {
        String(localized: "color.magenta", defaultValue: "Magenta", comment: "Develop › Colour label: magenta printer points")
    }
    static var colorYellow: String {
        String(localized: "color.yellow", defaultValue: "Yellow", comment: "Develop › Colour label: yellow printer points")
    }
    static var pointsUnit: String {
        String(localized: "color.unit.points", defaultValue: "pt", comment: "Unit of the C/M/Y balance: printer points (1 point = 0.025 D)")
    }
    static var colorCyanHelp: String {
        String(localized: "color.cyan.help", defaultValue: "Printer points of cyan (1 point = 0.025 D): more cyan takes red away; negative adds red.", comment: "Tooltip of Develop › Colour › Cyan")
    }
    static var colorMagentaHelp: String {
        String(localized: "color.magenta.help", defaultValue: "Printer points of magenta (1 point = 0.025 D): more magenta takes green away; negative adds green.", comment: "Tooltip of Develop › Colour › Magenta")
    }
    static var colorYellowHelp: String {
        String(localized: "color.yellow.help", defaultValue: "Printer points of yellow (1 point = 0.025 D): more yellow takes blue away; negative adds blue.", comment: "Tooltip of Develop › Colour › Yellow")
    }
    static var colorSaturation: String {
        String(localized: "color.saturation", defaultValue: "Saturation", comment: "Develop › Colour label")
    }
    static var colorSaturationHelp: String {
        String(localized: "color.saturation.help", defaultValue: "Stronger or weaker colours around the grey of the same luminance: −100 gives black and white; greys do not move.", comment: "Tooltip of Develop › Colour › Saturation")
    }
    /// Edit › Undo: "Cyan (Shadows)"; the range only when not Global.
    static func colorChangeAction(_ label: String, range: ColorRange) -> String {
        guard range != .global else { return toneChangeAction(label) }
        let named = String(localized: "color.change.ranged", defaultValue: "\(label) (\(colorRangeName(range)))", comment: "Edit › Undo name of a C/M/Y change in a range: the colour, then the range, e.g. “Cyan (Shadows)”")
        return toneChangeAction(named)
    }
    static var colorReset: String {
        String(localized: "color.reset", defaultValue: "Reset Colour", comment: "VoiceOver label of the Reset button of Develop › Colour")
    }
    static var colorResetHelp: String {
        String(localized: "color.reset.help", defaultValue: "Every colour setting back to neutral, in every range.", comment: "Tooltip of the Reset button of Develop › Colour")
    }
    static var colorResetAction: String {
        String(localized: "color.reset.action", defaultValue: "Reset Colour", comment: "Edit menu: Undo Reset Colour")
    }
    /// A number to the tenth with a true minus sign (U+2212), as the angle's summary.
    static func signed(_ value: Double) -> String {
        let text = abs(value).formatted(.number.precision(.fractionLength(0...1)).grouping(.never))
        return (value <= -0.05 ? "\u{2212}" : "") + text
    }
    /// Colour folded: "Neutral", or the global points and the saturation ("C 2 · M −1 · Y 0 · S 10").
    static func colorSummary(_ color: ColorSettings) -> String {
        guard !color.isNeutral else {
            return String(localized: "color.summary.neutral", defaultValue: "Neutral", comment: "Develop › Colour folded: no colour setting")
        }
        let g = color.global
        let points = String(localized: "color.summary.points", defaultValue: "C \(signed(g.cyan)) · M \(signed(g.magenta)) · Y \(signed(g.yellow))", comment: "Develop › Colour folded: the global cyan, magenta, yellow points (initials in the language)")
        var parts = [points]
        if !(color.highlights.isZero && color.midtones.isZero && color.shadows.isZero) {
            parts.append(String(localized: "color.summary.ranges", defaultValue: "ranges", comment: "Develop › Colour folded: some range has its own points"))
        }
        if color.saturation != 0 {
            parts.append(String(localized: "color.summary.saturation", defaultValue: "Sat. \(signed(color.saturation))", comment: "Develop › Colour folded: the saturation, abbreviated"))
        }
        return parts.joined(separator: " · ")
    }
}
