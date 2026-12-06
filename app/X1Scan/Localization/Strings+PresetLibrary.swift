// SPDX-License-Identifier: MIT
import Foundation
import X1ScanCore

/// Texts of lot 2c, step A: Settings › Presets, the library of FlexColor presets.
extension Strings {
    static var presetsTab: String {
        String(localized: "presets.tab", defaultValue: "Presets", comment: "Settings tab: the library of FlexColor film presets")
    }
    static var presetsTypeLabel: String {
        String(localized: "presets.type", defaultValue: "Film type", comment: "Settings › Presets: VoiceOver label of the film type segments")
    }
    static var presetsTypeHelp: String {
        String(localized: "presets.type.help", defaultValue: "The films of one type: its standard settings first, then by brand.", comment: "Tooltip of the film type segments, Settings › Presets")
    }
    static var presetsSearch: String {
        String(localized: "presets.search", defaultValue: "Search by name", comment: "Settings › Presets: placeholder of the search field")
    }
    static var presetsSearchHelp: String {
        String(localized: "presets.search.help", defaultValue: "Finds a film by its name or brand, in every film type: the film type is set aside while searching.", comment: "Tooltip of the search field, Settings › Presets")
    }
    static var presetsShowHidden: String {
        String(localized: "presets.showHidden", defaultValue: "Show Hidden", comment: "Settings › Presets: checkbox to list the hidden films and brands too")
    }
    static var presetsShowHiddenHelp: String {
        String(localized: "presets.showHidden.help", defaultValue: "Lists the hidden films and brands too, to show them again.", comment: "Tooltip of Show Hidden, Settings › Presets")
    }
    static var presetsStandard: String {
        String(localized: "presets.standard", defaultValue: "Standard", comment: "Settings › Presets: section of FlexColor's standard settings of a film type")
    }
    static func presetsFilmCount(_ count: Int) -> String {
        String(localized: "presets.filmCount", defaultValue: "\(count) films", comment: "Settings › Presets: number of films of a brand, in its section title (plural forms in the catalog)")
    }
    static func presetsVariants(_ count: Int, blacks: Int, whites: Int) -> String {
        String(localized: "presets.variants", defaultValue: "\(count) variants (\(blacks) × \(whites))", comment: "Settings › Presets: a film's presets, then its black points × white points; always 2 or more presets")
    }
    static func presetsVariantsAccessibility(_ count: Int, blacks: Int, whites: Int) -> String {
        String(localized: "presets.variants.accessibility", defaultValue: "\(count) variants, \(blacks) black points by \(whites) white points", comment: "VoiceOver: a film's presets, its black points by its white points; always 2 or more presets")
    }
    static func presetsOrigin(_ folder: String) -> String {
        String(localized: "presets.origin", defaultValue: "Imported from “\(folder)”", comment: "Settings › Presets: tooltip of the folder a film's presets were imported from")
    }
    static func presetsFavorite(_ film: String) -> String {
        String(localized: "presets.favorite", defaultValue: "Favourite: \(film)", comment: "Settings › Presets: VoiceOver label of a film's star (a toggle, on or off), e.g. “Favourite: Portra 400”")
    }
    static var presetsFavoriteHelp: String {
        String(localized: "presets.favorite.help", defaultValue: "Favourite: first in Develop › Conversion › Preset.", comment: "Tooltip of a film's star, Settings › Presets")
    }
    static func presetsHideFilm(_ film: String) -> String {
        String(localized: "presets.hideFilm", defaultValue: "Hide \(film)", comment: "Settings › Presets: VoiceOver label of a film's eye button, film shown, e.g. “Hide Portra 400”")
    }
    static func presetsShowFilm(_ film: String) -> String {
        String(localized: "presets.showFilm", defaultValue: "Show \(film)", comment: "Settings › Presets: VoiceOver label of a film's eye button, film hidden, e.g. “Show Portra 400”")
    }
    static var presetsHideFilmHelp: String {
        String(localized: "presets.hideFilm.help", defaultValue: "Hide the film: it stays here but leaves the Preset menu.", comment: "Tooltip of a film's eye button, Settings › Presets, film shown")
    }
    static var presetsShowFilmHelp: String {
        String(localized: "presets.showFilm.help", defaultValue: "Show the film in the Preset menu again.", comment: "Tooltip of a film's eye button, Settings › Presets, film hidden")
    }
    static func presetsHideBrand(_ brand: String) -> String {
        String(localized: "presets.hideBrand", defaultValue: "Hide \(brand)", comment: "Settings › Presets: VoiceOver label of a brand's eye button, brand shown, e.g. “Hide KODAK”")
    }
    static func presetsShowBrand(_ brand: String) -> String {
        String(localized: "presets.showBrand", defaultValue: "Show \(brand)", comment: "Settings › Presets: VoiceOver label of a brand's eye button, brand hidden, e.g. “Show KODAK”")
    }
    static var presetsHideBrandHelp: String {
        String(localized: "presets.hideBrand.help", defaultValue: "Hide the whole brand: its films stay here but leave the Preset menu; favourites stay in it.", comment: "Tooltip of a brand's eye button, Settings › Presets, brand shown")
    }
    static var presetsShowBrandHelp: String {
        String(localized: "presets.showBrand.help", defaultValue: "Show the brand in the Preset menu again.", comment: "Tooltip of a brand's eye button, Settings › Presets, brand hidden")
    }
    static var presetsHidden: String {
        String(localized: "presets.hidden", defaultValue: "Not in the menu", comment: "Settings › Presets: next to a hidden film or brand, when Show Hidden is on (neutral: said of a film and of a brand)")
    }
    static var presetsImport: String {
        String(localized: "presets.import", defaultValue: "Import…", comment: "Settings › Presets button: the same import as File › Import FlexColor Presets…")
    }
    static var presetsImportHelp: String {
        String(localized: "presets.import.help", defaultValue: "Copies FlexColor presets (.xml files or folders) into X1 Scan, as File › Import FlexColor Presets… does.", comment: "Tooltip of Import…, Settings › Presets")
    }
    static var presetsShowInFinder: String {
        String(localized: "presets.showInFinder", defaultValue: "Show in Finder", comment: "Settings › Presets button")
    }
    static var presetsShowInFinderHelp: String {
        String(localized: "presets.showInFinder.help", defaultValue: "Shows the files of the film selected, or the presets folder.", comment: "Tooltip of Show in Finder, Settings › Presets")
    }
    static var presetsDelete: String {
        String(localized: "presets.delete", defaultValue: "Delete…", comment: "Settings › Presets button: moves the selected film's files to the Trash, after a confirmation")
    }
    static var presetsDeleteHelp: String {
        String(localized: "presets.delete.help", defaultValue: "Moves the files of the film selected to the Trash, after a confirmation.", comment: "Tooltip of Delete…, Settings › Presets")
    }
    static func presetsDeleteTitle(_ film: String) -> String {
        String(localized: "presets.delete.title", defaultValue: "Move “\(film)” to the Trash?", comment: "Confirmation title, Settings › Presets › Delete…")
    }
    static func presetsDeleteMessage(_ count: Int) -> String {
        String(localized: "presets.delete.message", defaultValue: "Its \(count) files go to the Trash, where you can still take them back. The images already developed keep their settings.", comment: "Confirmation message, Settings › Presets › Delete… (plural forms in the catalog)")
    }
    static var presetsDeleteConfirm: String {
        String(localized: "presets.delete.confirm", defaultValue: "Move to Trash", comment: "Confirmation button, Settings › Presets › Delete…")
    }
    static var presetsDeleteFailedTitle: String {
        String(localized: "presets.delete.failed", defaultValue: "Some files could not be moved to the Trash", comment: "Alert title after Settings › Presets › Delete…")
    }
    static var presetsEmpty: String {
        String(localized: "presets.empty", defaultValue: "No preset imported. Import FlexColor’s film presets to choose them in Develop › Conversion › Preset.", comment: "Settings › Presets, no preset imported")
    }
    static func presetsNoMatch(_ text: String) -> String {
        String(localized: "presets.noMatch", defaultValue: "No film matches “\(text)”.", comment: "Settings › Presets: the search found nothing")
    }
    static var presetsNoneOfType: String {
        String(localized: "presets.noneOfType", defaultValue: "No film of this type.", comment: "Settings › Presets: the film type chosen has no film shown")
    }

    // MARK: Develop › Conversion › Preset

    static var flexColorPresetManage: String {
        String(localized: "flexcolor.preset.manage", defaultValue: "Manage Presets…", comment: "End of the FlexColor preset menu, Develop › Conversion: opens Settings › Presets")
    }
}
