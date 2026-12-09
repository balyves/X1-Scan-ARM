// SPDX-License-Identifier: MIT
import Foundation

/// Lot 2c, step A (Settings › Presets): the films the user starred or hid.
/// Kept in the app's preferences (`AppSettings.flexColorPresetMarks`), never
/// in the imported files, and by film rather than by file: a film imported
/// again keeps its star (docs/decisions.md, "Lot 2c: preset library").
public struct FlexColorPresetMarks: Sendable, Hashable, Codable {
    /// `key(of:)` of the starred films: first in Develop › Conversion › Preset.
    public private(set) var favorites: Set<String> = []
    /// `key(of:)` of the films hidden one by one.
    public private(set) var hiddenFilms: Set<String> = []
    /// `brandKey(_:)` of the brands hidden whole.
    public private(set) var hiddenBrands: Set<String> = []

    public init() {}

    /// A film's identity across imports: its type, brand and name, case aside.
    public static func key(of film: FlexColorFilm) -> String {
        let type = film.filmType?.rawValue ?? "other"
        return type + "/" + brandKey(film.brand) + "/" + film.name.lowercased()
    }

    public static func brandKey(_ brand: String) -> String { brand.lowercased() }

    public func isFavorite(_ film: FlexColorFilm) -> Bool { favorites.contains(Self.key(of: film)) }

    /// Hidden by itself (not by its brand).
    public func isFilmHidden(_ film: FlexColorFilm) -> Bool { hiddenFilms.contains(Self.key(of: film)) }

    public func isBrandHidden(_ brand: String) -> Bool { hiddenBrands.contains(Self.brandKey(brand)) }

    /// Out of the preset menu: hidden by itself or with its brand (a
    /// standard film only by itself), unless starred.
    public func isHidden(_ film: FlexColorFilm) -> Bool {
        if isFavorite(film) { return false }
        return isFilmHidden(film) || (!film.isStandard && isBrandHidden(film.brand))
    }

    /// A star shows the film again; a film hidden loses its star.
    public mutating func setFavorite(_ film: FlexColorFilm, _ on: Bool) {
        let key = Self.key(of: film)
        if on {
            favorites.insert(key)
            hiddenFilms.remove(key)
        } else {
            favorites.remove(key)
        }
    }

    public mutating func setHidden(_ film: FlexColorFilm, _ on: Bool) {
        let key = Self.key(of: film)
        if on {
            hiddenFilms.insert(key)
            favorites.remove(key)
        } else {
            hiddenFilms.remove(key)
        }
    }

    public mutating func setBrandHidden(_ brand: String, _ on: Bool) {
        if on { hiddenBrands.insert(Self.brandKey(brand)) } else { hiddenBrands.remove(Self.brandKey(brand)) }
    }

    /// Nothing starred or hidden.
    public var isEmpty: Bool { favorites.isEmpty && hiddenFilms.isEmpty && hiddenBrands.isEmpty }
}

extension FlexColorFilm {
    /// The grid's size, black points × white points (a grid may have holes);
    /// nil for a film with one preset.
    public var gridSize: (blacks: Int, whites: Int)? {
        guard isGrid else { return nil }
        return (blacks.count, Set(presets.compactMap { $0.point?.white }).count)
    }

    /// The folders its presets were imported from, in the Finder's order.
    public var folders: [String] {
        Array(Set(presets.map(\.folder))).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    /// Its name or brand contains `text`, case and accents aside; every film for an empty text.
    public func matches(_ text: String) -> Bool {
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return true }
        let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
        return name.range(of: query, options: options) != nil || brand.range(of: query, options: options) != nil
    }
}

extension FlexColorPresetLibrary {
    /// One section of Settings › Presets: the type's standard settings, or a brand.
    public struct ShelfSection: Sendable, Hashable, Identifiable {
        /// The brand ("" without one); FlexColor's standard settings have their own section.
        public var brand: String
        public var isStandard: Bool
        public var films: [FlexColorFilm]
        /// The whole brand is hidden.
        public var isHidden: Bool

        public var id: String { (isStandard ? "standard\u{0}" : "brand\u{0}") + brand }
    }

    /// Settings › Presets: the films of `type` (with a search text, those of
    /// every type that match), standard settings first, then by brand.
    /// Hidden films and brands only with `showHidden`.
    public func shelf(_ type: FilmType?, search: String = "", showHidden: Bool = false,
                      marks: FlexColorPresetMarks) -> [ShelfSection] {
        let searching = !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let candidates = films.filter { (searching || $0.filmType == type) && $0.matches(search) }
        let shown = candidates.filter { (film: FlexColorFilm) -> Bool in showHidden || !marks.isHidden(film) }
        var sections: [ShelfSection] = []
        let standard = shown.filter(\.isStandard)
        if !standard.isEmpty {
            sections.append(ShelfSection(brand: "", isStandard: true, films: standard, isHidden: false))
        }
        let others = shown.filter { !$0.isStandard }
        let names: [String] = Array(Set(others.map(\.brand)))
        let sortedNames: [String] = names.filter { !$0.isEmpty }.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            + (names.contains("") ? [""] : [])
        for name in sortedNames {
            let brandFilms: [FlexColorFilm] = others.filter { $0.brand == name }
            sections.append(ShelfSection(brand: name, isStandard: false, films: brandFilms, isHidden: marks.isBrandHidden(name)))
        }
        return sections
    }

    /// Develop › Conversion › Preset with the user's marks: the starred films
    /// of `type` (`favorites`), then the standard settings and the brands,
    /// without the films hidden nor the brands hidden (a starred film of a
    /// hidden brand is only among the favourites).
    public func group(_ type: FilmType?, marks: FlexColorPresetMarks) -> TypeGroup {
        var out = group(type)
        out.favorites = films.filter { $0.filmType == type && marks.isFavorite($0) }
        out.standard = out.standard.filter { !marks.isFilmHidden($0) }
        out.brands = out.brands.compactMap { (brand: TypeGroup.Brand) -> TypeGroup.Brand? in
            guard !marks.isBrandHidden(brand.name) else { return nil }
            let kept: [FlexColorFilm] = brand.films.filter { !marks.isFilmHidden($0) }
            return kept.isEmpty ? nil : TypeGroup.Brand(name: brand.name, films: kept)
        }
        return out
    }

    /// Every type's group with the marks, those with something to offer.
    public func groups(marks: FlexColorPresetMarks) -> [TypeGroup] {
        let types: [FilmType?] = FilmType.allCases.map { Optional($0) } + [nil]
        return types.map { group($0, marks: marks) }.filter { !$0.isEmpty }
    }

    /// The film types that have films, in the order of Settings › Presets:
    /// colour negative, black and white negative, positive, then an unknown type.
    public var shelfTypes: [FilmType?] {
        let order: [FilmType?] = [.colorNegative, .blackAndWhiteNegative, .positive, nil]
        return order.filter { type in films.contains { $0.filmType == type } }
    }

    /// The files of `film` in `folder`, with the files set aside as its
    /// repeats (the same content) or its presets' CMYK twins: deleted with
    /// it, they would otherwise come back as the film at the next reading.
    public func fileURLs(of film: FlexColorFilm, in folder: URL) -> [URL] {
        let exact: Set<AnyHashable> = Set(film.presets.map(\.exactKey))
        let tones: Set<FlexColorPreset.ToneKey> = Set(film.presets.map { $0.toneKey(ignoringMode: true) })
        let aside: [FlexColorPreset] = setAside.map(\.preset).filter { (preset: FlexColorPreset) -> Bool in
            exact.contains(preset.exactKey) || (preset.isCMYK && tones.contains(preset.toneKey(ignoringMode: true)))
        }
        return (film.presets + aside).map { folder.appending(path: $0.id) }
    }

    /// Settings › Presets › Delete: every file of `film` (`fileURLs`) moved by
    /// `trash` (the Trash, never erased). The names of the files that could not be.
    public func trash(_ film: FlexColorFilm, in folder: URL,
                      using trash: (URL) throws -> Void) -> [String] {
        var failed: [String] = []
        for url in fileURLs(of: film, in: folder) {
            do { try trash(url) } catch { failed.append(url.lastPathComponent) }
        }
        return failed
    }
}
