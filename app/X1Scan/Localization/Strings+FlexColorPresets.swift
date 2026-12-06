// SPDX-License-Identifier: MIT
import Foundation
import X1ScanCore

/// Texts of lot 4, step C: FlexColor film presets, imported and chosen.
extension Strings {
    // MARK: Develop › Conversion › Preset

    static var flexColorPreset: String {
        String(localized: "flexcolor.preset", defaultValue: "Preset", comment: "Develop › Conversion label: the FlexColor film preset applied")
    }
    /// The menu's tooltip: the presets of `type` are offered, FlexColor's standard ones first.
    static func flexColorPresetHelp(_ type: FilmType) -> String {
        let name = filmType(type)
        return String(localized: "flexcolor.preset.help", defaultValue: "A FlexColor preset for “\(name)”: your favourites first, then the type’s standard settings, then by brand and film. It replaces the film type, levels, midtones and saturation; None gives back the settings from before.", comment: "Tooltip of the FlexColor preset menu, Develop › Conversion; the film type of the image, e.g. “Colour negative”")
    }
    static var flexColorPresetAllTypesHelp: String {
        String(localized: "flexcolor.preset.allTypes.help", defaultValue: "A FlexColor preset, by film type: your favourites first, then each type’s standard settings, then by brand and film. It replaces the film type, levels, midtones and saturation; None gives back the settings from before.", comment: "Tooltip of the FlexColor preset menu, Develop › Conversion, when Show All Film Types is on")
    }
    static var flexColorPresetAllTypes: String {
        String(localized: "flexcolor.preset.allTypes", defaultValue: "Show All Film Types", comment: "FlexColor preset menu, Develop › Conversion: an option (ticked when on) to offer the presets of every film type, not only the image's")
    }
    static var flexColorPresetOtherType: String {
        String(localized: "flexcolor.preset.otherType", defaultValue: "Other Type", comment: "FlexColor preset menu, with every film type shown: presets whose film type is unknown")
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
        // Copied, by the film type they set (user's request of 2026-12-06).
        let types: [FilmType?] = FilmType.allCases.map { Optional($0) } + [nil]
        for type in types {
            guard let count = report.copiedByType[type], count > 0 else { continue }
            let name = type.map(filmType) ?? flexColorPresetOtherType
            lines.append("• " + String(localized: "flexcolor.import.byType", defaultValue: "\(name): \(count)", comment: "Import report of FlexColor presets: presets copied of one film type, e.g. “Colour negative: 12”"))
        }
        if !report.duplicates.isEmpty {
            let count = report.duplicates.count
            let separator = String(localized: "flexcolor.import.separator", defaultValue: "; ", comment: "Between two examples of the import report of FlexColor presets (French: a space before the semicolon)")
            let examples = report.duplicates.prefix(3).map(\.name).joined(separator: separator)
                + (count > 3 ? separator + "…" : "")
            lines.append(String(localized: "flexcolor.import.duplicates", defaultValue: "Set aside, copies of a preset already there (same name, same content): \(count) (\(examples)).", comment: "Import report of FlexColor presets: presets not copied because one of the same name and content is there; then up to three names"))
        }
        if !report.flexFrame.isEmpty {
            let count = report.flexFrame.count
            lines.append(String(localized: "flexcolor.import.flexFrame", defaultValue: "Set aside, FlexFrame presets (for the FlexFrame camera back, not the X1): \(count).", comment: "Import report of FlexColor presets: presets of a FlexFrame folder, never copied"))
            if !report.removed.isEmpty {
                let removed = report.removed.count
                lines.append(String(localized: "flexcolor.import.removed", defaultValue: "Removed from X1 Scan’s presets, imported before: \(removed).", comment: "Import report of FlexColor presets: FlexFrame presets copied by an earlier import, now removed from X1 Scan's own copies"))
            }
        }
        if !report.cmykVariants.isEmpty {
            let count = report.cmykVariants.count
            lines.append(String(localized: "flexcolor.import.cmyk", defaultValue: "Set aside, CMYK versions of an RGB preset with the same tones: \(count).", comment: "Import report of FlexColor presets: CMYK presets not copied (X1 Scan writes RGB) because an RGB preset has the same tones"))
        }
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
        if !report.clashing.isEmpty {
            let names = report.clashing.prefix(5).joined(separator: ", ") + (report.clashing.count > 5 ? ", …" : "")
            lines.append(String(localized: "flexcolor.import.clashing", defaultValue: "Not copied, same folder and name as another file chosen: \(names).", comment: "Import report of FlexColor presets: files whose folder and file names are those of another file of the same import (at most five, e.g. “Standard/RGB.xml”)"))
        }
        if copied > 0 || !report.unchanged.isEmpty {
            lines.append(String(localized: "flexcolor.import.where", defaultValue: "Choose them in Develop › Conversion › Preset.", comment: "Import report of FlexColor presets: last line"))
        }
        return lines.joined(separator: "\n")
    }
}

/// The assistant's optional step: FlexColor presets.
extension Strings {
    static var assistantPresetsTitle: String {
        String(localized: "assistant.presets.title", defaultValue: "FlexColor Presets (optional)", comment: "Check Installation window: title of the optional step importing FlexColor film presets")
    }
    static var assistantPresetsNone: String {
        String(localized: "assistant.presets.none", defaultValue: "No preset comes with X1 Scan. If you used FlexColor, import its film presets: Develop › Conversion › Preset then offers them by film type.", comment: "Check Installation window: the optional step, no preset imported yet")
    }
    static func assistantPresetsCount(_ count: Int) -> String {
        String(localized: "assistant.presets.count", defaultValue: "FlexColor presets in X1 Scan: \(count). Importing again adds the new ones.", comment: "Check Installation window: the optional step, the number of presets already imported")
    }
    static var assistantPresetsLater: String {
        String(localized: "assistant.presets.later", defaultValue: "Later", comment: "Check Installation window, opened at the first launch for FlexColor presets: close it without importing")
    }
    static var assistantPresetsLaterHelp: String {
        String(localized: "assistant.presets.later.help", defaultValue: "Close this window; presets can be imported later from File › Import FlexColor Presets… or Help › Check Installation…", comment: "Tooltip of Later in the Check Installation window at the first launch")
    }
    static var assistantPresetsFromFlexColor: String {
        String(localized: "assistant.presets.fromFlexColor", defaultValue: "Import from FlexColor", comment: "Check Installation window: button importing the presets of the FlexColor installation found on this Mac")
    }
    static func assistantPresetsFromFlexColorHelp(_ path: String) -> String {
        String(localized: "assistant.presets.fromFlexColor.help", defaultValue: "Import the presets of FlexColor’s folder “\(path)”.", comment: "Tooltip of Import from FlexColor: the settings folder found")
    }
    static var assistantPresetsChoose: String {
        String(localized: "assistant.presets.choose", defaultValue: "Choose Presets…", comment: "Check Installation window: button to choose FlexColor preset files or folders to import")
    }
    static var assistantPresetsChooseHelp: String {
        String(localized: "assistant.presets.choose.help", defaultValue: "Choose FlexColor preset files (.xml) or folders to import, as File › Import FlexColor Presets… does.", comment: "Tooltip of Choose Presets… in the Check Installation window")
    }
}

/// Texts of lot 4, step D: FlexColor 3F files exported in a batch.
extension Strings {
    static var flexColorBatchMenu: String {
        String(localized: "flexcolor.batch.menu", defaultValue: "Export FlexColor Files…", comment: "Menu item (File menu): export 3F files in a batch with their FlexColor settings")
    }
    static var flexColorBatchStop: String {
        String(localized: "flexcolor.batch.stop", defaultValue: "Stop Exporting FlexColor Files", comment: "Menu item (File menu) while a batch of 3F files is exported: stop after the file being written")
    }
    static var flexColorBatchMessage: String {
        String(localized: "flexcolor.batch.message", defaultValue: "Choose 3F files or their folders. Each is exported with its FlexColor settings (or the recipe next to it) as Output says, named after itself; the files chosen are not changed.", comment: "Open panel message of File › Export FlexColor Files…")
    }
    static var flexColorBatchTitle: String {
        String(localized: "flexcolor.batch.title", defaultValue: "FlexColor Files Exported", comment: "Alert title at the end of File › Export FlexColor Files…")
    }
    static var flexColorBatchOK: String {
        String(localized: "flexcolor.batch.ok", defaultValue: "OK", comment: "Button of the alert at the end of a batch export of 3F files")
    }

    /// "old 001.fff: …", with the language's colon.
    static func flexColorBatchItem(_ file: String, _ text: String) -> String {
        String(localized: "flexcolor.batch.item", defaultValue: "\(file): \(text)", comment: "End of a batch export of 3F files: one line, the file's name then what happened to it")
    }
    static func flexColorBatchReason(_ reason: AppModel.FlexColorBatchReport.Failed.Reason) -> String {
        switch reason {
        case .unreadable(let detail):
            String(localized: "flexcolor.batch.unreadable", defaultValue: "not readable as a 3F (\(detail))", comment: "End of a batch export of 3F files: why a file was not exported; the detail in parentheses stays in English")
        case .export(let error): exportError(error)
        }
    }

    static var flexColorBatchNoneTitle: String {
        String(localized: "flexcolor.batch.noneTitle", defaultValue: "No FlexColor File Exported", comment: "Alert title at the end of File › Export FlexColor Files… when no file was written")
    }

    /// The status bar's file during a batch: "old 001.fff · 2 of 12"; the name alone otherwise.
    static func flexColorBatchFile(_ name: String, _ batch: FlexColorBatchProgress?) -> String {
        guard let batch else { return name }
        let index = batch.index + 1, count = batch.count
        return String(localized: "flexcolor.batch.progress", defaultValue: "\(name) · \(index) of \(count)", comment: "Status bar during a batch export of 3F files: the file being written, then its place in the batch, e.g. “old 001.fff · 2 of 12”")
    }

    /// The end of a batch: how many, then each problem by file (at most ten lines each).
    static func flexColorBatchReport(_ report: AppModel.FlexColorBatchReport) -> String {
        switch report.notStarted {
        case .noFiles:
            return String(localized: "flexcolor.batch.noFiles", defaultValue: "There is no 3F file (.fff, .3f) in what was chosen.", comment: "End of File › Export FlexColor Files…: the selection holds no 3F file")
        case .busy:
            return String(localized: "flexcolor.batch.busy", defaultValue: "An export, a preview or a scan is in progress: try again once it ends.", comment: "End of File › Export FlexColor Files…: the batch could not start")
        case nil: break
        }
        var lines: [String] = []
        let count = report.exported.count
        lines.append(String(localized: "flexcolor.batch.exported", defaultValue: "Exported: \(count).", comment: "End of a batch export of 3F files: number of files written"))
        if report.stopped {
            let skipped = report.skipped
            lines.append(String(localized: "flexcolor.batch.stopped", defaultValue: "Stopped: \(skipped) not exported.", comment: "End of a batch export of 3F files stopped by the user: number of files left"))
        }
        if !report.failed.isEmpty {
            lines.append("")
            lines.append(String(localized: "flexcolor.batch.failed", defaultValue: "Not exported:", comment: "End of a batch export of 3F files: heading of the files that failed, one per line below"))
            lines += report.failed.prefix(10).map { "• " + flexColorBatchItem($0.source, flexColorBatchReason($0.reason)) }
            if report.failed.count > 10 { lines.append("…") }
        }
        let notes = report.exported.filter { !$0.notApplied.isEmpty }
        if !notes.isEmpty {
            lines.append("")
            lines.append(String(localized: "flexcolor.batch.notApplied", defaultValue: "Settings not applied:", comment: "End of a batch export of 3F files: heading of the FlexColor settings not reproduced, one file per line below"))
            lines += notes.prefix(10).map { item in
                "• " + flexColorBatchItem(item.source, item.notApplied.map { settingName($0.setting) }.joined(separator: ", "))
            }
            if notes.count > 10 { lines.append("…") }
        }
        let untaken = report.exported.filter { !$0.settingsTaken }.count
        if untaken > 0 {
            lines.append("")
            lines.append(String(localized: "flexcolor.batch.untaken", defaultValue: "Without FlexColor settings taken (a recipe next to the file, or none in it): \(untaken).", comment: "End of a batch export of 3F files: number of files exported without FlexColor settings taken"))
        }
        return lines.joined(separator: "\n")
    }
}
