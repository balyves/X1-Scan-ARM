// SPDX-License-Identifier: MIT
import Foundation
import Testing
@testable import X1ScanCore

/// Lot 2c, step A: Settings › Presets (stars, hidden films and brands,
/// search, Delete) and the shorter Develop › Conversion › Preset menu.
/// Every preset is written by the test (CLAUDE.md, rule 1).
@MainActor
@Suite(.serialized)
struct FlexColorPresetLibraryTests {
    /// Colour negatives of two brands, a standard one, a B&W and a positive.
    static func library() throws -> (FlexColorPresetLibrary, URL) {
        try FlexColorPresetTests.typedLibrary([
            ("Standard Negative/Base negative.xml", (3, 248), 1, 0, 0),
            ("BRAND/Colour 100 06-231.xml", (6, 231), 1, 10, 0),
            ("BRAND/Colour 100 06-236.xml", (6, 236), 1, 10, 0),
            ("BRAND/Colour 100 11-231.xml", (11, 231), 1, 10, 0),
            ("BRAND/Colour 400.xml", (5, 240), 1, 11, 0),
            ("OTHERCO/Colour 800.xml", (8, 236), 1, 12, 0),
            ("OTHERCO/Mono 400.xml", (4, 245), 2, 0, 0),
            ("BRAND/Slide 50.xml", (1, 252), 0, 5, 0),
        ])
    }

    static func film(_ library: FlexColorPresetLibrary, _ name: String) throws -> FlexColorFilm {
        try #require(library.films.first { $0.name == name })
    }

    @Test func aFilmsKeyIsItsTypeBrandAndName() throws {
        let (library, _) = try Self.library()
        let grid = try Self.film(library, "Colour 100")
        #expect(FlexColorPresetMarks.key(of: grid) == "colorNegative/brand/colour 100", "not a file's path")
        #expect(grid.gridSize?.blacks == 2 && grid.gridSize?.whites == 2, "2 × 2 with a hole")
        #expect(try Self.film(library, "Colour 400").gridSize == nil)
        #expect(grid.folders == ["BRAND"])
    }

    @Test func starsAndHiddenAreExclusive() throws {
        let (library, _) = try Self.library()
        let film = try Self.film(library, "Colour 400")
        var marks = FlexColorPresetMarks()
        marks.setHidden(film, true)
        #expect(marks.isHidden(film))
        marks.setFavorite(film, true)
        #expect(marks.isFavorite(film) && !marks.isFilmHidden(film), "a star shows the film again")
        marks.setHidden(film, true)
        #expect(!marks.isFavorite(film), "hidden loses its star")
        marks.setHidden(film, false)
        marks.setBrandHidden("brand", true)
        #expect(marks.isBrandHidden("BRAND") && marks.isHidden(film), "a brand hidden whatever its case")
        marks.setFavorite(film, true)
        #expect(!marks.isHidden(film), "a starred film of a hidden brand stays in the menu")
    }

    @Test func theMenuStartsWithStarsAndLeavesHiddenOut() throws {
        let (library, _) = try Self.library()
        var marks = FlexColorPresetMarks()
        marks.setFavorite(try Self.film(library, "Colour 800"), true)
        marks.setFavorite(try Self.film(library, "Mono 400"), true)
        marks.setBrandHidden("OTHERCO", true)
        marks.setHidden(try Self.film(library, "Colour 400"), true)
        let negative = library.group(.colorNegative, marks: marks)
        #expect(negative.favorites.map(\.name) == ["Colour 800"], "only the type's stars")
        #expect(negative.standard.map(\.name) == ["Base negative"])
        #expect(negative.brands.map(\.name) == ["BRAND"], "OTHERCO hidden")
        #expect(negative.brands.first?.films.map(\.name) == ["Colour 100"], "Colour 400 hidden")
        marks.setHidden(try Self.film(library, "Base negative"), true)
        marks.setHidden(try Self.film(library, "Colour 100"), true)
        let short = library.group(.colorNegative, marks: marks)
        #expect(short.standard.isEmpty && short.brands.isEmpty && !short.isEmpty, "the star is left")
        #expect(library.groups(marks: marks).map(\.filmType) == [.positive, .colorNegative, .blackAndWhiteNegative])
        #expect(library.group(.colorNegative).brands.count == 2, "without marks, everything")
    }

    @Test func theShelfByTypeStandardFirstThenBrands() throws {
        let (library, _) = try Self.library()
        #expect(library.shelfTypes == [.colorNegative, .blackAndWhiteNegative, .positive])
        var marks = FlexColorPresetMarks()
        let sections = library.shelf(.colorNegative, marks: marks)
        #expect(sections.map(\.isStandard) == [true, false, false])
        #expect(sections.map(\.brand) == ["", "BRAND", "OTHERCO"])
        #expect(sections[1].films.map(\.name) == ["Colour 100", "Colour 400"])
        marks.setBrandHidden("OTHERCO", true)
        marks.setHidden(try Self.film(library, "Colour 400"), true)
        let hidden = library.shelf(.colorNegative, marks: marks)
        #expect(hidden.map(\.brand) == ["", "BRAND"] && hidden[1].films.map(\.name) == ["Colour 100"])
        let all = library.shelf(.colorNegative, showHidden: true, marks: marks)
        #expect(all.map(\.brand) == ["", "BRAND", "OTHERCO"] && all[2].isHidden && all[1].films.count == 2,
                "Show Hidden")
    }

    @Test func searchFindsAFilmOfAnyType() throws {
        let (library, _) = try Self.library()
        let marks = FlexColorPresetMarks()
        let found = library.shelf(.colorNegative, search: "  mono ", marks: marks)
        #expect(found.flatMap(\.films).map(\.name) == ["Mono 400"], "another type, case aside")
        #expect(library.shelf(.positive, search: "othe", marks: marks).flatMap(\.films).map(\.name) == ["Colour 800", "Mono 400"],
                "by brand too")
        #expect(library.shelf(.positive, search: "nothing", marks: marks).isEmpty)
        #expect(try Self.film(library, "Slide 50").matches("SLÏDE"), "accents aside")
    }

    @Test func marksAreKeptInThePreferences() throws {
        let defaults = try #require(UserDefaults(suiteName: "X1ScanMarks-\(UUID().uuidString)"))
        let (library, _) = try Self.library()
        let settings = AppSettings(defaults: defaults)
        #expect(settings.flexColorPresetMarks.isEmpty)
        settings.flexColorPresetMarks.setFavorite(try Self.film(library, "Colour 400"), true)
        settings.flexColorPresetMarks.setBrandHidden("OTHERCO", true)
        let again = AppSettings(defaults: defaults)
        #expect(again.flexColorPresetMarks == settings.flexColorPresetMarks)
        #expect(again.flexColorPresetMarks.isFavorite(try Self.film(library, "Colour 400")))
    }

    @Test func deleteMovesEveryFileOfTheFilmAndReloads() throws {
        let model = OpenImageTests.model()
        let (_, folder) = try Self.library()
        model.flexColorPresetsFolder = folder
        model.reloadFlexColorPresets()
        // A Trash of the test's own: the user's is never touched.
        let trash = folder.deletingLastPathComponent().appending(path: "Trash")
        try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
        var moved: [String] = []
        model.trashFlexColorPresetFile = { url in
            moved.append(url.lastPathComponent)
            try FileManager.default.moveItem(at: url, to: trash.appending(path: url.lastPathComponent))
        }
        let grid = try Self.film(model.flexColorPresets, "Colour 100")
        #expect(model.flexColorFilmFiles(grid).map(\.lastPathComponent).count == 3)
        #expect(model.trashFlexColorFilm(grid).isEmpty)
        #expect(moved.count == 3, "every point of the grid")
        #expect(!model.flexColorPresets.films.contains { $0.name == "Colour 100" }, "read again")
        #expect(model.flexColorPresets.films.contains { $0.name == "Colour 400" })
        model.trashFlexColorPresetFile = { _ in throw CocoaError(.fileWriteNoPermission) }
        let other = try Self.film(model.flexColorPresets, "Colour 400")
        #expect(model.trashFlexColorFilm(other) == ["Colour 400.xml"], "a file that stays is named")
    }

    @Test func theModelsMenuGroupUsesTheMarks() throws {
        let model = OpenImageTests.model()
        let (_, folder) = try Self.library()
        model.flexColorPresetsFolder = folder
        model.reloadFlexColorPresets()
        model.settings.flexColorPresetMarks.setBrandHidden("BRAND", true)
        #expect(model.flexColorPresetGroup(.colorNegative).brands.map(\.name) == ["OTHERCO"])
    }

    @Test func deleteTakesTheRepeatsSetAsideToo() throws {
        let (library, folder) = try FlexColorPresetTests.typedLibrary([
            ("BRAND/Colour 400.xml", (5, 240), 1, 11, 0),
            ("COPY/Colour 400.xml", (5, 240), 1, 11, 0),
            ("BRAND/Colour 400 CMYK.xml", (5, 240), 1, 11, 4),
            ("BRAND/Colour 400 mine.xml", (5, 240), 1, 11, 0),
            ("BRAND/Other 100.xml", (6, 236), 1, 3, 0),
        ])
        #expect(library.setAside.count == 2)
        let root: String = folder.path(percentEncoded: false)
        func relative(_ urls: [URL]) -> Set<String> {
            let paths: [String] = urls.map { (url: URL) -> String in
                let path: String = url.path(percentEncoded: false).replacingOccurrences(of: root, with: "")
                return path.hasPrefix("/") ? String(path.dropFirst()) : path
            }
            return Set(paths)
        }
        let film = try Self.film(library, "Colour 400")
        let expected: Set<String> = ["BRAND/Colour 400.xml", "COPY/Colour 400.xml", "BRAND/Colour 400 CMYK.xml"]
        #expect(relative(library.fileURLs(of: film, in: folder)) == expected, "its repeat and its CMYK twin")
        let mine = try Self.film(library, "Colour 400 mine")
        #expect(relative(library.fileURLs(of: mine, in: folder)) == ["BRAND/Colour 400 mine.xml"],
                "the same tones under another name: the CMYK twin stays with the first film")
        #expect(relative(library.fileURLs(of: try Self.film(library, "Other 100"), in: folder)) == ["BRAND/Other 100.xml"])
    }
}
