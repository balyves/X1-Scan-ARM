// SPDX-License-Identifier: MIT
import Foundation

/// A FlexColor preset (.xml) imported by the user (lot 4, step C;
/// docs/decisions.md, "Lot 4: FlexColor heritage"): one `ImageSetting`, of
/// which only the colour and tone part is used (geometry ignored). The
/// file itself stays in the user's Application Support folder, never in the
/// repository (CLAUDE.md, rule 1).
public struct FlexColorPreset: Sendable, Hashable, Identifiable {
    /// The file's path relative to the presets folder ("BRAND/Film 200.xml").
    public var id: String
    /// The brand: from the film's name when `FilmBrands` knows it (user's
    /// decision of 2026-12-06), otherwise the folder; a standard preset keeps
    /// its folder.
    public var brand: String
    /// The folder it was imported from (FlexColor sorts its film presets by
    /// brand); empty for a file at the top of the presets folder.
    public var folder: String
    /// The file's name without its extension.
    public var name: String
    /// The film: the name without its grid point ("Film 06-231" → "Film").
    public var film: String
    /// The black and white points a name ending in "<black>-<white>" gives
    /// (FlexColor's levels / 64, whole 8-bit levels); nil otherwise.
    public var point: GridPoint?
    public var settings: FlexColorSettings
    /// The whole `ImageSetting` but its name and dates, in a canonical text:
    /// two presets with the same content are exact repeats (user's request of
    /// 2026-12-06); nil when not read from a file.
    public var content: String?

    /// The film type the preset sets (its `FilmType`); nil for an unknown value.
    public var filmType: FilmType? { settings.film }

    /// One of FlexColor's base settings of a film type, not a film's: a
    /// preset from a folder whose name begins with "Standard" ("Standard",
    /// "Standard Negative" in FlexColor's own layout).
    public var isStandard: Bool { folder.lowercased().hasPrefix("standard") }

    /// What a preset does to the image, its name, geometry and profiles
    /// aside: two presets with the same key give the same result here.
    /// `ignoringMode`: also the output mode aside (a CMYK twin of an RGB preset).
    func toneKey(ignoringMode: Bool) -> ToneKey {
        let s = settings
        return ToneKey(filmType: s.filmType, mode: ignoringMode ? nil : s.mode, gamma: s.gamma, shadow: s.shadow,
                       highlight: s.highlight, gray: s.gray, contrast: s.contrast, brightness: s.brightness,
                       lightness: s.lightness, saturation: s.saturation, enhancedShadow: s.enhancedShadow,
                       autoShadow: s.autoShadow, autoHighlight: s.autoHighlight, removeCastShadow: s.removeCastShadow,
                       removeCastHighlight: s.removeCastHighlight, colorCorrection: s.colorCorrection, curves: s.curves,
                       applyCurves: s.applyCurves, applyHistogram: s.applyHistogram, applyColorCorrection: s.applyColorCorrection,
                       filmCurve: s.filmCurve, exposureValue: s.exposureValue, colorTemperature: s.colorTemperature, tint: s.tint)
    }

    struct ToneKey: Hashable {
        var filmType: Int?, mode: Int?, gamma: Double?
        var shadow: [Int]?, highlight: [Int]?, gray: [Int]?
        var contrast: Int?, brightness: Int?, lightness: Int?, saturation: Int?, enhancedShadow: Bool?
        var autoShadow: Int?, autoHighlight: Int?, removeCastShadow: Bool?, removeCastHighlight: Bool?
        var colorCorrection: [Int]?, curves: [[FlexColorSettings.CurvePoint]]?
        var applyCurves: Bool?, applyHistogram: Bool?, applyColorCorrection: Bool?
        var filmCurve: Int?, exposureValue: Double?, colorTemperature: Double?, tint: Double?
    }

    /// CMYK output (`Mode` 4).
    var isCMYK: Bool { settings.mode == 4 }

    /// A point of a film's grid: black × white, in 8-bit levels.
    public struct GridPoint: Sendable, Hashable, Comparable {
        public var black: Int
        public var white: Int

        public init(black: Int, white: Int) {
            self.black = black
            self.white = white
        }

        public static func < (a: GridPoint, b: GridPoint) -> Bool {
            (a.black, a.white) < (b.black, b.white)
        }
    }

    /// `brand`: the folder the file comes from (`folder`); `brand` is resolved from the name.
    public init(id: String, brand folder: String, name: String, settings: FlexColorSettings, content: String? = nil) {
        self.id = id
        self.folder = folder
        self.brand = folder.lowercased().hasPrefix("standard") ? folder
            : (FilmBrands.brand(of: name) ?? FilmBrands.canonical(folder: folder))
        self.name = name
        self.settings = settings
        self.content = content
        if let parsed = Self.gridName(name) {
            film = parsed.film
            point = parsed.point
        } else {
            film = name
            point = nil
        }
    }

    /// "Film 06-231" → ("Film", 6 × 231): a film's name, a space, then the
    /// black and white points (1 to 3 digits each, the white above the black).
    public static func gridName(_ name: String) -> (film: String, point: GridPoint)? {
        let parts = name.split(separator: " ")
        guard parts.count >= 2, let last = parts.last else { return nil }
        let numbers = last.split(separator: "-", omittingEmptySubsequences: false)
        guard numbers.count == 2, numbers.allSatisfy({ (1...3).contains($0.count) && $0.allSatisfy(\.isASCII) }),
              let black = Int(numbers[0]), let white = Int(numbers[1]), white > black, white <= 255 else { return nil }
        let film = parts.dropLast().joined(separator: " ")
        return (film, GridPoint(black: black, white: white))
    }

    /// `content` of the preset in `data`: its `ImageSetting` without `Name`,
    /// `Info`, `Created` and `Modified`, keys sorted.
    public static func content(in data: Data) -> String? {
        guard data.count <= FlexColorPresetLibrary.largestFile,
              let root = (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any],
              var one = root["ImageSetting"] as? [String: Any] else { return nil }
        for key in ["Name", "Info", "Created", "Modified"] { one[key] = nil }
        return canonical(one)
    }

    /// A property list value as text, dictionaries' keys sorted, booleans told from numbers.
    static func canonical(_ value: Any) -> String {
        switch value {
        case let dictionary as [String: Any]:
            let keys = dictionary.keys.sorted()
            return "{" + keys.map { (key: String) -> String in key + "=" + canonical(dictionary[key] as Any) }.joined(separator: ",") + "}"
        case let array as [Any]:
            return "[" + array.map { (item: Any) -> String in canonical(item) }.joined(separator: ",") + "]"
        case let number as NSNumber:
            return PlistValues.isBoolean(number) ? (number.boolValue ? "true" : "false") : number.stringValue
        case let text as String:
            return "\"" + text + "\""
        case let data as Data:
            return "<" + data.base64EncodedString() + ">"
        case let date as Date:
            return "@" + String(date.timeIntervalSinceReferenceDate)
        default:
            return "?"
        }
    }

    /// The key of exact repeats: the content when read, the tones otherwise (tests).
    /// Exact repeats have the same name too (user's decision of 2026-12-06:
    /// a film under its own name is never set aside).
    var exactKey: AnyHashable {
        let body: AnyHashable = content.map(AnyHashable.init) ?? AnyHashable(toneKey(ignoringMode: false))
        return AnyHashable([AnyHashable(name.lowercased()), body])
    }

    /// The preset in `data`, a property list with one `ImageSetting` that has
    /// black and white points; nil for anything else (a tool's fragment, a
    /// 3F's settings, another file).
    public static func settings(in data: Data) -> FlexColorSettings? {
        guard data.count <= FlexColorPresetLibrary.largestFile,
              let root = (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any],
              let one = root["ImageSetting"] as? [String: Any] else { return nil }
        let settings = FlexColorSettings(one)
        guard settings.shadow != nil, settings.highlight != nil else { return nil }
        return settings
    }

    /// `recipe` with this preset (Develop › Conversion › Preset): film type,
    /// FlexColor levels, Midtones and Saturation, as a 3F's settings are
    /// taken, geometry left. The recipe before the first preset is kept, so
    /// that None gives it back; the creator, copyright, caption and approval
    /// taken from a 3F stay. `film`: the film stock written at export;
    /// by default the preset's name without its grid point.
    public func applied(to recipe: Recipe, film: String? = nil) -> Recipe {
        let stock = film ?? self.film
        let baseline = recipe.flexColorPreset?.baseline ?? FlexColorPresetChoice.Baseline(recipe)
        let reprise = FlexColorReprise(settings, origin: .preset, name: name, width: 1, height: 1)
        var out = reprise.applied(to: recipe)
        var heritage = reprise.heritage
        if let kept = baseline.flexColor {
            heritage.creator = kept.creator
            heritage.copyright = kept.copyright
            heritage.caption = kept.caption
            heritage.approval = kept.approval
        }
        heritage.filmStock = stock
        out.flexColor = heritage
        out.flexColorPreset = FlexColorPresetChoice(id: id, name: name, film: stock, baseline: baseline)
        return out
    }
}

/// The preset a recipe uses (lot 4, step C), and what the recipe was before
/// the first one, for Develop › Conversion › Preset › None.
public struct FlexColorPresetChoice: Sendable, Hashable, Codable {
    /// `FlexColorPreset.id`; another Mac may not have it (the name still shows).
    public var id: String
    public var name: String
    public var film: String
    public var baseline: Baseline

    /// The values a preset changes, as they were before the first one.
    public struct Baseline: Sendable, Hashable, Codable {
        public var conversion: ConversionSettings?
        public var midtones: Double
        public var saturation: Double
        public var flexColor: FlexColorHeritage?

        public init(_ recipe: Recipe) {
            conversion = recipe.conversion
            midtones = recipe.appliedTones.midtones
            saturation = recipe.appliedColor.saturation
            flexColor = recipe.flexColor
        }
    }

    public init(id: String, name: String, film: String, baseline: Baseline) {
        self.id = id
        self.name = name
        self.film = film
        self.baseline = baseline
    }

    /// `recipe` without its preset: the values a preset changes as they were
    /// before it (film type, FlexColor levels, Midtones, Saturation, the
    /// FlexColor record); every other value as it is now.
    public static func removed(from recipe: Recipe) -> Recipe {
        guard let baseline = recipe.flexColorPreset?.baseline else { return recipe }
        var out = recipe
        if let before = baseline.conversion {
            var conversion = out.conversion ?? before
            conversion.filmType = before.filmType
            conversion.enabled = before.enabled
            conversion.flexColorLevels = before.flexColorLevels
            out.conversion = conversion
        } else {
            out.conversion = nil
        }
        var tones = out.appliedTones
        tones.midtones = baseline.midtones
        out.tones = tones.isNeutral ? nil : tones
        var color = out.appliedColor
        color.saturation = baseline.saturation
        out.color = color.isNeutral ? nil : color
        out.flexColor = baseline.flexColor
        out.flexColorPreset = nil
        return out
    }
}

/// The presets of one film: one, or a grid of black × white points (a
/// collection where only the levels change from file to file).
public struct FlexColorFilm: Sendable, Hashable, Identifiable {
    public var brand: String
    public var name: String
    /// In the order of their points (black, then white), or by name.
    public var presets: [FlexColorPreset]

    public var id: String { presets.first?.id ?? brand + "/" + name }
    /// The film type its presets set (the first one's).
    public var filmType: FilmType? { presets.first?.filmType }
    /// FlexColor's base settings of a type (`FlexColorPreset.isStandard`).
    public var isStandard: Bool { presets.first?.isStandard ?? false }
    /// Several presets with a point each: Develop › Conversion shows the grid.
    public var isGrid: Bool { presets.count > 1 && presets.allSatisfy { $0.point != nil } }
    /// The grid's black points, in order.
    public var blacks: [Int] { Array(Set(presets.compactMap { $0.point?.black })).sorted() }
    /// The white points that exist with `black` (a grid may have holes).
    public func whites(black: Int) -> [Int] { presets.compactMap { $0.point?.black == black ? $0.point?.white : nil }.sorted() }
    public func preset(black: Int, white: Int) -> FlexColorPreset? {
        presets.first { $0.point == FlexColorPreset.GridPoint(black: black, white: white) }
    }

    /// The preset at `black`, with `white` or the nearest white point that
    /// exists there.
    public func nearest(black: Int, white: Int) -> FlexColorPreset? {
        let whites = whites(black: black)
        guard let best = whites.min(by: { abs($0 - white) < abs($1 - white) }) else { return nil }
        return preset(black: black, white: best)
    }

    /// The preset `delta` places after `id` (‹ ›), round the film.
    public func preset(after id: String, by delta: Int) -> FlexColorPreset? {
        guard let index = presets.firstIndex(where: { $0.id == id }), !presets.isEmpty else { return nil }
        let count = presets.count
        return presets[((index + delta) % count + count) % count]
    }
}

/// The presets imported into the user's Application Support folder (lot 4,
/// step C; docs/decisions.md: copied there, never read in place).
public struct FlexColorPresetLibrary: Sendable, Hashable {
    /// The presets offered: the files read, without those set aside.
    public var presets: [FlexColorPreset] = []
    public var films: [FlexColorFilm] = []
    /// Presets not offered (user's request of 2026-12-06): the same settings
    /// as another, or the CMYK version of an RGB one. Their files stay.
    public var setAside: [SetAside] = []

    /// A preset left out, and the one it repeats.
    public struct SetAside: Sendable, Hashable {
        public enum Reason: Sendable, Hashable {
            /// The same settings as `of` (its name aside).
            case duplicate
            /// The same tones as the RGB preset `of`, for CMYK output.
            case cmykVariant
        }
        public var preset: FlexColorPreset
        public var reason: Reason
        /// The name of the preset kept.
        public var of: String
        /// The id of the preset kept (lot 2c: deleted with its film).
        public var ofID: String = ""
    }

    /// The largest preset file read (FlexColor's: a few kB).
    static let largestFile = 1_000_000

    /// `presets` sorted, the repeated ones set aside, grouped in films.
    public init(presets: [FlexColorPreset] = []) {
        let (kept, aside) = Self.curated(presets)
        self.presets = kept
        setAside = aside
        films = Self.films(of: kept)
    }

    /// The presets kept and those set aside, in the Finder's order:
    /// the first of identical presets is kept; a CMYK preset whose tones are
    /// an RGB preset's is set aside, whatever the order.
    static func curated(_ presets: [FlexColorPreset]) -> (kept: [FlexColorPreset], setAside: [SetAside]) {
        // The Finder's order of folder then name: "Film 100" before "Film 100 bis".
        let sorted = presets.sorted { (a: FlexColorPreset, b: FlexColorPreset) -> Bool in
            if a.brand != b.brand { return a.brand.localizedStandardCompare(b.brand) == .orderedAscending }
            return a.name.localizedStandardCompare(b.name) == .orderedAscending
        }
        var kept: [FlexColorPreset] = []
        var aside: [SetAside] = []
        var exact: [AnyHashable: (name: String, id: String)] = [:]
        var tones: [FlexColorPreset.ToneKey: (name: String, id: String)] = [:]  // RGB presets, their mode aside
        for preset in sorted where !preset.isCMYK {
            let key = preset.exactKey
            if let first = exact[key] {
                aside.append(SetAside(preset: preset, reason: .duplicate, of: first.name, ofID: first.id))
                continue
            }
            exact[key] = (preset.name, preset.id)
            if tones[preset.toneKey(ignoringMode: true)] == nil { tones[preset.toneKey(ignoringMode: true)] = (preset.name, preset.id) }
            kept.append(preset)
        }
        for preset in sorted where preset.isCMYK {
            if let rgb = tones[preset.toneKey(ignoringMode: true)] {
                aside.append(SetAside(preset: preset, reason: .cmykVariant, of: rgb.name, ofID: rgb.id))
                continue
            }
            let key = preset.exactKey
            if let first = exact[key] {
                aside.append(SetAside(preset: preset, reason: .duplicate, of: first.name, ofID: first.id))
                continue
            }
            exact[key] = (preset.name, preset.id)
            kept.append(preset)
        }
        return (kept.sorted { $0.id < $1.id }, aside)
    }

    /// The presets of one film type for Develop › Conversion › Preset:
    /// FlexColor's base settings of the type first, then brand › film.
    public struct TypeGroup: Sendable, Hashable {
        public var filmType: FilmType?
        /// The films the user starred (lot 2c), first in the menu; empty without marks.
        public var favorites: [FlexColorFilm] = []
        public var standard: [FlexColorFilm]
        public var brands: [Brand]

        public struct Brand: Sendable, Hashable {
            public var name: String
            public var films: [FlexColorFilm]
        }

        public var isEmpty: Bool { favorites.isEmpty && standard.isEmpty && brands.isEmpty }
    }

    /// The group of `type`; with `type` nil, the presets of an unknown type.
    public func group(_ type: FilmType?) -> TypeGroup {
        let ofType = films.filter { $0.filmType == type }
        let standard = ofType.filter(\.isStandard)
        let others = ofType.filter { !$0.isStandard }
        let names: [String] = Array(Set(others.map(\.brand)))
        let sortedNames: [String] = names.filter { !$0.isEmpty }.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            + (names.contains("") ? [""] : [])
        let brands: [TypeGroup.Brand] = sortedNames.map { (name: String) -> TypeGroup.Brand in
            TypeGroup.Brand(name: name, films: others.filter { $0.brand == name })
        }
        return TypeGroup(filmType: type, standard: standard, brands: brands)
    }

    /// Every type's group that has presets: positive, colour negative, B&W
    /// negative, then an unknown type.
    public var groups: [TypeGroup] {
        let types: [FilmType?] = FilmType.allCases.map { Optional($0) } + [nil]
        return types.map { group($0) }.filter { !$0.isEmpty }
    }

    /// ~/Library/Application Support/X1 Scan/Presets/.
    public static var defaultFolder: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appending(path: "Library/Application Support")
        return support.appending(path: "X1 Scan/Presets", directoryHint: .isDirectory)
    }

    public var isEmpty: Bool { presets.isEmpty }

    /// The brands, in the Finder's order; "" (no brand) last.
    public var brands: [String] {
        let all = Set(films.map(\.brand))
        return all.filter { !$0.isEmpty }.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            + (all.contains("") ? [""] : [])
    }

    public func films(brand: String) -> [FlexColorFilm] { films.filter { $0.brand == brand } }

    public func preset(id: String) -> FlexColorPreset? { presets.first { $0.id == id } }

    /// A preset no longer offered (a repeat, a CMYK version), still on disk.
    public func isSetAside(_ id: String) -> Bool { setAside.contains { $0.preset.id == id } }

    /// The film a preset belongs to.
    public func film(containing id: String) -> FlexColorFilm? {
        films.first { film in film.presets.contains { $0.id == id } }
    }

    /// Presets grouped by brand and film: those with a grid point by their
    /// film's name, the others one by one; films by name in the Finder's order.
    static func films(of presets: [FlexColorPreset]) -> [FlexColorFilm] {
        var groups: [String: FlexColorFilm] = [:]
        for preset in presets {
            let key = preset.point == nil ? "file\u{0}" + preset.id : "grid\u{0}" + preset.brand + "\u{0}" + preset.film
            groups[key, default: FlexColorFilm(brand: preset.brand, name: preset.film, presets: [])].presets.append(preset)
        }
        let films: [FlexColorFilm] = groups.values.map { (group: FlexColorFilm) -> FlexColorFilm in
            var film = group
            film.presets.sort { (a: FlexColorPreset, b: FlexColorPreset) -> Bool in
                if let p = a.point, let q = b.point { return p < q }
                return a.name.localizedStandardCompare(b.name) == .orderedAscending
            }
            if !film.isGrid, let only = film.presets.first, film.presets.count == 1 { film.name = only.name }
            return film
        }
        return films.sorted { (a: FlexColorFilm, b: FlexColorFilm) -> Bool in
            if a.brand != b.brand { return a.brand.localizedStandardCompare(b.brand) == .orderedAscending }
            return a.name.localizedStandardCompare(b.name) == .orderedAscending
        }
    }

    /// The presets in `folder` and its subfolders; files that are not film
    /// presets are left out.
    public static func load(from folder: URL, fileManager: FileManager = .default) -> FlexColorPresetLibrary {
        var presets: [FlexColorPreset] = []
        let root = folder.standardizedFileURL.resolvingSymlinksInPath().path(percentEncoded: false)
        let prefix = root.hasSuffix("/") ? root : root + "/"
        for url in xmlFiles(in: folder, fileManager: fileManager) {
            guard let data = try? Data(contentsOf: url), let settings = FlexColorPreset.settings(in: data) else { continue }
            let path = url.standardizedFileURL.resolvingSymlinksInPath().path(percentEncoded: false)
            guard path.hasPrefix(prefix) else { continue }
            let id = String(path.dropFirst(prefix.count))
            let components = id.split(separator: "/")
            let brand = components.count > 1 ? String(components[0]) : ""
            presets.append(FlexColorPreset(id: id, brand: brand, name: url.deletingPathExtension().lastPathComponent,
                                           settings: settings, content: FlexColorPreset.content(in: data)))
        }
        return FlexColorPresetLibrary(presets: presets)
    }

    /// The .xml files in `folder`, recursively, hidden files and packages left out.
    static func xmlFiles(in folder: URL, fileManager: FileManager) -> [URL] {
        guard let enumerator = fileManager.enumerator(at: folder, includingPropertiesForKeys: [.isRegularFileKey],
                                                      options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { return [] }
        var files: [URL] = []
        for case let url as URL in enumerator where url.pathExtension.lowercased() == "xml" {
            if (try? url.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true { files.append(url) }
        }
        return files.sorted { $0.path < $1.path }
    }

    /// Where FlexColor's own presets may be on this Mac: folders named
    /// "Settings" holding a "Flextight" folder (FlexColor's layout, as the
    /// user's copy shows), inside a folder whose name begins with FlexColor,
    /// Hasselblad or Imacon at the top of the usual places, at most three
    /// levels down [hypothesis: FlexColor's installation folder not observed
    /// on a Mac]. Only those folders are listed: no other folder is entered
    /// (x1-ui, 2026-12-06: Application Support holds protected folders).
    public static func flexColorInstallations(roots: [URL]? = nil, fileManager: FileManager = .default) -> [URL] {
        let home = fileManager.homeDirectoryForCurrentUser
        let places = roots ?? [URL(filePath: "/Applications"), URL(filePath: "/Library/Application Support"),
                               home.appending(path: "Library/Application Support"), home.appending(path: "Library/Preferences")]
        let prefixes = ["flexcolor", "hasselblad", "imacon"]
        var found: [URL] = []
        func subfolders(_ folder: URL) -> [URL] {
            let children = (try? fileManager.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey, .isPackageKey],
                                                                 options: [.skipsHiddenFiles])) ?? []
            return children.filter { (child: URL) -> Bool in
                let values = try? child.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
                return values?.isDirectory == true && values?.isPackage != true
            }
        }
        func visit(_ folder: URL, depth: Int) {
            guard depth <= 3 else { return }
            for child in subfolders(folder) {
                if child.lastPathComponent == "Settings",
                   fileManager.fileExists(atPath: child.appending(path: "Flextight").path(percentEncoded: false)) {
                    found.append(child)
                } else {
                    visit(child, depth: depth + 1)
                }
            }
        }
        for place in places {
            for top in subfolders(place) where prefixes.contains(where: { top.lastPathComponent.lowercased().hasPrefix($0) }) {
                visit(top, depth: 1)
            }
        }
        return found.sorted { $0.path < $1.path }
    }

    /// A FlexFrame preset: FlexColor keeps them under a "FlexFrame" folder.
    static func isFlexFrame(_ file: URL) -> Bool {
        file.pathComponents.contains { $0.lowercased() == "flexframe" }
    }

    /// What File › Import FlexColor Presets… did, file names only.
    public struct ImportReport: Sendable, Hashable {
        /// Copied, new.
        public var added: [String] = []
        /// Copied over a different file of the same brand and name.
        public var replaced: [String] = []
        /// Already there, the same bytes.
        public var unchanged: [String] = []
        /// Not a film preset (a tool's fragment, another file): not copied.
        public var ignored: [String] = []
        /// Could not be read or copied.
        public var failed: [String] = []
        /// Same folder name and file name as another file of this import, with
        /// other content: not copied, the first one kept (x1-reviewer, 2026-12-06).
        public var clashing: [String] = []
        /// Not copied: the same content, its name aside, as a preset already
        /// there or copied before it (name: the preset's, of: the one kept).
        public var duplicates: [Repeat] = []
        /// Not copied: the CMYK version of an RGB preset with the same tones.
        public var cmykVariants: [Repeat] = []
        /// FlexFrame presets (a path with a "FlexFrame" folder): not copied.
        public var flexFrame: [String] = []
        /// Of those, copies imported before and removed from the library.
        public var removed: [String] = []
        /// The presets copied (new or replaced), by the film type they set;
        /// nil: an unknown type.
        public var copiedByType: [FilmType?: Int] = [:]

        public struct Repeat: Sendable, Hashable {
            public var name: String
            public var of: String
        }

        public init() {}

        public var copied: Int { added.count + replaced.count }
    }

    /// Copies the presets among `urls` (files, or folders searched
    /// recursively) into `folder`, each in a subfolder named after the
    /// folder it comes from (its brand, in FlexColor's own layout). The
    /// files are copied as they are; only their colour and tone part is used.
    public static func importPresets(from urls: [URL], into folder: URL,
                                     fileManager: FileManager = .default) -> ImportReport {
        var report = ImportReport()
        var files: [URL] = []
        for url in urls {
            var isFolder: ObjCBool = false
            guard fileManager.fileExists(atPath: url.path(percentEncoded: false), isDirectory: &isFolder) else {
                report.failed.append(url.lastPathComponent)
                continue
            }
            files += isFolder.boolValue ? xmlFiles(in: url, fileManager: fileManager) : [url]
        }
        // What is there already, to set repeated presets aside (user's request of 2026-12-06).
        let library = load(from: folder, fileManager: fileManager)
        var exact: [AnyHashable: (id: String, name: String)] = [:]
        var tones: [FlexColorPreset.ToneKey: String] = [:]
        for preset in library.presets {
            exact[preset.exactKey] = (preset.id, preset.name)
            if !preset.isCMYK, tones[preset.toneKey(ignoringMode: true)] == nil { tones[preset.toneKey(ignoringMode: true)] = preset.name }
        }
        var candidates: [(file: URL, data: Data, preset: FlexColorPreset)] = []
        var frameCopies: [URL] = []
        for file in files {
            let name = file.lastPathComponent
            // FlexColor's presets are a few kB: a large file is not read whole.
            guard let size = (try? file.resourceValues(forKeys: [.fileSizeKey]))?.fileSize else {
                report.failed.append(name)
                continue
            }
            guard size <= FlexColorPresetLibrary.largestFile else {
                report.ignored.append(name)
                continue
            }
            guard let data = try? Data(contentsOf: file) else {
                report.failed.append(name)
                continue
            }
            guard file.pathExtension.lowercased() == "xml", let settings = FlexColorPreset.settings(in: data) else {
                report.ignored.append(name)
                continue
            }
            let brand = file.deletingLastPathComponent().lastPathComponent
            // FlexFrame's presets (a camera back) are not the X1's (user's decision of 2026-12-06).
            if Self.isFlexFrame(file) {
                report.flexFrame.append(file.deletingPathExtension().lastPathComponent)
                // A copy imported before (byte for byte the same) leaves the library, at the end.
                let copy = folder.appending(path: brand, directoryHint: .isDirectory).appending(path: name)
                if let existing = try? Data(contentsOf: copy), existing == data { frameCopies.append(copy) }
                continue
            }
            let preset = FlexColorPreset(id: brand + "/" + name, brand: brand, name: file.deletingPathExtension().lastPathComponent,
                                         settings: settings, content: FlexColorPreset.content(in: data))
            candidates.append((file, data, preset))
        }
        // The Finder's order, as the library keeps the first of repeated presets;
        // RGB first, so that a CMYK twin finds its RGB preset whatever the order.
        candidates.sort { (a, b) -> Bool in
            if a.preset.folder != b.preset.folder { return a.preset.folder.localizedStandardCompare(b.preset.folder) == .orderedAscending }
            return a.preset.name.localizedStandardCompare(b.preset.name) == .orderedAscending
        }
        let ordered = candidates.filter { !$0.preset.isCMYK } + candidates.filter { $0.preset.isCMYK }
        var written: Set<String> = []
        for (file, data, preset) in ordered {
            let name = file.lastPathComponent
            let brand = preset.folder
            let destination = folder.appending(path: brand, directoryHint: .isDirectory).appending(path: name)
            let existing = try? Data(contentsOf: destination)
            // Lowercase: the Mac's volumes usually ignore case.
            let key = destination.standardizedFileURL.path.lowercased()
            if written.contains(key), existing != data {
                report.clashing.append(brand + "/" + name)
                continue
            }
            if existing == data {
                written.insert(key)
                report.unchanged.append(name)
                continue
            }
            if preset.isCMYK, let rgb = tones[preset.toneKey(ignoringMode: true)] {
                report.cmykVariants.append(.init(name: preset.name, of: rgb))
                continue
            }
            let tone = preset.exactKey
            if let first = exact[tone], first.id.lowercased() != preset.id.lowercased() {
                report.duplicates.append(.init(name: preset.name, of: first.name))
                continue
            }
            do {
                try fileManager.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
                try data.write(to: destination, options: .atomic)
                written.insert(key)
                exact[tone] = (preset.id, preset.name)
                if !preset.isCMYK, tones[preset.toneKey(ignoringMode: true)] == nil {
                    tones[preset.toneKey(ignoringMode: true)] = preset.name
                }
                report.copiedByType[preset.filmType, default: 0] += 1
                if existing == nil { report.added.append(name) } else { report.replaced.append(name) }
            } catch {
                report.failed.append(name)
            }
        }
        // FlexFrame copies left by an earlier import, unless this import wrote the same path.
        for copy in frameCopies where !written.contains(copy.standardizedFileURL.path.lowercased()) {
            if (try? fileManager.removeItem(at: copy)) != nil {
                report.removed.append(copy.deletingPathExtension().lastPathComponent)
            }
        }
        return report
    }
}
