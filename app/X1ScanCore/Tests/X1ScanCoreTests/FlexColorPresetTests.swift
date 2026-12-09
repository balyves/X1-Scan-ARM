// SPDX-License-Identifier: MIT
import Foundation
import Testing
@testable import X1ScanCore

/// Lot 4, step C: FlexColor presets imported, grouped and applied. Every
/// preset here is written by the test from a dictionary (CLAUDE.md, rule 1).
@MainActor
@Suite(.serialized)
struct FlexColorPresetTests {
    /// A synthetic preset: one `ImageSetting`, black and white points at
    /// `point` (8-bit levels, stored × 64 as FlexColor does).
    static func presetData(name: String, point: (Int, Int) = (6, 231), gray: [Int] = [112, 120, 126, 117],
                           filmType: Int = 1, saturation: Int = 15, mode: Int = 0,
                           extra: [String: Any] = [:]) throws -> Data {
        var version = FlexColorSettingsTests.version(name: name, gray: gray, crop: [1, 1, 5, 5], rotation: 90)
        var correction = version["ImageCorrection"] as? [String: Any] ?? [:]
        let black: Int = point.0 * 64
        let white: Int = point.1 * 64
        correction["Shadow"] = [black, black, black + 64, black + 128]
        correction["Highlight"] = [white, white - 128, white - 64, white]
        correction["FilmType"] = filmType
        correction["Saturation"] = saturation
        correction["Mode"] = mode
        for (key, value) in extra { correction[key] = value }
        version["ImageCorrection"] = correction
        let root: [String: Any] = ["ImageSetting": version]
        return try PropertyListSerialization.data(fromPropertyList: root, format: .xml, options: 0)
    }

    static func write(_ data: Data, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
    }

    // MARK: Names and files

    @Test func gridPointsFromTheName() throws {
        let parsed = try #require(FlexColorPreset.gridName("Stock 100 06-231"))
        #expect(parsed.film == "Stock 100")
        #expect(parsed.point == FlexColorPreset.GridPoint(black: 6, white: 231))
        #expect(FlexColorPreset.gridName("Stock XY 1600") == nil)
        #expect(FlexColorPreset.gridName("Film 231-06") == nil, "the white above the black")
        #expect(FlexColorPreset.gridName("Film 4-2560") == nil, "three digits at most")
        #expect(FlexColorPreset.gridName("06-231") == nil, "a film's name first")
    }

    @Test func onlyAFilmPresetIsAPreset() throws {
        let settings = try #require(FlexColorPreset.settings(in: Self.presetData(name: "Film 06-231")))
        #expect(settings.shadow?.first == 384 && settings.highlight?.first == 14_784)
        let fragment = try PropertyListSerialization.data(fromPropertyList: ["USMAmount": 100, "USMRadius": 10],
                                                          format: .xml, options: 0)
        #expect(FlexColorPreset.settings(in: fragment) == nil, "a tool's fragment")
        let threeF = try PropertyListSerialization.data(
            fromPropertyList: ["CurrentIx": 0, "ImageSettings": [FlexColorSettingsTests.version()]], format: .xml, options: 0)
        #expect(FlexColorPreset.settings(in: threeF) == nil, "a 3F's block")
        #expect(FlexColorPreset.settings(in: Data("not a plist".utf8)) == nil)
    }

    // MARK: Import

    @Test func importCopiesPresetsByBrand() throws {
        let source = try OpenImageTests.folder()
        let library = try OpenImageTests.folder().appending(path: "Presets")
        try Self.write(Self.presetData(name: "Film 06-231"), to: source.appending(path: "BRAND/Film 06-231.xml"))
        try Self.write(Self.presetData(name: "Other", point: (9, 233)), to: source.appending(path: "BRAND/Other.xml"))
        let fragment = try PropertyListSerialization.data(fromPropertyList: ["DustLevel": 2], format: .xml, options: 0)
        try Self.write(fragment, to: source.appending(path: "BRAND/Tool/Dust.xml"))
        try Self.write(Data("x".utf8), to: source.appending(path: "BRAND/notes.txt"))

        let first = FlexColorPresetLibrary.importPresets(from: [source], into: library)
        #expect(first.added.sorted() == ["Film 06-231.xml", "Other.xml"])
        #expect(first.ignored == ["Dust.xml"] && first.failed.isEmpty)
        #expect(FileManager.default.fileExists(atPath: library.appending(path: "BRAND/Other.xml").path(percentEncoded: false)))
        #expect(!FileManager.default.fileExists(atPath: library.appending(path: "Tool").path(percentEncoded: false)))

        let again = FlexColorPresetLibrary.importPresets(from: [source], into: library)
        #expect(again.unchanged.count == 2 && again.copied == 0)

        // A changed file replaces its copy; a file chosen alone takes its folder's name.
        try Self.write(Self.presetData(name: "Other", point: (9, 233), saturation: 7), to: source.appending(path: "BRAND/Other.xml"))
        let one = FlexColorPresetLibrary.importPresets(from: [source.appending(path: "BRAND/Other.xml")], into: library)
        #expect(one.replaced == ["Other.xml"])
        let missing = FlexColorPresetLibrary.importPresets(from: [source.appending(path: "none")], into: library)
        #expect(missing.failed == ["none"])

        // Two folders of the same name in one import: the second file of the same name is not copied over the first.
        let twins = try OpenImageTests.folder()
        try Self.write(Self.presetData(name: "Same", saturation: 3), to: twins.appending(path: "A/KIT/Same.xml"))
        try Self.write(Self.presetData(name: "Same", saturation: 9), to: twins.appending(path: "B/KIT/Same.xml"))
        let clash = FlexColorPresetLibrary.importPresets(from: [twins], into: try OpenImageTests.folder())
        #expect(clash.added == ["Same.xml"] && clash.clashing == ["KIT/Same.xml"])
    }

    // MARK: Library

    static func library(_ files: [(path: String, point: (Int, Int))]) throws -> (FlexColorPresetLibrary, URL) {
        let folder = try OpenImageTests.folder().appending(path: "Presets")
        for file in files {
            let name = (file.path as NSString).lastPathComponent.replacingOccurrences(of: ".xml", with: "")
            try Self.write(Self.presetData(name: name, point: file.point), to: folder.appending(path: file.path))
        }
        return (FlexColorPresetLibrary.load(from: folder), folder)
    }

    @Test func filmsAndTheirGrid() throws {
        let (library, _) = try Self.library([
            ("LOCAL/Film 11-231.xml", (11, 231)), ("LOCAL/Film 06-236.xml", (6, 236)),
            ("LOCAL/Film 06-231.xml", (6, 231)), ("BRAND/Plain 200.xml", (1, 254)),
            ("Loose.xml", (0, 255)),
        ])
        #expect(library.presets.count == 5)
        #expect(library.brands == ["BRAND", "LOCAL", ""], "no brand last")
        let film = try #require(library.films(brand: "LOCAL").first)
        #expect(film.name == "Film" && film.isGrid)
        #expect(film.presets.map(\.name) == ["Film 06-231", "Film 06-236", "Film 11-231"])
        #expect(film.blacks == [6, 11])
        #expect(film.whites(black: 6) == [231, 236] && film.whites(black: 11) == [231], "a hole at 11 × 236")
        #expect(film.nearest(black: 11, white: 236)?.name == "Film 11-231")
        #expect(film.preset(after: "LOCAL/Film 11-231.xml", by: 1)?.name == "Film 06-231", "round the film")
        #expect(film.preset(after: "LOCAL/Film 06-231.xml", by: -1)?.name == "Film 11-231")
        let plain = try #require(library.films(brand: "BRAND").first)
        #expect(plain.name == "Plain 200" && !plain.isGrid)
        #expect(library.film(containing: "Loose.xml")?.brand == "")
    }

    // MARK: Film types, repeats (user's request of 2026-12-06)

    /// A library read from files written by the test: (path, point, film type, saturation, mode).
    static func typedLibrary(_ files: [(String, (Int, Int), Int, Int, Int)]) throws -> (FlexColorPresetLibrary, URL) {
        let folder = try OpenImageTests.folder().appending(path: "Presets")
        for (path, point, type, saturation, mode) in files {
            let name = (path as NSString).lastPathComponent.replacingOccurrences(of: ".xml", with: "")
            try Self.write(Self.presetData(name: name, point: point, filmType: type, saturation: saturation, mode: mode),
                           to: folder.appending(path: path))
        }
        return (FlexColorPresetLibrary.load(from: folder), folder)
    }

    @Test func presetsByFilmTypeStandardFirst() throws {
        let (library, _) = try Self.typedLibrary([
            ("Standard/Base positive.xml", (2, 250), 0, 0, 0),
            ("Standard Negative/Base negative.xml", (3, 248), 1, 0, 0),
            ("BRAND/Colour 100.xml", (5, 240), 1, 10, 0),
            ("OTHERCO/Colour 400.xml", (8, 236), 1, 12, 0),
            ("BRAND/Mono 400.xml", (4, 245), 2, 0, 0),
            ("BRAND/Slide 50.xml", (1, 252), 0, 5, 0),
        ])
        let negative = library.group(.colorNegative)
        #expect(negative.standard.map(\.name) == ["Base negative"], "the type's standard settings first")
        #expect(negative.brands.map(\.name) == ["BRAND", "OTHERCO"])
        #expect(negative.brands.first?.films.map(\.name) == ["Colour 100"], "only this type's films")
        #expect(library.group(.positive).standard.map(\.name) == ["Base positive"])
        #expect(library.group(.blackAndWhiteNegative).brands.first?.films.map(\.name) == ["Mono 400"])
        #expect(library.groups.map(\.filmType) == [.positive, .colorNegative, .blackAndWhiteNegative])
        #expect(library.group(nil).isEmpty)
    }

    @Test func repeatsAndCMYKVersionsAreSetAside() throws {
        let (library, _) = try Self.typedLibrary([
            ("BRAND/Colour 100.xml", (5, 240), 1, 10, 0),
            ("OTHER/Colour 100.xml", (5, 240), 1, 10, 0),         // a copy: same name, same content
            ("BRAND/Colour 100 again.xml", (5, 240), 1, 10, 0),   // another name: a film of its own, kept
            ("Standard/Base CMYK.xml", (5, 240), 1, 10, 4),        // the CMYK version of Colour 100
            ("Standard/Alone CMYK.xml", (6, 238), 1, 10, 4),       // CMYK without an RGB twin: kept
            ("BRAND/Colour 100 plus.xml", (5, 240), 1, 10, 1),     // another mode, RGB "+": kept
        ])
        #expect(library.presets.map(\.name).sorted() == ["Alone CMYK", "Colour 100", "Colour 100 again", "Colour 100 plus"])
        let aside = library.setAside.map { "\($0.preset.id) \($0.reason) \($0.of)" }.sorted()
        #expect(aside == ["OTHER/Colour 100.xml duplicate Colour 100", "Standard/Base CMYK.xml cmykVariant Colour 100"])
    }

    @Test func importReportsByTypeAndSetsRepeatsAside() throws {
        let source = try OpenImageTests.folder()
        let library = try OpenImageTests.folder().appending(path: "Presets")
        try Self.write(Self.presetData(name: "Colour 100", point: (5, 240), filmType: 1), to: source.appending(path: "BRAND/Colour 100.xml"))
        try Self.write(Self.presetData(name: "Colour 100", point: (5, 240), filmType: 1), to: source.appending(path: "COPY/Colour 100.xml"))
        try Self.write(Self.presetData(name: "Twin", point: (5, 240), filmType: 1), to: source.appending(path: "BRAND/Twin.xml"))
        try Self.write(Self.presetData(name: "A CMYK", point: (5, 240), filmType: 1, mode: 4), to: source.appending(path: "BRAND/A CMYK.xml"))
        try Self.write(Self.presetData(name: "Slide", point: (1, 252), filmType: 0), to: source.appending(path: "BRAND/Slide.xml"))
        try Self.write(Self.presetData(name: "Mono", point: (4, 245), filmType: 2), to: source.appending(path: "BRAND/Mono.xml"))
        let report = FlexColorPresetLibrary.importPresets(from: [source], into: library)
        #expect(report.copiedByType == [.colorNegative: 2, .positive: 1, .blackAndWhiteNegative: 1], "Twin: its own name, kept")
        #expect(report.duplicates == [.init(name: "Colour 100", of: "Colour 100")])
        #expect(report.cmykVariants == [.init(name: "A CMYK", of: "Colour 100")], "found although listed first")
        #expect(!FileManager.default.fileExists(atPath: library.appending(path: "COPY/Colour 100.xml").path(percentEncoded: false)))

        // A later import: a preset repeating one already imported is set aside too.
        let later = try OpenImageTests.folder()
        try Self.write(Self.presetData(name: "Colour 100", point: (5, 240), filmType: 1), to: later.appending(path: "OTHER/Colour 100.xml"))
        let again = FlexColorPresetLibrary.importPresets(from: [later], into: library)
        #expect(again.duplicates.map(\.of) == ["Colour 100"] && again.copied == 0)
    }

    /// An exact repeat only: a preset whose sharpening differs is kept (x1-ui, 2026-12-06).
    @Test func onlyExactRepeatsAreSetAside() throws {
        let source = try OpenImageTests.folder()
        try Self.write(Self.presetData(name: "Sharp", point: (5, 240)), to: source.appending(path: "BRAND/Sharp.xml"))
        try Self.write(Self.presetData(name: "Soft", point: (5, 240), extra: ["USMAmount": 40]),
                       to: source.appending(path: "BRAND/Soft.xml"))
        try Self.write(Self.presetData(name: "Sliders off", point: (5, 240), extra: ["ApplySliders": false]),
                       to: source.appending(path: "BRAND/Sliders off.xml"))
        let library = FlexColorPresetLibrary.load(from: source)
        #expect(library.presets.count == 3 && library.setAside.isEmpty)
        #expect(FlexColorPreset.content(in: try Self.presetData(name: "A")) == FlexColorPreset.content(in: try Self.presetData(name: "B")),
                "the name aside")
    }

    @Test func aChoiceSetAsideKeepsItsName() throws {
        let (library, _) = try Self.typedLibrary([("BRAND/Colour 100.xml", (5, 240), 1, 10, 0),
                                                  ("OTHER/Colour 100.xml", (5, 240), 1, 10, 0)])
        #expect(library.isSetAside("OTHER/Colour 100.xml") && !library.isSetAside("BRAND/Colour 100.xml"))
    }

    // MARK: Brands and FlexFrame (user's decisions of 2026-12-06)

    @Test func brandsFromTheFilmsName() {
        let cases: [(String, String?)] = [
            ("Gold100 06-231", "KODAK"), ("Ektar 06-231", "KODAK"), ("Portra160 06-231", "KODAK"),
            ("Tri-X 400", "KODAK"), ("T-Max P3200", "KODAK"), ("Pro Image 100", "KODAK"),
            ("Superia 200", "FUJI"), ("Pro 400H", "FUJI"), ("Acros 100 II", "FUJI"), ("Fuji Film 100", "FUJI"),
            ("HP5 Plus", "ILFORD"), ("Pan F 50", "ILFORD"), ("Delta 3200", "ILFORD"), ("XP2 Super", "ILFORD"),
            ("Phoenix 200", "HARMAN"), ("CineStill 800T", "CINESTILL"), ("Kentmere 400", "KENTMERE"),
            ("Fomapan 100", "FOMA"), ("RPX 25", "ROLLEI"), ("Agfa Film 100", "AGFA"),
            ("Film 06-231", nil), ("RGB standard", nil), ("Portrait 06-231", nil), ("Golden hour", nil),
        ]
        for (name, brand) in cases { #expect(FilmBrands.brand(of: name) == brand, "\(name)") }
    }

    @Test func aCollectionGoesUnderItsFilmsBrand() throws {
        let (library, _) = try Self.typedLibrary([
            ("local setups/Gold100 06-231.xml", (6, 231), 1, 10, 0), ("local setups/Gold100 06-236.xml", (6, 236), 1, 10, 0),
            ("KODAK/Kodak Film 200.xml", (4, 240), 1, 10, 0), ("Standard Negative/Gold base.xml", (3, 248), 1, 0, 0),
        ])
        let negative = library.group(.colorNegative)
        #expect(negative.brands.map(\.name) == ["KODAK"], "the collection's folder is not a brand")
        #expect(negative.brands.first?.films.map(\.name) == ["Gold100", "Kodak Film 200"])
        #expect(negative.standard.map(\.name) == ["Gold base"], "a standard preset stays standard")
        #expect(library.presets.first { $0.name == "Gold100 06-231" }?.folder == "local setups")
    }

    @Test func flexFramePresetsAreLeftOut() throws {
        let source = try OpenImageTests.folder()
        let library = try OpenImageTests.folder().appending(path: "Presets")
        let frame = try Self.presetData(name: "Base back", point: (2, 250), filmType: 0)
        try Self.write(frame, to: source.appending(path: "Settings/FlexFrame/Standard/Base back.xml"))
        try Self.write(Self.presetData(name: "Base", point: (3, 249), filmType: 0),
                       to: source.appending(path: "Settings/Flextight/Standard/Base.xml"))
        // A copy left by an import made before this rule.
        try Self.write(frame, to: library.appending(path: "Standard/Base back.xml"))
        let report = FlexColorPresetLibrary.importPresets(from: [source], into: library)
        #expect(report.flexFrame == ["Base back"] && report.removed == ["Base back"])
        #expect(report.added == ["Base.xml"])
        #expect(FlexColorPresetLibrary.load(from: library).presets.map(\.name) == ["Base"])
    }

    @Test func aFlexColorInstallationIsFound() throws {
        let root = try OpenImageTests.folder()
        try FileManager.default.createDirectory(at: root.appending(path: "FlexColor 4.8/Settings/Flextight/Film Specific"),
                                                withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: root.appending(path: "Other/Settings/Flextight"), withIntermediateDirectories: true)
        let found = FlexColorPresetLibrary.flexColorInstallations(roots: [root])
        #expect(found.map { $0.deletingLastPathComponent().lastPathComponent } == ["FlexColor 4.8"], "no other folder entered")
        #expect(FilmBrands.canonical(folder: "Kodak") == "KODAK" && FilmBrands.canonical(folder: "local setups") == "local setups")
    }

    /// The assistant at launch: once, only while no preset is imported (user's decision of 2026-12-06).
    @Test func presetsOfferedOnceAtTheFirstLaunch() throws {
        let empty = OpenImageTests.model()
        #expect(empty.offersFlexColorPresetsAtLaunch())
        #expect(!empty.offersFlexColorPresetsAtLaunch(), "once only")
        let stocked = OpenImageTests.model()
        let (_, folder) = try Self.library([("LOCAL/Film 06-231.xml", (6, 231))])
        stocked.flexColorPresetsFolder = folder
        stocked.reloadFlexColorPresets()
        #expect(!stocked.offersFlexColorPresetsAtLaunch() && stocked.settings.flexColorPresetsOffered)
        #expect(!stocked.offersFlexColorPresetsAtLaunch() && stocked.settings.flexColorPresetsOffered, "presets and the offer made")
    }

    // MARK: Recipe

    @Test func aPresetFillsTheRecipeAndNoneGivesItBack() throws {
        let preset = FlexColorPreset(id: "LOCAL/Film 06-231.xml", brand: "LOCAL", name: "Film 06-231",
                                     settings: try #require(FlexColorPreset.settings(in: Self.presetData(name: "Film 06-231"))))
        var before = Recipe(orientation: Orientation(quarterTurns: 1, mirrored: false))
        before.conversion = ConversionSettings(filmType: .positive)
        before.tones = { var t = ToneSettings.neutral; t.midtones = 10; t.exposure = 0.5; return t }()
        before.color = { var c = ColorSettings.neutral; c.saturation = 5; return c }()
        var taken = FlexColorHeritage(origin: .file, name: "a version", version: 1)
        taken.creator = "Someone"
        before.flexColor = taken

        let with = preset.applied(to: before, film: "Film")
        #expect(with.conversion?.filmType == .colorNegative)
        let levels = try #require(with.conversion?.flexColorLevels)
        #expect(levels.shadow[0] == 6 && levels.highlight[0] == 231 && levels.gray == [112, 120, 126, 117])
        #expect(abs(with.appliedTones.midtones - 100 * log2(142.0 / 127)) < 1e-9, "the master grey's factor")
        #expect(with.appliedTones.exposure == 0.5, "other tones kept")
        #expect(with.appliedColor.saturation == 15)
        #expect(with.orientation == before.orientation && with.crop == before.crop, "a preset's geometry is ignored")
        #expect(with.flexColor?.origin == .preset && with.flexColor?.name == "Film 06-231")
        #expect(with.flexColor?.filmStock == "Film" && with.flexColor?.creator == "Someone")
        #expect(with.flexColorPreset?.baseline == FlexColorPresetChoice.Baseline(before))

        // A second preset keeps the first baseline.
        let other = FlexColorPreset(id: "Other.xml", brand: "", name: "Other",
                                    settings: try #require(FlexColorPreset.settings(in: Self.presetData(name: "Other", filmType: 0))))
        let twice = other.applied(to: with)
        #expect(twice.conversion?.filmType == .positive && twice.flexColorPreset?.baseline == with.flexColorPreset?.baseline)
        #expect(twice.flexColor?.filmStock == "Other")

        // None: the values before the first preset; the rest as it is now.
        var edited = twice
        edited.tones?.exposure = 1
        let none = FlexColorPresetChoice.removed(from: edited)
        #expect(none.conversion == before.conversion)
        #expect(none.appliedTones.midtones == 10 && none.appliedTones.exposure == 1)
        #expect(none.appliedColor.saturation == 5)
        #expect(none.flexColor == before.flexColor && none.flexColorPreset == nil)

        // Written and read back (version 5).
        #expect(try Recipe.decode(from: twice.jsonData()) == twice)
    }

    @Test func noneWithoutAConversionBefore() throws {
        let preset = FlexColorPreset(id: "a.xml", brand: "", name: "a",
                                     settings: try #require(FlexColorPreset.settings(in: Self.presetData(name: "a"))))
        let with = preset.applied(to: Recipe())
        #expect(with.conversion != nil)
        let none = FlexColorPresetChoice.removed(from: with)
        #expect(none == Recipe(), "as scanned again")
    }

    // MARK: Model

    @Test func chooseUndoStepAndNone() async throws {
        let (model, undo) = try await FlexColorRepriseTests.open(.never)
        let (_, folder) = try Self.library([
            ("LOCAL/Film 06-231.xml", (6, 231)), ("LOCAL/Film 06-236.xml", (6, 236)), ("LOCAL/Film 11-231.xml", (11, 231)),
        ])
        model.flexColorPresetsFolder = folder
        model.reloadFlexColorPresets()
        #expect(model.flexColorPresets.presets.count == 3)
        let first = try #require(model.flexColorPresets.preset(id: "LOCAL/Film 06-231.xml"))

        undo.beginUndoGrouping()
        model.chooseFlexColorPreset(first)
        undo.endUndoGrouping()
        #expect(model.flexColorPresetChoice?.id == first.id && model.usesFlexColorLevels)
        #expect(model.flexColorPresetFilm?.isGrid == true)
        #expect(model.currentGridPoint == FlexColorPreset.GridPoint(black: 6, white: 231))

        undo.beginUndoGrouping()
        model.stepFlexColorPreset(by: 1)
        undo.endUndoGrouping()
        #expect(model.currentGridPoint == FlexColorPreset.GridPoint(black: 6, white: 236))
        undo.beginUndoGrouping()
        model.chooseFlexColorPresetBlack(11)
        undo.endUndoGrouping()
        #expect(model.currentGridPoint == FlexColorPreset.GridPoint(black: 11, white: 231), "the nearest white there")
        undo.beginUndoGrouping()
        model.chooseFlexColorPresetBlack(6)
        model.chooseFlexColorPresetWhite(236)
        undo.endUndoGrouping()
        #expect(model.currentGridPoint == FlexColorPreset.GridPoint(black: 6, white: 236))

        undo.beginUndoGrouping()
        model.chooseFlexColorPreset(nil)
        undo.endUndoGrouping()
        #expect(model.flexColorPresetChoice == nil && model.recipe.conversion == nil && model.recipe.flexColor == nil)
        undo.undo()
        #expect(model.currentGridPoint == FlexColorPreset.GridPoint(black: 6, white: 236), "⌘Z: the preset again")
        undo.undo()
        undo.undo()
        undo.undo()
        #expect(model.currentGridPoint == FlexColorPreset.GridPoint(black: 6, white: 231))
        undo.undo()
        #expect(model.flexColorPresetChoice == nil && model.recipe.conversion == nil)
    }

    @Test func importThroughTheModel() async throws {
        let (model, _) = try await FlexColorRepriseTests.open(.never)
        model.undoManager = nil
        model.flexColorPresetsFolder = try OpenImageTests.folder().appending(path: "Presets")
        let source = try OpenImageTests.folder()
        try Self.write(Self.presetData(name: "Film 06-231"), to: source.appending(path: "LOCAL/Film 06-231.xml"))
        let report = model.importFlexColorPresets(from: [source])
        #expect(report.added == ["Film 06-231.xml"])
        #expect(model.flexColorPresets.films.map(\.name) == ["Film 06-231"], "one file: no grid, its own name")
        #expect(model.flexColorPresets.presets.first?.film == "Film", "the film stock without the point")
    }

    // MARK: Metadata

    /// The film stock reaches a real export, which stays an export (not a protected master).
    @Test func filmStockInATIFFExport() async throws {
        let (model, _) = try await FlexColorRepriseTests.open(.never)
        model.undoManager = nil
        let (_, folder) = try Self.library([("LOCAL/Film 06-231.xml", (6, 231))])
        model.flexColorPresetsFolder = folder
        model.reloadFlexColorPresets()
        model.chooseFlexColorPreset(try #require(model.flexColorPresets.presets.first))
        model.exportSettings = ExportSettings(folder: try OpenImageTests.folder())
        let url = try await model.export().get()
        let packet = try #require(TIFFXMP.packet(in: Data(contentsOf: url)))
        // Among the film fields since lot 2c: an element, with the film keyword.
        #expect(XMPFields.read(packet).film.stock == "Film")
        #expect(String(decoding: packet, as: UTF8.self).contains("|Film</rdf:li>"))
        #expect(!MetadataEditor.isMasterPacket(packet))
    }

    @Test func filmStockInTheExportsXMP() throws {
        let packet = XMPPacket.export(software: "X1 Scan test", date: Date(timeIntervalSince1970: 0), template: nil,
                                      filmStock: "Film & Co")
        let text = String(decoding: packet, as: UTF8.self)
        #expect(text.contains(#"x1scan:FilmStock="Film &amp; Co""#))
        #expect(text.contains(#"xmlns:x1scan="\#(XMPPacket.namespace)""#))
        #expect(!MetadataEditor.isMasterPacket(packet), "still an export's packet")
        #expect(try XMLDocument(data: packet, options: []).rootElement() != nil)
        let none = String(decoding: XMPPacket.export(software: "X1 Scan test", date: Date(timeIntervalSince1970: 0),
                                                     template: nil), as: UTF8.self)
        #expect(!none.contains("FilmStock"))

        var info = MasterInfo(source: .virtual, resolution: 2_000, appVersion: "0.2", date: Date(timeIntervalSince1970: 0))
        info.filmStock = "Film"
        let dng = String(decoding: XMPPacket.master(info), as: UTF8.self)
        #expect(dng.contains("<x1scan:FilmStock>Film</x1scan:FilmStock>"))
    }
}
