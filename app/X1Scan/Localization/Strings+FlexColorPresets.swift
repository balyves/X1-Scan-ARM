// SPDX-License-Identifier: MIT
import Foundation
import X1ScanCore

/// Texts of lot 4, step C: FlexColor film presets, imported and chosen.
extension Strings {
    // MARK: Develop › Conversion › Preset

    static var flexColorPreset: String {
        String(localized: "flexcolor.preset", defaultValue: "Preset", comment: "Develop › Conversion label: the FlexColor film preset applied")
    }
    static var flexColorPresetHelp: String {
        String(localized: "flexcolor.preset.help", defaultValue: "A FlexColor film preset, by brand: its film type, levels, midtones and saturation replace the current ones. None gives back the settings from before.", comment: "Tooltip of the FlexColor preset menu, Develop › Conversion")
    }
    static var flexColorPresetNone: String {
        String(localized: "flexcolor.preset.none", defaultValue: "None", comment: "FlexColor preset menu, Develop › Conversion: no preset (the settings before it)")
    }
    static var flexColorPresetNoBrand: String {
        String(localized: "flexcolor.preset.noBrand", defaultValue: "Other", comment: "FlexColor preset menu: submenu of the presets imported without a brand folder")
    }
    static func flexColorPresetMissing(_ name: String) -> String {
        String(localized: "flexcolor.preset.missing", defaultValue: "\(name) (not imported)", comment: "FlexColor preset menu title: the recipe's preset, not in this Mac's presets, e.g. “Film 100 (not imported)”")
    }
    static var flexColorPresetImport: String {
        String(localized: "flexcolor.preset.import", defaultValue: "Import FlexColor Presets…", comment: "Menu item (File menu, and the end of the FlexColor preset menu): copy FlexColor .xml presets into X1 Scan")
    }
    static var flexColorPresetAction: String {
        String(localized: "flexcolor.preset.action", defaultValue: "FlexColor Preset", comment: "Edit › Undo name: a FlexColor preset chosen, or None")
    }

    // MARK: Develop › Conversion › Points (a film's grid)

    static var flexColorGrid: String {
        String(localized: "flexcolor.grid", defaultValue: "Points", comment: "Develop › Conversion label: the black and white points of a film's presets, as a grid (two menus, black then white)")
    }
    static var flexColorGridHelp: String {
        String(localized: "flexcolor.grid.help", defaultValue: "The black and white points of this film’s presets (0–255), black then white; only the pairs imported are offered.", comment: "Tooltip of the Points row (black and white) of the FlexColor presets, Develop › Conversion")
    }
    static var flexColorGridBlack: String {
        String(localized: "flexcolor.grid.black", defaultValue: "Black point", comment: "VoiceOver label of the black point menu of a film's presets")
    }
    static var flexColorGridWhite: String {
        String(localized: "flexcolor.grid.white", defaultValue: "White point", comment: "VoiceOver label of the white point menu of a film's presets")
    }
    static var flexColorGridPrevious: String {
        String(localized: "flexcolor.grid.previous", defaultValue: "Previous Preset of the Film", comment: "VoiceOver label of ‹ next to the black and white points")
    }
    static var flexColorGridNext: String {
        String(localized: "flexcolor.grid.next", defaultValue: "Next Preset of the Film", comment: "VoiceOver label of › next to the black and white points")
    }
    static var flexColorGridPreviousHelp: String {
        String(localized: "flexcolor.grid.previous.help", defaultValue: "The film’s previous preset, by black then white point.", comment: "Tooltip of ‹ next to the black and white points of a film's presets")
    }
    static var flexColorGridNextHelp: String {
        String(localized: "flexcolor.grid.next.help", defaultValue: "The film’s next preset, by black then white point.", comment: "Tooltip of › next to the black and white points of a film's presets")
    }

    // MARK: File › Import FlexColor Presets…

    static var flexColorImportMessage: String {
        String(localized: "flexcolor.import.message", defaultValue: "Choose FlexColor presets (.xml) or their folders. The film presets are copied into X1 Scan; the files chosen are not changed.", comment: "Open panel message of File › Import FlexColor Presets…")
    }
    static var flexColorImportTitle: String {
        String(localized: "flexcolor.import.title", defaultValue: "FlexColor Presets", comment: "Alert title after File › Import FlexColor Presets…")
    }
    static func flexColorImportReport(_ report: FlexColorPresetLibrary.ImportReport) -> String {
        var lines: [String] = []
        let copied = report.copied
        lines.append(String(localized: "flexcolor.import.copied", defaultValue: "Copied: \(copied).", comment: "Import report of FlexColor presets: number of presets copied, new or replaced"))
        if !report.unchanged.isEmpty {
            let count = report.unchanged.count
            lines.append(String(localized: "flexcolor.import.unchanged", defaultValue: "Already there: \(count).", comment: "Import report of FlexColor presets: number already imported, identical"))
        }
        if !report.ignored.isEmpty {
            let count = report.ignored.count
            lines.append(String(localized: "flexcolor.import.ignored", defaultValue: "Skipped, not film presets: \(count).", comment: "Import report of FlexColor presets: files that are not film presets (a tool's preset, another file)"))
        }
        if !report.failed.isEmpty {
            let shown = report.failed.prefix(5).joined(separator: ", ")
            let names = report.failed.count > 5 ? shown + ", … (\(report.failed.count))" : shown
            lines.append(String(localized: "flexcolor.import.failed", defaultValue: "Could not be read: \(names).", comment: "Import report of FlexColor presets: files that could not be read or copied (at most five names)"))
        }
        if copied > 0 || !report.unchanged.isEmpty {
            lines.append(String(localized: "flexcolor.import.where", defaultValue: "Choose them in Develop › Conversion › Preset.", comment: "Import report of FlexColor presets: last line"))
        }
        return lines.joined(separator: "\n")
    }
}
