// SPDX-License-Identifier: MIT
import AppKit
import SwiftUI
import X1ScanCore

/// Develop › Conversion (lot 3a): the film type, the base used, the input
/// profile (neutral until lot 2b) and Undo Conversion. The image shown is
/// converted on the GPU; the master is never changed.
struct ConversionSection: View {
    @Bindable var model: AppModel

    /// The analysis margin, in percent of the frame (lot 3a, step E).
    private static let marginFormat = CompactValueFormat(
        range: ConversionSettings.marginRange.lowerBound * 100...ConversionSettings.marginRange.upperBound * 100,
        defaultValue: ConversionSettings.defaultMargin * 100, step: 0.5, fractionDigits: 1)

    /// The roll button's tooltip: what it does, or why it is disabled.
    private var rollHelp: String {
        if model.currentRoll.isEmpty { return Strings.applyBaseToRollNoRollHelp }
        if model.activeConversion == nil || model.resolvedBase == nil { return Strings.applyBaseToRollNoConversionHelp }
        return Strings.applyBaseToRollHelp(model.currentRoll)
    }

    var body: some View {
        let settings = model.conversionSettings
        let film = String(localized: "conversion.film", defaultValue: "Film", comment: "Develop panel label: film type of the conversion")
        VStack(alignment: .leading, spacing: CompactPanelMetrics.rowSpacing) {
            if model.currentImage == nil {
                CompactDetailRow {
                    Text(Strings.conversionEmpty)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            CompactControlRow(film, help: Strings.conversionFilmHelp) {
                CompactPopUp(film, help: Strings.conversionFilmHelp,
                             selection: Binding { model.filmType } set: { model.setFilmType($0) },
                             items: FilmType.allCases.map { .init(Strings.filmType($0), $0) })
            }
            FlexColorPresetRows(model: model)
            // FlexColor's levels use no base (lot 4): its row and the roll's button hidden then.
            if model.filmType.isNegative && !model.usesFlexColorLevels {
                CompactInfoRow(String(localized: "conversion.base", defaultValue: "Base", comment: "Develop panel label: the clear film base of a negative"),
                               value: Strings.conversionBase(settings.base?.origin, resolved: model.resolvedBase,
                                                             applied: model.activeConversion != nil),
                               help: Strings.conversionBaseHelp)
                CompactDetailRow {
                    Button(Strings.applyBaseToRoll) { model.applyBaseToRoll() }
                        .disabled(!model.canApplyBaseToRoll)
                        .help(rollHelp)  // also on a disabled button: why it is disabled
                }
            }
            FlexColorRows(model: model)
            CompactSliderRow(
                value: Binding { settings.analysisMargin * 100 } set: { model.setAnalysisMargin($0 / 100) },
                format: Self.marginFormat,
                texts: Strings.sliderRow(label: String(localized: "conversion.margin", defaultValue: "Margin",
                                                       comment: "Develop panel label: analysis margin of the automatic measures"),
                                         unit: "%", format: Self.marginFormat, help: Strings.conversionMarginHelp))
            CompactInfoRow(String(localized: "conversion.profile", defaultValue: "Profile", comment: "Develop panel label: input profile of the scanner"),
                           value: Strings.conversionNeutralProfile, help: Strings.conversionProfileHelp)
            CompactDetailRow {
                Button(settings.enabled && model.recipe.conversion != nil ? Strings.undoConversion : Strings.applyConversion) {
                    model.setConversionEnabled(!(settings.enabled && model.recipe.conversion != nil))
                }
                .help(settings.enabled && model.recipe.conversion != nil ? Strings.undoConversionHelp : Strings.applyConversionHelp)
                .disabled(model.currentImage == nil)
            }
        }
    }
}

/// Develop › Conversion › FlexColor (lot 4, step B): the levels taken from a
/// 3F, their switch and Reset, and the settings not reproduced. Shown only
/// when the recipe holds something from FlexColor.
private struct FlexColorRows: View {
    @Bindable var model: AppModel

    var body: some View {
        let heritage = model.flexColorHeritage
        if let levels = model.flexColorLevels {
            CompactControlRow(Strings.flexColorLabel, help: Strings.flexColorLevelsHelp) {
                HStack(spacing: CompactPanelMetrics.columnSpacing) {
                    Toggle(Strings.flexColorLevels, isOn: Binding { levels.enabled } set: { model.setFlexColorLevelsEnabled($0) })
                        .help(Strings.flexColorLevelsHelp)
                        .accessibilityLabel(Strings.flexColorLevelsName)
                    Spacer(minLength: 0)
                    Button { model.resetFlexColorLevels(actionName: Strings.flexColorReset) } label: { Image(AppIcon.reset) }
                        .buttonStyle(.bordered)
                        .help(Strings.flexColorResetHelp)
                        .accessibilityLabel(Strings.flexColorReset)
                }
            }
            let help = Strings.flexColorPointsHelp(heritage?.name)
            CompactInfoRow(Strings.flexColorBlackWhite, value: Strings.flexColorBlackWhiteValue(levels), help: help)
            CompactInfoRow(Strings.flexColorGrey, value: Strings.flexColorGreyValue(levels), help: help)
        }
        if let notes = heritage?.notApplied, !notes.isEmpty {
            CompactDetailRow {
                Text(Strings.flexColorNotApplied(notes))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .help(Strings.flexColorNotAppliedHelp(notes))
            }
        }
    }
}

/// Develop › Conversion › Preset (lot 4, step C): the FlexColor film
/// presets imported, brand › film, and for a film with several presets its
/// black × white points with ‹ ›. Choosing fills the recipe (⌘Z); None
/// gives back the settings from before the first preset.
private struct FlexColorPresetRows: View {
    @Bindable var model: AppModel

    /// The value of None in the menu (a film's id is never empty).
    private static let none = ""

    private var title: String {
        if let film = model.flexColorPresetFilm {
            return film.isGrid ? film.name : model.flexColorPresetChoice?.name ?? film.name
        }
        if let choice = model.flexColorPresetChoice {
            // A repeat set aside since it was chosen: its file is there, its name stays.
            return model.flexColorPresets.isSetAside(choice.id) ? choice.name : Strings.flexColorPresetMissing(choice.name)
        }
        return Strings.flexColorPresetNone
    }

    /// One type's presets: FlexColor's base settings of the type first, then
    /// brand › film, without what Settings › Presets hides (lot 2c).
    private func typeEntries(_ group: FlexColorPresetLibrary.TypeGroup) -> [CompactMenuPopUp<String>.Entry] {
        var list: [CompactMenuPopUp<String>.Entry] = group.standard.map { .item($0.name, $0.id) }
        if !group.standard.isEmpty && !group.brands.isEmpty { list.append(.separator) }
        for brand in group.brands {
            let films: [CompactMenuPopUp<String>.Entry] = brand.films.map { (film: FlexColorFilm) in .item(film.name, film.id) }
            list.append(.submenu(brand.name.isEmpty ? Strings.flexColorPresetNoBrand : brand.name, films))
        }
        return list
    }

    /// None; the favourites (lot 2c, Settings › Presets); the presets of the
    /// image's film type (or every type, by type); the option to show every
    /// type; Import; Manage Presets….
    private var entries: [CompactMenuPopUp<String>.Entry] {
        let library = model.flexColorPresets
        let marks = model.settings.flexColorPresetMarks
        let allTypes = model.settings.flexColorPresetsAllTypes
        var list: [CompactMenuPopUp<String>.Entry] = [.item(Strings.flexColorPresetNone, Self.none)]
        let groups: [FlexColorPresetLibrary.TypeGroup] = allTypes
            ? library.groups(marks: marks) : [library.group(model.filmType, marks: marks)].filter { !$0.isEmpty }
        let favorites: [FlexColorFilm] = groups.flatMap(\.favorites)
        if !favorites.isEmpty {
            list.append(.separator)
            list += favorites.map { (film: FlexColorFilm) -> CompactMenuPopUp<String>.Entry in .item("★ " + film.name, film.id) }
        }
        if allTypes {
            let typed = groups.filter { !$0.standard.isEmpty || !$0.brands.isEmpty }
            if !typed.isEmpty { list.append(.separator) }
            for group in typed {
                let title = group.filmType.map(Strings.filmType) ?? Strings.flexColorPresetOtherType
                list.append(.submenu(title, typeEntries(group)))
            }
        } else if let group = groups.first, !group.standard.isEmpty || !group.brands.isEmpty {
            list.append(.separator)
            list += typeEntries(group)
        }
        list.append(.separator)
        if !library.isEmpty {
            list.append(.toggle(Strings.flexColorPresetAllTypes, allTypes) {
                model.settings.flexColorPresetsAllTypes.toggle()
            })
        }
        list.append(.action(Strings.flexColorPresetImport) {
            NSApp.sendAction(#selector(MainWindowController.importFlexColorPresets(_:)), to: nil, from: nil)
        })
        list.append(.action(Strings.flexColorPresetManage) {
            NSApp.sendAction(#selector(AppDelegate.showPresetSettings(_:)), to: nil, from: nil)
        })
        return list
    }

    var body: some View {
        let label = Strings.flexColorPreset
        let help = model.settings.flexColorPresetsAllTypes ? Strings.flexColorPresetAllTypesHelp : Strings.flexColorPresetHelp(model.filmType)
        CompactControlRow(label, help: help) {
            CompactMenuPopUp(label, help: help, title: title, entries: entries,
                             selection: model.flexColorPresetFilm?.id ?? (model.flexColorPresetChoice == nil ? Self.none : nil)) { value in
                choose(film: value)
            }
        }
        .disabled(!model.canChooseFlexColorPreset)
        if let film = model.flexColorPresetFilm, film.isGrid, let point = model.currentGridPoint {
            GridRow(model: model, film: film, point: point)
        }
    }

    /// A film chosen: its first preset (a film already shown stays as it is).
    private func choose(film id: String) {
        if id == Self.none {
            model.chooseFlexColorPreset(nil)
            return
        }
        guard id != model.flexColorPresetFilm?.id,
              let film = model.flexColorPresets.films.first(where: { $0.id == id }) else { return }
        model.chooseFlexColorPreset(film.presets.first)
    }

    /// Points: two menus of the points that exist, and ‹ › round the film.
    private struct GridRow: View {
        @Bindable var model: AppModel
        let film: FlexColorFilm
        let point: FlexColorPreset.GridPoint

        var body: some View {
            CompactControlRow(Strings.flexColorGrid, help: Strings.flexColorGridHelp) {
                HStack(spacing: CompactPanelMetrics.columnSpacing) {
                    CompactPopUp(Strings.flexColorGridBlack, help: Strings.flexColorGridHelp,
                                 selection: Binding { point.black } set: { model.chooseFlexColorPresetBlack($0) },
                                 items: film.blacks.map { .init(String($0), $0) })
                    CompactPopUp(Strings.flexColorGridWhite, help: Strings.flexColorGridHelp,
                                 selection: Binding { point.white } set: { model.chooseFlexColorPresetWhite($0) },
                                 items: film.whites(black: point.black).map { .init(String($0), $0) })
                    Button { model.stepFlexColorPreset(by: -1) } label: { Image(systemName: "chevron.left") }
                        .buttonStyle(.bordered)
                        .help(Strings.flexColorGridPreviousHelp)
                        .accessibilityLabel(Strings.flexColorGridPrevious)
                    Button { model.stepFlexColorPreset(by: 1) } label: { Image(systemName: "chevron.right") }
                        .buttonStyle(.bordered)
                        .help(Strings.flexColorGridNextHelp)
                        .accessibilityLabel(Strings.flexColorGridNext)
                }
            }
        }
    }
}
