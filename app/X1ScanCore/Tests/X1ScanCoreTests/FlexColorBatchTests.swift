// SPDX-License-Identifier: MIT
import CoreGraphics
import Foundation
import Testing
@testable import X1ScanCore

/// Lot 4, step D: FlexColor 3F files exported in a batch. Synthetic 3F
/// files only (CLAUDE.md, rule 1).
@MainActor
@Suite(.serialized)
struct FlexColorBatchTests {
    static func write(_ data: Data, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
    }

    /// A synthetic 3F with one version of settings, turned 180°.
    static func threeF() throws -> Data {
        let root: [String: Any] = ["CurrentIx": 0, "ImageSettings": [
            FlexColorSettingsTests.version(gamma: FlexColorSettingsTests.gamma112, gray: [112, 120, 126, 117], rotation: 180)]]
        return try FlexColorRepriseTests.threeF(root, values: (0..<64).map { UInt16($0 * 1_000) })
    }

    @Test func filesOfFoldersAndFiles() throws {
        let folder = try OpenImageTests.folder()
        try Self.write(Data("x".utf8), to: folder.appending(path: "b 002.fff"))
        try Self.write(Data("x".utf8), to: folder.appending(path: "sub/a 001.3F"))
        try Self.write(Data("x".utf8), to: folder.appending(path: "notes.txt"))
        try Self.write(Data("x".utf8), to: folder.appending(path: ".hidden.fff"))
        let single = folder.appending(path: "b 002.fff")
        let files = AppModel.flexColorFiles(in: [folder, single, folder.appending(path: "none.fff")])
        #expect(files.map(\.lastPathComponent) == ["b 002.fff", "a 001.3F"], "the folder's own order, once each")
    }

    @Test func namesAndAnalysisFrame() {
        #expect(AppModel.batchNameTemplate(for: URL(filePath: "/x/old {1} 001.fff")) == "old (1) 001")
        var recipe = Recipe(orientation: Orientation(quarterTurns: 1, mirrored: false))
        #expect(AppModel.batchAnalysisFrame(recipe, width: 200, height: 100) == nil)
        // The top half of the image turned 90° clockwise is the left half of the source.
        recipe.crop.frame = CGRect(x: 0, y: 0, width: 1, height: 0.5)
        #expect(AppModel.batchAnalysisFrame(recipe, width: 200, height: 100) == PixelRect(x: 0, y: 0, width: 100, height: 100))
    }

    @Test func batchExportsEachFileWithItsSettings() async throws {
        let source = try OpenImageTests.folder()
        try Self.write(Self.threeF(), to: source.appending(path: "old 001.fff"))
        try Self.write(Self.threeF(), to: source.appending(path: "old 002.fff"))
        try Self.write(Data("not a 3F".utf8), to: source.appending(path: "broken.fff"))
        let output = try OpenImageTests.folder()
        let model = OpenImageTests.model()
        model.exportSettings = ExportSettings(folder: output, nameTemplate: "{roll}_{frame}")
        let before = model.recipe

        let report = await model.exportFlexColorBatch([source])
        #expect(report.exported.map(\.source) == ["old 001.fff", "old 002.fff"])
        #expect(report.exported.map { $0.file.lastPathComponent } == ["old 001.tif", "old 002.tif"], "named after the 3F")
        #expect(report.exported.allSatisfy { (item: AppModel.FlexColorBatchReport.Exported) -> Bool in item.settingsTaken })
        #expect(report.exported.first?.notApplied.contains { $0.setting == .sharpening } == true)
        #expect(report.failed.map(\.source) == ["broken.fff"])
        if case .unreadable = report.failed.first?.reason {} else { Issue.record("an unreadable 3F") }
        #expect(!report.stopped && report.skipped == 0)
        #expect(model.recipe == before && model.openedImage == nil, "the image shown is not touched")
        #expect(!model.isExporting && model.flexColorBatch == nil && model.exportProgress == nil)

        // The recipe written with each export holds the settings taken.
        let recipeURL = Recipe.fileURL(forImage: try #require(report.exported.first?.file))
        let recipe = try Recipe.decode(from: Data(contentsOf: recipeURL))
        #expect(recipe.flexColor?.origin == .file && recipe.orientation.quarterTurns == 2)
        #expect(recipe.conversion?.flexColorLevels != nil)
        // The files read are never written.
        let original = try Self.threeF()
        #expect(try Data(contentsOf: source.appending(path: "old 001.fff")) == original)
    }

    @Test func nothingToExport() async throws {
        let model = OpenImageTests.model()
        let empty = try OpenImageTests.folder()
        let report = await model.exportFlexColorBatch([empty])
        #expect(report.notStarted == .noFiles && report.exported.isEmpty && !model.isExporting)
    }

    /// Stop: the file being written ends, the others are left and counted.
    @Test func stopAfterTheFileBeingWritten() async throws {
        let source = try OpenImageTests.folder()
        for name in ["old 001.fff", "old 002.fff", "old 003.fff"] {
            try Self.write(Self.threeF(), to: source.appending(path: name))
        }
        let model = OpenImageTests.model()
        model.exportSettings = ExportSettings(folder: try OpenImageTests.folder())
        model.stopFlexColorBatch()
        #expect(!model.flexColorBatchStopping, "no batch: nothing to stop")
        #expect(model.toolbar.canPreview && model.toolbar.canScan, "allowed before the batch")
        let batch = Task { await model.exportFlexColorBatch([source]) }
        while model.flexColorBatch == nil { await Task.yield() }
        #expect(!model.toolbar.canPreview && !model.toolbar.canScan, "no run during a batch")
        model.stopFlexColorBatch()
        #expect(model.flexColorBatchStopping)
        let report = await batch.value
        #expect(report.stopped && report.skipped >= 1)
        #expect(report.exported.count + report.skipped == 3)
        #expect(model.flexColorBatch == nil && !model.flexColorBatchStopping)
    }

    @Test func aRecipeNextToTheFileDecides() async throws {
        let source = try OpenImageTests.folder()
        let file = source.appending(path: "old 001.fff")
        try Self.write(Self.threeF(), to: file)
        try Recipe().jsonData().write(to: Recipe.fileURL(forImage: file))
        let output = try OpenImageTests.folder()
        let model = OpenImageTests.model()
        model.exportSettings = ExportSettings(folder: output)
        let report = await model.exportFlexColorBatch([file])
        #expect(report.exported.count == 1 && report.exported.first?.settingsTaken == false)
    }
}
