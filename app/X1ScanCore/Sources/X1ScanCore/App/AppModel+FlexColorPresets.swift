// SPDX-License-Identifier: MIT
import Foundation

/// Lot 4, step C: FlexColor film presets, imported by copy and chosen in
/// Develop › Conversion › Preset (docs/decisions.md, "Lot 4: FlexColor heritage").
extension AppModel {
    /// The presets of `flexColorPresetsFolder`, read again (at launch, after an import).
    public func reloadFlexColorPresets() {
        flexColorPresets = FlexColorPresetLibrary.load(from: flexColorPresetsFolder)
    }

    /// File › Import FlexColor Presets…: the presets among `urls` copied
    /// into `flexColorPresetsFolder`, then the library read again.
    @discardableResult
    public func importFlexColorPresets(from urls: [URL]) -> FlexColorPresetLibrary.ImportReport {
        let report = FlexColorPresetLibrary.importPresets(from: urls, into: flexColorPresetsFolder)
        reloadFlexColorPresets()
        return report
    }

    /// Settings › Presets › Delete (lot 2c): the film's files moved to the
    /// Trash (`trashFlexColorPresetFile`), never erased, then the library
    /// read again. The names of the files that could not be moved.
    @discardableResult
    public func trashFlexColorFilm(_ film: FlexColorFilm) -> [String] {
        let failed = FlexColorPresetLibrary.trash(film, in: flexColorPresetsFolder, using: trashFlexColorPresetFile)
        reloadFlexColorPresets()
        return failed
    }

    /// The files of `film`, for Show in Finder.
    public func flexColorFilmFiles(_ film: FlexColorFilm) -> [URL] {
        FlexColorPresetLibrary.fileURLs(of: film, in: flexColorPresetsFolder)
    }

    /// Develop › Conversion › Preset with the stars and hidden films of Settings › Presets.
    public func flexColorPresetGroup(_ type: FilmType?) -> FlexColorPresetLibrary.TypeGroup {
        flexColorPresets.group(type, marks: settings.flexColorPresetMarks)
    }

    /// At launch: true the very first time while no preset is imported, so
    /// that the assistant offers the import once (user's decision of
    /// 2026-12-06); asked once, never again, whatever the answer.
    public func offersFlexColorPresetsAtLaunch() -> Bool {
        guard !settings.flexColorPresetsOffered else { return false }
        settings.flexColorPresetsOffered = true
        return flexColorPresets.isEmpty
    }

    /// The brand of the preset's film (lot 2c, the film fields): from its
    /// name, else its folder's brand; nil for a standard preset.
    public var flexColorPresetBrand: String? {
        guard let film = flexColorPresetFilm else { return nil }
        if let known = FilmBrands.brand(of: film.name) { return known }
        return film.isStandard || film.brand.isEmpty ? nil : film.brand
    }

    /// The preset of the image shown; nil: None.
    public var flexColorPresetChoice: FlexColorPresetChoice? { recipe.flexColorPreset }

    /// The film of the preset shown, when the library has it.
    public var flexColorPresetFilm: FlexColorFilm? {
        recipe.flexColorPreset.flatMap { flexColorPresets.film(containing: $0.id) }
    }

    /// A preset can be chosen: an image is shown.
    public var canChooseFlexColorPreset: Bool { currentImage != nil }

    /// Develop › Conversion › Preset: `preset` put into the recipe, or with
    /// nil (None) the values it replaced given back. One Undo step.
    public func chooseFlexColorPreset(_ preset: FlexColorPreset?) {
        guard canChooseFlexColorPreset, preset?.id != recipe.flexColorPreset?.id else { return }
        let updated: Recipe
        if let preset {
            updated = preset.applied(to: recipe)  // its film's name, without a grid point, as the film stock
        } else {
            updated = FlexColorPresetChoice.removed(from: recipe)
        }
        setRecipeUndoably(updated, actionName: flexColorPresetActionName)
        leavePipetteIfUnavailable()
    }

    /// ‹ › next to the grid: the film's previous or next preset, round the film.
    public func stepFlexColorPreset(by delta: Int) {
        guard let choice = recipe.flexColorPreset, let film = flexColorPresetFilm,
              let preset = film.preset(after: choice.id, by: delta) else { return }
        chooseFlexColorPreset(preset)
    }

    /// The grid's black point chosen: the same white point, or the nearest one there.
    public func chooseFlexColorPresetBlack(_ black: Int) {
        guard let film = flexColorPresetFilm, let white = currentGridPoint?.white,
              let preset = film.nearest(black: black, white: white) else { return }
        chooseFlexColorPreset(preset)
    }

    /// The grid's white point chosen, at the current black point.
    public func chooseFlexColorPresetWhite(_ white: Int) {
        guard let film = flexColorPresetFilm, let black = currentGridPoint?.black,
              let preset = film.preset(black: black, white: white) else { return }
        chooseFlexColorPreset(preset)
    }

    /// The grid point of the preset shown.
    public var currentGridPoint: FlexColorPreset.GridPoint? {
        recipe.flexColorPreset.flatMap { flexColorPresets.preset(id: $0.id)?.point }
    }
}
