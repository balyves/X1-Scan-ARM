// SPDX-License-Identifier: MIT
import Foundation
import X1ScanCore

/// Texts of Develop › Tones (lot 3b), in the String Catalog with their French translation.
extension Strings {
    static var panelSectionTones: String {
        String(localized: "panel.section.tones", defaultValue: "Tones", comment: "Panel section (Develop tab): exposure, rendering, contrast, highlights, shadows, whites, blacks, midtones")
    }
    static var tonesNeedConversion: String {
        String(localized: "tones.needConversion", defaultValue: "Convert the image in Conversion to adjust the tones.", comment: "Develop panel, Tones section without a converted image: what to do")
    }
    static var toneExposure: String {
        String(localized: "tones.exposure", defaultValue: "Exposure", comment: "Develop › Tones label: exposure in stops")
    }
    static var stopsUnit: String {
        String(localized: "tones.unit.stops", defaultValue: "EV", comment: "Unit of exposure: stops (EV in English, IL in French)")
    }
    static var toneExposureHelp: String {
        String(localized: "tones.exposure.help", defaultValue: "Brightens or darkens the whole image, in stops, before the rendering curve.", comment: "Tooltip of Develop › Tones › Exposure")
    }
    static var toneRendering: String {
        String(localized: "tones.rendering", defaultValue: "Rendering", comment: "Develop › Tones label: the named tone curve")
    }
    static var toneRenderingHelp: String {
        String(localized: "tones.rendering.help", defaultValue: "Tone curve applied after the inversion, the same for every film: Linear keeps the conversion as it is.", comment: "Tooltip of the Rendering menu of Develop › Tones")
    }
    static var toneRenderingLinear: String {
        String(localized: "tones.rendering.linear", defaultValue: "Linear", comment: "Tone rendering name: no curve")
    }
    static var toneRenderingStandard: String {
        String(localized: "tones.rendering.standard", defaultValue: "Standard", comment: "Tone rendering name: a gentle S curve")
    }
    static var toneRenderingContrasted: String {
        String(localized: "tones.rendering.contrasted", defaultValue: "Contrasted", comment: "Tone rendering name: a strong S curve")
    }
    static var toneRenderingSoft: String {
        String(localized: "tones.rendering.soft", defaultValue: "Soft", comment: "Tone rendering name: a flatter curve")
    }
    static var toneRenderingPrevious: String {
        String(localized: "tones.rendering.previous", defaultValue: "Previous Rendering", comment: "VoiceOver label of the ‹ button of Develop › Tones › Rendering")
    }
    static var toneRenderingNext: String {
        String(localized: "tones.rendering.next", defaultValue: "Next Rendering", comment: "VoiceOver label of the › button of Develop › Tones › Rendering")
    }
    static var toneRenderingPreviousHelp: String {
        String(localized: "tones.rendering.previous.help", defaultValue: "The previous rendering of the menu, without opening it.", comment: "Tooltip of the ‹ button of Develop › Tones › Rendering")
    }
    static var toneRenderingNextHelp: String {
        String(localized: "tones.rendering.next.help", defaultValue: "The next rendering of the menu, without opening it.", comment: "Tooltip of the › button of Develop › Tones › Rendering")
    }
    static var toneDensity: String {
        String(localized: "tones.density", defaultValue: "Density", comment: "Develop › Tones label: density shift of the print")
    }
    static var toneDensityHelp: String {
        String(localized: "tones.density.help", defaultValue: "Moves the range of densities printed, in D: higher prints denser (darker), as a longer exposure of a print.", comment: "Tooltip of Develop › Tones › Density")
    }
    static var toneContrast: String {
        String(localized: "tones.contrast", defaultValue: "Contrast", comment: "Develop › Tones label")
    }
    static var toneContrastHelp: String {
        String(localized: "tones.contrast.help", defaultValue: "Steepens or flattens the middle of the curve; black, middle grey and white stay.", comment: "Tooltip of Develop › Tones › Contrast")
    }
    static var toneHighlights: String {
        String(localized: "tones.highlights", defaultValue: "Highlights", comment: "Develop › Tones label")
    }
    static var toneHighlightsHelp: String {
        String(localized: "tones.highlights.help", defaultValue: "Brightens or darkens the light tones, most around three quarters, without moving white.", comment: "Tooltip of Develop › Tones › Highlights")
    }
    static var toneShadows: String {
        String(localized: "tones.shadows", defaultValue: "Shadows", comment: "Develop › Tones label")
    }
    static var toneShadowsHelp: String {
        String(localized: "tones.shadows.help", defaultValue: "Brightens or darkens the dark tones, most around one quarter, without moving black.", comment: "Tooltip of Develop › Tones › Shadows")
    }
    static var toneWhites: String {
        String(localized: "tones.whites", defaultValue: "Whites", comment: "Develop › Tones label")
    }
    static var toneWhitesHelp: String {
        String(localized: "tones.whites.help", defaultValue: "Positive: the lightest tones become white (clipped). Negative: white becomes a light grey.", comment: "Tooltip of Develop › Tones › Whites")
    }
    static var toneBlacks: String {
        String(localized: "tones.blacks", defaultValue: "Blacks", comment: "Develop › Tones label")
    }
    static var toneBlacksHelp: String {
        String(localized: "tones.blacks.help", defaultValue: "Positive: black becomes a dark grey. Negative: the darkest tones become black (clipped).", comment: "Tooltip of Develop › Tones › Blacks")
    }
    static var toneMidtones: String {
        String(localized: "tones.midtones", defaultValue: "Midtones", comment: "Develop › Tones label: strict gamma")
    }
    static func toneMidtonesHelp(gamma: Double) -> String {
        let text = gamma.formatted(.number.precision(.fractionLength(2)))
        return String(localized: "tones.midtones.help", defaultValue: "A strict gamma on the midtones, black and white kept: now γ \(text).", comment: "Tooltip of Develop › Tones › Midtones; %@: the gamma, e.g. 1.00")
    }
    static var toneAuto: String {
        String(localized: "tones.auto", defaultValue: "Auto", comment: "Button in the title row of Develop › Tones")
    }
    static var toneAutoHelp: String {
        String(localized: "tones.auto.help", defaultValue: "Black and white points per channel measured on the analysis area (Settings › Develop); Exposure, Density, Whites and Blacks back to 0.", comment: "Tooltip of the Auto button of Develop › Tones")
    }
    static var toneAutoAction: String {
        String(localized: "tones.auto.action", defaultValue: "Auto Tones", comment: "Edit menu: Undo Auto Tones")
    }
    static var toneReset: String {
        String(localized: "tones.reset", defaultValue: "Reset Tones", comment: "VoiceOver label of the Reset button of Develop › Tones")
    }
    static var toneResetHelp: String {
        String(localized: "tones.reset.help", defaultValue: "Every tone setting back to its default: the conversion as it is.", comment: "Tooltip of the Reset button of Develop › Tones")
    }
    static var toneResetAction: String {
        String(localized: "tones.reset.action", defaultValue: "Reset Tones", comment: "Edit menu: Undo Reset Tones")
    }
    static func toneChangeAction(_ label: String) -> String {
        String(localized: "tones.change.action", defaultValue: "\(label) Change", comment: "Edit menu: Undo <setting> Change; %@: the slider's name")
    }

    static func toneRenderingName(_ rendering: ToneRendering) -> String {
        switch rendering {
        case .linear: toneRenderingLinear
        case .standard: toneRenderingStandard
        case .contrasted: toneRenderingContrasted
        case .soft: toneRenderingSoft
        }
    }
}

extension Strings {
    /// Tones folded: the rendering, then the exposure when it is not 0 ("Standard · +0.30 EV").
    static func toneSummary(_ tones: ToneSettings) -> String {
        var parts = [toneRenderingName(tones.rendering)]
        if tones.exposure != 0 {
            let value = tones.exposure.formatted(.number.precision(.fractionLength(2)).sign(strategy: .always()))
            parts.append("\(value)\u{00A0}\(stopsUnit)")
        }
        return parts.joined(separator: " · ")
    }
}

/// Texts of Settings › Develop (lot 3b).
extension Strings {
    static var settingsDevelopTab: String {
        String(localized: "settings.develop.tab", defaultValue: "Develop", comment: "Settings tab: Auto of Develop › Tones")
    }
    static var settingsAutoSection: String {
        String(localized: "settings.develop.auto", defaultValue: "Auto (advanced)", comment: "Settings › Develop: section title, the percentiles of Auto")
    }
    static var settingsAutoBlack: String {
        String(localized: "settings.develop.auto.black", defaultValue: "Pixels under black", comment: "Settings › Develop: share of the pixels Auto puts under black, per channel")
    }
    static var settingsAutoWhite: String {
        String(localized: "settings.develop.auto.white", defaultValue: "Pixels under white", comment: "Settings › Develop: share of the pixels Auto keeps under white, per channel")
    }
    static var settingsAutoDefaults: String {
        String(localized: "settings.develop.auto.defaults", defaultValue: "Default Values", comment: "Settings › Develop: button putting back 0.1 % and 99.9 %")
    }
    static var settingsAutoNote: String {
        let black = "\((ConversionSettings.defaultBlackPercentile * 100).formatted(.number.grouping(.never)))\u{00A0}%"
        let white = "\((ConversionSettings.defaultWhitePercentile * 100).formatted(.number.grouping(.never)))\u{00A0}%"
        return String(localized: "settings.develop.auto.note", defaultValue: "Auto in Develop › Tones and every first conversion use these shares, measured per channel on the analysis area; \(black) and \(white) by default. A change measures the image shown again at once (Edit › Undo in the main window puts the image back, not this setting); other images keep theirs until Auto.", comment: "Settings › Develop: note under the Auto section")
    }
    static var settingsAutoAction: String {
        String(localized: "settings.develop.auto.action", defaultValue: "Auto Percentiles", comment: "Edit › Undo name: a change of Auto's percentiles in Settings › Develop")
    }
    static func settingsPercentRange(_ low: String, _ high: String) -> String {
        String(localized: "settings.develop.auto.range", defaultValue: "From \(low) to \(high).", comment: "Tooltip of a percentile field in Settings › Develop; the bounds with their unit, e.g. “0 %”")
    }
}

/// The density window of Develop › Tones (lot 3b, step C).
extension Strings {
    static var toneRange: String {
        String(localized: "tones.range", defaultValue: "Range", comment: "Develop › Tones label: the two-handle slider of the density range printed")
    }
    /// The tooltip, with the ends shown when known.
    static func toneRangeHelp(_ ends: (low: String, high: String)?) -> String {
        let base = String(localized: "tones.range.help", defaultValue: "Densities printed from one end to the other, in D above the base (a positive: densities of the film); drag either end, or use ← → on a handle. Density moves both.", comment: "Tooltip of Develop › Tones › Range")
        guard let ends else { return base }
        let now = String(localized: "tones.range.help.now", defaultValue: "Now \(ends.low) to \(ends.high) D.", comment: "End of the tooltip of Develop › Tones › Range: the two ends, e.g. “0.32” and “2.61”")
        return base + " " + now
    }
    static var toneRangeWidth: String {
        String(localized: "tones.range.width", defaultValue: "width", comment: "VoiceOver, after a Range handle's value: “0.32 D, width 2.29 D”")
    }
    static var toneRangeLower: String {
        String(localized: "tones.range.lower", defaultValue: "Lower End", comment: "VoiceOver name of the lower handle of Develop › Tones › Range")
    }
    static var toneRangeUpper: String {
        String(localized: "tones.range.upper", defaultValue: "Upper End", comment: "VoiceOver name of the upper handle of Develop › Tones › Range")
    }
    static var toneRangeReset: String {
        String(localized: "tones.range.reset", defaultValue: "Back to Auto's Range", comment: "VoiceOver action of Develop › Tones › Range")
    }
    static var toneRangeResetHelp: String {
        String(localized: "tones.range.resetHelp", defaultValue: "Double-click to go back to Auto's range", comment: "Tooltip of the Range label of Develop › Tones")
    }
    static var toneClipped: String {
        String(localized: "tones.clipped", defaultValue: "Clipped", comment: "Label of Develop › Tones and of the row under the histogram: shares of pixels the rendering clips")
    }
    static func toneClippedValue(_ shares: (black: Double, white: Double)?) -> String {
        guard let shares else { return "—" }
        let black = clippedPercent(shares.black), white = clippedPercent(shares.white)
        return String(localized: "tones.clipped.value", defaultValue: "black \(black) · white \(white)", comment: "Develop › Tones › Clipped: the shares clipped to black and to white, e.g. “0.3 %”")
    }
    /// A share as a percentage, to the tenth (to the hundredth below 1 %).
    static func clippedPercent(_ fraction: Double) -> String {
        let percent = fraction * 100
        let digits = percent > 0 && percent < 1 ? 2 : 1
        return "\(percent.formatted(.number.precision(.fractionLength(digits)).grouping(.never)))\u{00A0}%"
    }
    static var toneClippedHelp: String {
        String(localized: "tones.clipped.help", defaultValue: "Share of the analysis area's pixels the rendering clips to black and to white (range, soft ends, tones and colour), in the channel most clipped; the histogram shows the same values.", comment: "Tooltip of Develop › Tones › Clipped")
    }
    static var toneSoften: String {
        String(localized: "tones.soften", defaultValue: "Soften", comment: "Develop › Tones label: the soft toe and shoulder checkboxes")
    }
    static var toneSoftenHelp: String {
        String(localized: "tones.soften.help", defaultValue: "Rolls the ends of the range off instead of clipping them.", comment: "Tooltip of Develop › Tones › Soften")
    }
    static var toneSoftShadows: String {
        String(localized: "tones.soften.shadows", defaultValue: "Shadows", comment: "Develop › Tones › Soften checkbox: soft toe")
    }
    static var toneSoftHighlights: String {
        String(localized: "tones.soften.highlights", defaultValue: "Highlights", comment: "Develop › Tones › Soften checkbox: soft shoulder")
    }
    static var toneSoftShadowsName: String {
        String(localized: "tones.soften.shadows.name", defaultValue: "Soften Shadows", comment: "VoiceOver label and Edit › Undo name of the Shadows checkbox of Develop › Tones › Soften")
    }
    static var toneSoftHighlightsName: String {
        String(localized: "tones.soften.highlights.name", defaultValue: "Soften Highlights", comment: "VoiceOver label and Edit › Undo name of the Highlights checkbox of Develop › Tones › Soften")
    }
    static var toneSoftShadowsHelp: String {
        String(localized: "tones.soften.shadows.help", defaultValue: "Soft toe: the shadows just beyond the range roll off into black instead of being clipped.", comment: "Tooltip of the Shadows checkbox of Develop › Tones › Soften")
    }
    static var toneSoftHighlightsHelp: String {
        String(localized: "tones.soften.highlights.help", defaultValue: "Soft shoulder: the highlights just beyond the range roll off into white instead of being clipped.", comment: "Tooltip of the Highlights checkbox of Develop › Tones › Soften")
    }
}

/// What Auto did, in the status bar for a few seconds (user's request of 2026-12-02).
extension Strings {
    /// A fraction as a percentage with up to three decimals, e.g. “0.1 %”.
    static func autoPercent(_ fraction: Double) -> String {
        "\((fraction * 100).formatted(.number.precision(.fractionLength(0...3)).grouping(.never)))\u{00A0}%"
    }
    static func autoReport(_ report: AppModel.AutoReport) -> String {
        let black = autoPercent(report.black), white = autoPercent(1 - report.white)
        switch report.outcome {
        case .applied:
            return String(localized: "status.auto.applied", defaultValue: "Auto: \(black) under black, \(white) above white", comment: "Status bar after Auto of Develop › Tones; the shares of pixels, e.g. “0.1 %”")
        case .alreadyApplied:
            return String(localized: "status.auto.already", defaultValue: "Auto already applied: \(black) · \(white)", comment: "Status bar after Auto when the image already had Auto's points; the shares of pixels")
        case .measuredAgain:
            return String(localized: "status.auto.measuredAgain", defaultValue: "Auto measured again: \(black) · \(white)", comment: "Status bar after a change of Auto's percentiles in Settings › Develop; the shares of pixels")
        }
    }
}

/// The gamma of an opened 3F (lot 3b, step B3), in Information › Scan exposure.
extension Strings {
    static var sourceGammaLabel: String {
        String(localized: "information.sourceGamma", defaultValue: "3F gamma", comment: "Information › Scan exposure label: the gamma a FlexColor 3F declares")
    }
    static func sourceGammaValue(_ gamma: Double?) -> String {
        guard let gamma else {
            return String(localized: "information.sourceGamma.none", defaultValue: "None (linear)", comment: "Information › Scan exposure: the opened 3F declares no gamma")
        }
        let text = gamma.formatted(.number.precision(.fractionLength(2)))
        return String(localized: "information.sourceGamma.value", defaultValue: "\(text), undone", comment: "Information › Scan exposure: the gamma a 3F declares, undone at opening; %@: e.g. 2.00")
    }
    static var sourceGammaHelp: String {
        String(localized: "information.sourceGamma.help", defaultValue: "FlexColor stores a 3F's pixels with this gamma; X1 Scan undoes it when opening the file, so that the conversion works on linear values.", comment: "Tooltip of the 3F gamma row in Information › Scan exposure")
    }
}
