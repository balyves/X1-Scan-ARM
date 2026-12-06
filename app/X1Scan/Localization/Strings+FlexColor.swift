// SPDX-License-Identifier: MIT
import Foundation
import X1ScanCore

/// Texts of lot 4: an old 3F re-opened with its FlexColor settings.
extension Strings {
    // MARK: Develop › Conversion › FlexColor

    static var flexColorLabel: String {
        String(localized: "flexcolor.label", defaultValue: "FlexColor", comment: "Develop › Conversion label: the FlexColor levels taken from a 3F (a product name, the same in every language)")
    }
    static var flexColorLevels: String {
        String(localized: "flexcolor.levels", defaultValue: "Levels", comment: "Develop › Conversion › FlexColor: the switch of FlexColor's levels")
    }
    static var flexColorLevelsName: String {
        String(localized: "flexcolor.levels.name", defaultValue: "FlexColor Levels", comment: "VoiceOver name of the switch of FlexColor's levels, Develop › Conversion")
    }
    static var flexColorLevelsHelp: String {
        String(localized: "flexcolor.levels.help", defaultValue: "FlexColor’s levels taken from the file: black, white and grey per channel. On, they replace Auto and the density range.", comment: "Tooltip of the FlexColor levels switch, Develop › Conversion")
    }
    static var flexColorReset: String {
        String(localized: "flexcolor.reset", defaultValue: "Reset FlexColor Levels", comment: "VoiceOver label and Edit › Undo name of the reset button of the FlexColor levels")
    }
    static var flexColorResetHelp: String {
        String(localized: "flexcolor.reset.help", defaultValue: "Remove FlexColor’s levels: Auto’s levels again.", comment: "Tooltip of the reset button of the FlexColor levels, Develop › Conversion")
    }
    static var flexColorBlackWhite: String {
        String(localized: "flexcolor.blackWhite", defaultValue: "Black/White", comment: "Develop › Conversion label: FlexColor's black and white points of R, G, B")
    }
    static var flexColorGrey: String {
        String(localized: "flexcolor.grey", defaultValue: "Grey", comment: "Develop › Conversion label: FlexColor's grey (midtone) points of R, G, B")
    }
    static func flexColorPointsHelp(_ origin: String?) -> String {
        let base = String(localized: "flexcolor.points.help", defaultValue: "FlexColor’s points of red, green and blue, as it shows them (0–255).", comment: "Tooltip of the FlexColor Black/White and Grey rows, Develop › Conversion")
        guard let origin, !origin.isEmpty else { return base }
        let from = String(localized: "flexcolor.points.help.origin", defaultValue: "From “\(origin)”.", comment: "End of the tooltip of the FlexColor rows: the version or preset the levels come from, e.g. “Kodak Gold 200”")
        return base + " " + from
    }
    /// "7·68·138 / 238·173·224": the channels' blacks, then whites.
    static func flexColorBlackWhiteValue(_ levels: FlexColorLevels) -> String {
        "\(points(levels.shadow)) / \(points(levels.highlight))"
    }
    static func flexColorGreyValue(_ levels: FlexColorLevels) -> String {
        points(levels.gray.map(Double.init))
    }
    /// R·G·B of a [master, R, G, B] list, whole levels.
    private static func points(_ values: [Double]) -> String {
        values.dropFirst().map { String(Int($0.rounded())) }.joined(separator: "·")
    }

    static func flexColorNotApplied(_ notes: [FlexColorNote]) -> String {
        let names = notes.map { settingName($0.setting) }.joined(separator: ", ")
        return String(localized: "flexcolor.notApplied", defaultValue: "Not applied: \(names).", comment: "Develop › Conversion, under the FlexColor rows: the FlexColor settings X1 Scan does not reproduce, e.g. “contrast, CC correction”")
    }
    static func flexColorNotAppliedHelp(_ notes: [FlexColorNote]) -> String {
        let base = String(localized: "flexcolor.notApplied.help", defaultValue: "Settings of FlexColor without an equivalent here; their values are kept in the recipe:", comment: "Tooltip of the “Not applied” line, Develop › Conversion; followed by the list of settings and values")
        let items: [String] = notes.map { note in
            showsValue(note.setting) ? "\(settingName(note.setting)) \(note.value)" : settingName(note.setting)
        }
        return base + " " + items.joined(separator: "; ") + "."
    }

    /// Settings whose stored value is a short number worth showing (not a
    /// switch, a key name, or the long lists of the CC correction and curves).
    private static func showsValue(_ setting: FlexColorSetting) -> Bool {
        switch setting {
        case .contrast, .brightness, .lightness, .exposureValue, .colorTemperature, .autoLevels, .sharpening,
             .filmCurve, .dust, .colorNoise: true
        default: false
        }
    }

    static var flexColorAutoHelp: String {
        String(localized: "flexcolor.auto.help", defaultValue: "FlexColor’s levels set the black and white; switch them off in Develop › Conversion to use Auto.", comment: "Tooltip of Develop › Tones › Auto, disabled while FlexColor's levels are on")
    }

    static func settingName(_ setting: FlexColorSetting) -> String {
        switch setting {
        case .colorCorrection: String(localized: "flexcolor.setting.cc", defaultValue: "CC correction", comment: "A FlexColor setting not reproduced: the 6 × 6 colour correction")
        case .curves: String(localized: "flexcolor.setting.curves", defaultValue: "curves", comment: "A FlexColor setting not reproduced: the gradation curves")
        case .sharpening: String(localized: "flexcolor.setting.sharpening", defaultValue: "sharpening", comment: "A FlexColor setting not reproduced: unsharp mask")
        case .dust: String(localized: "flexcolor.setting.dust", defaultValue: "FlexTouch", comment: "A FlexColor setting not reproduced: dust removal (a product name)")
        case .colorNoise: String(localized: "flexcolor.setting.colorNoise", defaultValue: "colour noise filter", comment: "A FlexColor setting not reproduced")
        case .enhancedShadow: String(localized: "flexcolor.setting.enhancedShadow", defaultValue: "enhanced shadow detail", comment: "A FlexColor setting not reproduced")
        case .contrast: String(localized: "flexcolor.setting.contrast", defaultValue: "contrast (scale to measure)", comment: "A FlexColor setting not reproduced until its scale is measured")
        case .brightness: String(localized: "flexcolor.setting.brightness", defaultValue: "brightness (scale to measure)", comment: "A FlexColor setting not reproduced until its scale is measured")
        case .lightness: String(localized: "flexcolor.setting.lightness", defaultValue: "lightness (scale to measure)", comment: "A FlexColor setting not reproduced until its scale is measured")
        case .autoLevels: String(localized: "flexcolor.setting.auto", defaultValue: "Auto %", comment: "A FlexColor setting not reproduced: the share clipped by its automatic levels")
        case .neutralize: String(localized: "flexcolor.setting.neutralize", defaultValue: "neutralisation", comment: "A FlexColor setting not reproduced: remove the cast in shadows and highlights")
        case .filmCurve: String(localized: "flexcolor.setting.filmCurve", defaultValue: "film curve", comment: "A FlexColor setting not reproduced")
        case .exposureValue: String(localized: "flexcolor.setting.ev", defaultValue: "EV", comment: "A FlexColor setting not reproduced: exposure value")
        case .colorTemperature: String(localized: "flexcolor.setting.temperature", defaultValue: "temperature and tint", comment: "A FlexColor setting not reproduced")
        case .outputMode: String(localized: "flexcolor.setting.mode", defaultValue: "output mode (grey or CMYK)", comment: "A FlexColor setting not reproduced: X1 Scan writes RGB")
        case .levelsOff: String(localized: "flexcolor.setting.levelsOff", defaultValue: "levels (histogram off)", comment: "A FlexColor setting not reproduced: its histogram tool was off, so its levels are not taken")
        }
    }

    // MARK: Develop › Tones while FlexColor's levels are on

    static var flexColorRangeValue: String {
        String(localized: "flexcolor.range.value", defaultValue: "FlexColor levels", comment: "Develop › Tones › Range, while FlexColor's levels set the black and white")
    }
    static var flexColorRangeHelp: String {
        String(localized: "flexcolor.range.help", defaultValue: "FlexColor’s levels set the black and white; switch them off in Develop › Conversion to use the Range and Density.", comment: "Tooltip of Develop › Tones › Range while FlexColor's levels are on")
    }

    // MARK: Opening a 3F

    static var flexColorAskTitle: String {
        String(localized: "flexcolor.ask.title", defaultValue: "Take FlexColor’s settings?", comment: "Alert title after opening a 3F that holds FlexColor settings")
    }
    static func flexColorAskMessage(file: String, reprise: FlexColorReprise) -> String {
        let taken = reprise.taken.isEmpty ? String(localized: "flexcolor.ask.nothing", defaultValue: "nothing", comment: "Alert after opening a 3F: nothing to take")
            : reprise.taken.map(takenName).joined(separator: ", ")
        var text = String(localized: "flexcolor.ask.message", defaultValue: "“\(file)” holds the settings FlexColor saved with it. Taken: \(taken).", comment: "Alert after opening a 3F: the file's name and what will be taken, e.g. “film type, crop, levels”")
        if !reprise.heritage.notApplied.isEmpty {
            text += "\n" + flexColorNotApplied(reprise.heritage.notApplied)
        }
        text += "\n" + String(localized: "flexcolor.ask.undo", defaultValue: "Everything stays editable; Edit › Undo gives the image without them back.", comment: "Alert after opening a 3F: last line")
        return text
    }
    static var flexColorAskTake: String {
        String(localized: "flexcolor.ask.take", defaultValue: "Take Settings", comment: "Alert button after opening a 3F: take FlexColor's settings")
    }
    static var flexColorAskLeave: String {
        String(localized: "flexcolor.ask.leave", defaultValue: "Don’t Take", comment: "Alert button after opening a 3F: leave FlexColor's settings")
    }
    static var flexColorRepriseAction: String {
        String(localized: "flexcolor.action", defaultValue: "Take FlexColor Settings", comment: "Edit › Undo name: FlexColor's settings taken into the recipe")
    }

    static func takenName(_ taken: FlexColorReprise.Taken) -> String {
        switch taken {
        case .filmType: String(localized: "flexcolor.taken.film", defaultValue: "film type", comment: "A FlexColor setting taken, in a list")
        case .orientation: String(localized: "flexcolor.taken.rotation", defaultValue: "rotation", comment: "A FlexColor setting taken, in a list")
        case .crop: String(localized: "flexcolor.taken.crop", defaultValue: "crop", comment: "A FlexColor setting taken, in a list")
        case .levels: String(localized: "flexcolor.taken.levels", defaultValue: "levels", comment: "A FlexColor setting taken, in a list")
        case .midtones: String(localized: "flexcolor.taken.midtones", defaultValue: "midtones", comment: "A FlexColor setting taken, in a list")
        case .saturation: String(localized: "flexcolor.taken.saturation", defaultValue: "saturation", comment: "A FlexColor setting taken, in a list")
        case .metadata: String(localized: "flexcolor.taken.metadata", defaultValue: "signature, copyright and caption", comment: "FlexColor metadata taken, in a list")
        }
    }

    // MARK: Settings › Develop

    static var settingsFlexColorSection: String {
        String(localized: "settings.flexcolor.section", defaultValue: "FlexColor Files", comment: "Settings › Develop: section title for opening old FlexColor 3F files")
    }
    static var settingsFlexColorReprise: String {
        String(localized: "settings.flexcolor.reprise", defaultValue: "Take FlexColor’s settings", comment: "Settings › Develop: menu label, when a 3F is opened")
    }
    static func settingsFlexColorChoice(_ choice: FlexColorRepriseSetting) -> String {
        switch choice {
        case .always: String(localized: "settings.flexcolor.always", defaultValue: "Always", comment: "Settings › Develop › Take FlexColor's settings: always")
        case .ask: String(localized: "settings.flexcolor.ask", defaultValue: "Ask", comment: "Settings › Develop › Take FlexColor's settings: ask each time")
        case .never: String(localized: "settings.flexcolor.never", defaultValue: "Never", comment: "Settings › Develop › Take FlexColor's settings: never")
        }
    }
    static var settingsFlexColorNote: String {
        String(localized: "settings.flexcolor.note", defaultValue: "When a 3F without a recipe of its own is opened. Settings without an equivalent are listed, not taken.", comment: "Settings › Develop: note under the FlexColor menu")
    }
}
