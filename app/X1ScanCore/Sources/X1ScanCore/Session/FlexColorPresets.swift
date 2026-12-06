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
    /// The folder it was imported from (FlexColor sorts its film presets by
    /// brand); empty for a file at the top of the presets folder.
    public var brand: String
    /// The file's name without its extension.
    public var name: String
    /// The film: the name without its grid point ("Film 06-231" → "Film").
    public var film: String
    /// The black and white points a name ending in "<black>-<white>" gives
    /// (FlexColor's levels / 64, whole 8-bit levels); nil otherwise.
    public var point: GridPoint?
    public var settings: FlexColorSettings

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

    public init(id: String, brand: String, name: String, settings: FlexColorSettings) {
        self.id = id
        self.brand = brand
        self.name = name
        self.settings = settings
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
    public var presets: [FlexColorPreset] = []
    public var films: [FlexColorFilm] = []

    /// The largest preset file read (FlexColor's: a few kB).
    static let largestFile = 1_000_000

    public init(presets: [FlexColorPreset] = []) {
        self.presets = presets
        films = Self.films(of: presets)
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
                                           settings: settings))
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
        var written: Set<String> = []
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
            guard file.pathExtension.lowercased() == "xml", FlexColorPreset.settings(in: data) != nil else {
                report.ignored.append(name)
                continue
            }
            let brand = file.deletingLastPathComponent().lastPathComponent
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
            do {
                try fileManager.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
                try data.write(to: destination, options: .atomic)
                written.insert(key)
                if existing == nil { report.added.append(name) } else { report.replaced.append(name) }
            } catch {
                report.failed.append(name)
            }
        }
        return report
    }
}
