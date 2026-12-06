// SPDX-License-Identifier: MIT
import AppKit
import SwiftUI
import X1ScanCore

/// Settings › Presets (lot 2c, step A): the FlexColor film presets
/// imported, by film type, standard settings first, then by brand. A film
/// can be starred (first in Develop › Conversion › Preset), hidden, or its
/// brand hidden whole; they stay here. Import…, Show in Finder and Delete…
/// (to the Trash, after a confirmation). Same spirit as Settings › Holders.
struct PresetSettings: View {
    @Bindable var model: AppModel
    @State private var type: FilmType? = .colorNegative
    @State private var search = ""
    @State private var showHidden = false
    @State private var selection: String?
    @State private var deleting: FlexColorFilm?
    @State private var failedFiles: [String] = []

    private var library: FlexColorPresetLibrary { model.flexColorPresets }
    private var marks: FlexColorPresetMarks { model.settings.flexColorPresetMarks }
    private var searching: Bool { !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// The three film types, then an unknown type when some films have one.
    private var types: [FilmType?] {
        let three: [FilmType?] = [.colorNegative, .blackAndWhiteNegative, .positive]
        return library.shelfTypes.contains(nil) ? three + [nil] : three
    }

    private var sections: [FlexColorPresetLibrary.ShelfSection] {
        library.shelf(type, search: search, showHidden: showHidden, marks: marks)
    }

    private var selectedFilm: FlexColorFilm? {
        selection.flatMap { id in library.films.first { $0.id == id } }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker(Strings.presetsTypeLabel, selection: $type) {
                ForEach(types, id: \.self) { type in
                    Text(type.map(Strings.filmType) ?? Strings.flexColorPresetOtherType).tag(type)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .disabled(searching)
            .help(Strings.presetsTypeHelp)
            .accessibilityLabel(Strings.presetsTypeLabel)
            HStack(spacing: 8) {
                TextField(Strings.presetsSearch, text: $search, prompt: Text(Strings.presetsSearch))
                    .textFieldStyle(.roundedBorder)
                    .help(Strings.presetsSearchHelp)
                    .accessibilityLabel(Strings.presetsSearch)
                Toggle(Strings.presetsShowHidden, isOn: $showHidden)
                    .toggleStyle(.checkbox)
                    .help(Strings.presetsShowHiddenHelp)
            }
            content
            HStack(spacing: 8) {
                Button(Strings.presetsImport) { importPresets() }
                    .help(Strings.presetsImportHelp)
                Spacer()
                Button(Strings.presetsShowInFinder) { showInFinder() }
                    .help(Strings.presetsShowInFinderHelp)
                Button(Strings.presetsDelete, role: .destructive) { deleting = selectedFilm }
                    .disabled(selectedFilm == nil)
                    .help(Strings.presetsDeleteHelp)
            }
        }
        .padding(16)
        .controlSize(.small)
        .onAppear {
            // The image's film type first, when it has films; otherwise the first type that has some.
            if library.shelfTypes.contains(model.filmType) {
                type = model.filmType
            } else if let first = library.shelfTypes.first {
                type = first
            }
        }
        .onChange(of: types) {
            // Other Type gone (its last film deleted): back to a type that is offered.
            if !types.contains(type) { type = .colorNegative }
        }
        .confirmationDialog(
            deleting.map { Strings.presetsDeleteTitle($0.name) } ?? "",
            isPresented: Binding { deleting != nil } set: { if !$0 { deleting = nil } },
            presenting: deleting
        ) { film in
            Button(Strings.presetsDeleteConfirm, role: .destructive) {
                failedFiles = model.trashFlexColorFilm(film)
                if selection == film.id { selection = nil }
            }
            Button(String(localized: "Cancel", comment: "Button"), role: .cancel) {}
        } message: { film in
            Text(Strings.presetsDeleteMessage(film.presets.count))
        }
        .alert(Strings.presetsDeleteFailedTitle,
               isPresented: Binding { !failedFiles.isEmpty } set: { if !$0 { failedFiles = [] } }) {
            Button(String(localized: "OK", comment: "Button")) { failedFiles = [] }
        } message: {
            Text(verbatim: failedFiles.joined(separator: "\n"))
        }
    }

    @ViewBuilder private var content: some View {
        let sections = sections
        if library.isEmpty {
            note(Strings.presetsEmpty)
        } else if sections.isEmpty {
            note(searching ? Strings.presetsNoMatch(search.trimmingCharacters(in: .whitespacesAndNewlines))
                 : Strings.presetsNoneOfType)
        } else {
            List(selection: $selection) {
                ForEach(sections) { section in
                    Section {
                        ForEach(section.films) { film in row(film).tag(film.id) }
                    } header: {
                        header(section)
                    }
                }
            }
            .listStyle(.inset(alternatesRowBackgrounds: true))
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .multilineTextAlignment(.center)
    }

    private func header(_ section: FlexColorPresetLibrary.ShelfSection) -> some View {
        let name = section.isStandard ? Strings.presetsStandard
            : section.brand.isEmpty ? Strings.flexColorPresetNoBrand : section.brand
        return HStack(spacing: 6) {
            Text(verbatim: name)
            Text(Strings.presetsFilmCount(section.films.count))
                .foregroundStyle(.secondary)
                .monospacedDigit()
            if section.isHidden {
                Text(Strings.presetsHidden).foregroundStyle(.secondary)
            }
            Spacer()
            if !section.isStandard {
                eyeButton(hidden: section.isHidden,
                          label: section.isHidden ? Strings.presetsShowBrand(name) : Strings.presetsHideBrand(name),
                          help: section.isHidden ? Strings.presetsShowBrandHelp : Strings.presetsHideBrandHelp) {
                    model.settings.flexColorPresetMarks.setBrandHidden(section.brand, !section.isHidden)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isHeader)
    }

    private func row(_ film: FlexColorFilm) -> some View {
        let favorite = marks.isFavorite(film)
        let hidden = marks.isFilmHidden(film)
        let folder = film.folders.joined(separator: ", ")
        return HStack(spacing: 8) {
            // A toggle: VoiceOver says on or off.
            Toggle(isOn: Binding { favorite } set: { model.settings.flexColorPresetMarks.setFavorite(film, $0) }) {
                Image(systemName: favorite ? "star.fill" : "star")
                    .foregroundStyle(favorite ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.tertiary))
            }
            .toggleStyle(.button)
            .buttonStyle(.plain)
            .help(Strings.presetsFavoriteHelp)
            .accessibilityLabel(Strings.presetsFavorite(film.name))
            Text(verbatim: film.name)
                .foregroundStyle(hidden ? .secondary : .primary)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(minWidth: 120, alignment: .leading)
                .help(Strings.presetsOrigin(folder))  // the origin of every film, shown or not
            if searching, let filmType = film.filmType {
                Text(Strings.filmType(filmType)).foregroundStyle(.secondary).lineLimit(1)
            }
            if let size = film.gridSize {
                Text(Strings.presetsVariants(film.presets.count, blacks: size.blacks, whites: size.whites))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .accessibilityLabel(Strings.presetsVariantsAccessibility(film.presets.count,
                                                                            blacks: size.blacks, whites: size.whites))
            }
            if hidden {
                Text(Strings.presetsHidden).foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            // The folder it came from, only when it is not its brand's (a collection folder).
            if !film.folders.allSatisfy({ FlexColorPresetMarks.brandKey($0) == FlexColorPresetMarks.brandKey(film.brand) }) {
                Text(verbatim: folder)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: 110, alignment: .trailing)
                    .help(Strings.presetsOrigin(folder))
                    .accessibilityLabel(Strings.presetsOrigin(folder))
            }
            eyeButton(hidden: hidden, label: hidden ? Strings.presetsShowFilm(film.name) : Strings.presetsHideFilm(film.name),
                      help: hidden ? Strings.presetsShowFilmHelp : Strings.presetsHideFilmHelp) {
                model.settings.flexColorPresetMarks.setHidden(film, !hidden)
            }
        }
        .contextMenu {
            Button(Strings.presetsShowInFinder) {
                NSWorkspace.shared.activateFileViewerSelecting(model.flexColorFilmFiles(film))
            }
            Button(Strings.presetsDelete, role: .destructive) { deleting = film }
        }
    }

    private func eyeButton(hidden: Bool, label: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: hidden ? "eye.slash" : "eye")
                .foregroundStyle(hidden ? AnyShapeStyle(.secondary) : AnyShapeStyle(.tertiary))
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(label)
    }

    /// The import of File › Import FlexColor Presets…, in this window.
    private func importPresets() {
        guard let window = NSApp.keyWindow else { return }
        FlexColorPresetImport.choose(for: window, model: model)
    }

    /// The selected film's files, or the presets folder.
    private func showInFinder() {
        if let film = selectedFilm {
            NSWorkspace.shared.activateFileViewerSelecting(model.flexColorFilmFiles(film))
        } else {
            try? FileManager.default.createDirectory(at: model.flexColorPresetsFolder, withIntermediateDirectories: true)
            NSWorkspace.shared.activateFileViewerSelecting([model.flexColorPresetsFolder])
        }
    }
}
