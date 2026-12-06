// SPDX-License-Identifier: MIT
import CoreGraphics
import Foundation
import Testing
@testable import X1ScanCore
import X1Image
import X1Transport

/// Lot 3a, step 2: File > Open… shows a master DNG or a 3F, read only.
@MainActor
struct OpenImageTests {
    static func folder() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "X1ScanOpen-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static func image(width: Int = 40, height: Int = 30) -> RGB16Image {
        let samples: [UInt16] = (0..<(width * height * 3)).map { (i: Int) -> UInt16 in UInt16((i * 211) % 65_536) }
        return RGB16Image(width: width, height: height, samples: samples)
    }

    static func model() -> AppModel {
        let defaults = UserDefaults(suiteName: "X1ScanOpen-\(UUID().uuidString)")!
        return AppModel(virtualScanner: { try TestFixtures.scanner() },
                        inspector: ScannerInspector { FakeConnection(responses: [:], openError: TransportError.deviceBusy) },
                        defaults: defaults, renderEngine: nil)
    }

    static let metadata = DNGMetadata(software: "X1 Scan test", date: Date(timeIntervalSince1970: 1_795_000_000),
                                      timeZone: TimeZone(identifier: "UTC")!, resolution: 2_000)

    @Test func masterDNGWithItsRecipe() async throws {
        let folder = try Self.folder()
        let url = folder.appending(path: "X1-001.dng")
        let image = Self.image()
        let bytes = DNGWriter.data(for: image, metadata: Self.metadata)
        try bytes.write(to: url)
        var recipe = Recipe(orientation: Orientation(quarterTurns: 1))
        recipe.crop.angle = 1.5
        recipe.crop.frame = CGRect(x: 0.1, y: 0.1, width: 0.5, height: 0.5)
        try recipe.jsonData().write(to: Recipe.fileURL(forImage: url))
        let before = try Data(contentsOf: url)

        let model = Self.model()
        model.viewSizeChanged(CGSize(width: 800, height: 600))
        let result = await model.openImage(at: url)
        guard case .success(let opened) = result else { Issue.record("not opened: \(result)"); return }
        #expect(opened.format == .masterDNG && opened.recipeFound && opened.resolution == 2_000)
        #expect(model.imageKind == .file && model.currentImage?.exportImage == image)
        #expect(model.recipe.orientation == recipe.orientation && model.recipe.crop.angle == 1.5)
        model.refreshImage()
        await model.waitForRendering()
        // The size was set before the recipe: the frame stays.
        #expect(model.recipe.crop.frame == recipe.crop.frame)
        #expect(model.displayImage != nil && model.frameAppliesToImage)
        // Its exports go to the export folder (only the file opened is read only).
        #expect(model.exportMaster == nil && !model.exportNeedsSavedScan)
        // Read only: the file is not touched.
        #expect(try Data(contentsOf: url) == before)
    }

    /// Lot 3c: the histogram's info line, the parts known for each kind of image.
    @Test func scanInfoLineSaysWhatIsKnown() async throws {
        let folder = try Self.folder()
        let model = Self.model()
        #expect(model.scanInfoLine == nil, "no image")
        // A master with its scan's XMP: holder, resolution, focus position.
        var info = MasterInfo(source: .real, resolution: 2_000, appVersion: "0.2", date: Self.metadata.date)
        info.holderFormat = "6×7"
        info.focusPosition = 16_651
        var metadata = Self.metadata
        metadata.xmp = XMPPacket.master(info, timeZone: TimeZone(identifier: "UTC")!)
        let master = folder.appending(path: "X1-002.dng")
        try DNGWriter.data(for: Self.image(), metadata: metadata).write(to: master)
        _ = await model.openImage(at: master)
        #expect(model.scanInfoLine == ScanInfoLine(holder: "6×7", resolution: 2_000, focusPosition: 16_651))
        // A 3F: its resolution only.
        let old = folder.appending(path: "old scan 002.fff")
        try TIFFWriter.data(for: Self.image(width: 12, height: 9), format: .rgb16, compression: .none, iccProfile: nil,
                            resolution: 3_200).write(to: old)
        _ = await model.openImage(at: old)
        #expect(model.scanInfoLine == ScanInfoLine(resolution: 3_200))
        // A preview without a holder chosen: nothing.
        model.closeOpenedImage()
        model.startPreview()
        await model.session.waitUntilIdle()
        model.refreshImage()
        #expect(model.scanInfoLine == (model.selectedHolder.map { ScanInfoLine(holder: $0.format) }))
    }

    @Test func flexColor3FWithoutRecipe() async throws {
        let folder = try Self.folder()
        let url = folder.appending(path: "old scan 001.fff")
        let image = Self.image(width: 12, height: 9)
        try TIFFWriter.data(for: image, format: .rgb16, compression: .none, iccProfile: nil, resolution: 3_200).write(to: url)
        let model = Self.model()
        let result = await model.openImage(at: url)
        guard case .success(let opened) = result else { Issue.record("not opened: \(result)"); return }
        #expect(opened.format == .flexColor3F && !opened.recipeFound && opened.resolution == 3_200)
        #expect(model.recipe == Recipe() && model.exportMaster == nil)
        #expect(model.imageResolution == 3_200 && model.exportPixelSize?.width == 12)
        // A DNG export of an opened file goes to the export folder too.
        model.exportSettings.fileType = .dng
        #expect(!model.exportNeedsSavedScan)
    }

    @Test func unreadableFilesAreReported() async throws {
        let folder = try Self.folder()
        let text = folder.appending(path: "notes.dng")
        try Data("not an image".utf8).write(to: text)
        let model = Self.model()
        let result = await model.openImage(at: text)
        #expect(result == .failure(.format(.notTIFF)))
        #expect(model.openedImage == nil)
        let other = folder.appending(path: "photo.jpg")
        #expect(await model.openImage(at: other) == .failure(.unknownType("jpg")))
    }

    /// A run replaces the file; the preview's recipe, set aside, comes back.
    @Test func aPreviewReplacesTheOpenedFileAndItsRecipeComesBack() async throws {
        let folder = try Self.folder()
        let url = folder.appending(path: "X1-002.dng")
        try DNGWriter.data(for: Self.image(), metadata: Self.metadata).write(to: url)
        let model = Self.model()
        model.startPreview()
        await model.session.waitUntilIdle()
        model.refreshImage()
        model.rotateClockwise()
        let previewRecipe = model.recipe
        _ = await model.openImage(at: url)
        #expect(model.imageKind == .file && model.recipe == Recipe())
        #expect(model.shownExposure == nil, "the preview's exposure does not describe the file")
        model.startPreview()
        #expect(model.openedImage == nil && model.recipe.orientation == previewRecipe.orientation)
        await model.session.waitUntilIdle()
        #expect(model.imageKind == .preview && model.currentImage != nil)
    }

    @Test func unreadableRecipeIsReported() async throws {
        let folder = try Self.folder()
        let url = folder.appending(path: "X1-003.dng")
        try DNGWriter.data(for: Self.image(), metadata: Self.metadata).write(to: url)
        try Data(#"{"version":99}"#.utf8).write(to: Recipe.fileURL(forImage: url))
        let model = Self.model()
        guard case .success(let opened) = await model.openImage(at: url) else { Issue.record("not opened"); return }
        #expect(!opened.recipeFound && opened.recipeProblem != nil && model.recipe == Recipe())
    }

    /// A 3F's TIFF export names what is known (user's decision of 2026-11-29):
    /// make X1 Scan, model Flextight X1; no holder, no owner.
    @Test func exportOf3FNamesWhatIsKnown() async throws {
        let folder = try Self.folder()
        let url = folder.appending(path: "old 002.fff")
        try TIFFWriter.data(for: Self.image(width: 12, height: 9), format: .rgb16, compression: .none, iccProfile: nil)
            .write(to: url)
        let model = Self.model()
        model.exportSettings.folder = folder
        model.exportSettings.nameTemplate = "export-{n}"
        model.exportSettings.scannerOwner = "Owner Name"
        _ = await model.openImage(at: url)
        guard case .success(let exported) = await model.export() else { Issue.record("export failed"); return }
        let properties = MetadataKeepTests.properties(exported)
        #expect(properties["{TIFF}"]?["Make"] == "X1 Scan" && properties["{TIFF}"]?["Model"] == "Flextight X1")
        #expect(properties["{ExifAux}"]?["LensModel"] == nil && properties["{ExifAux}"]?["OwnerName"] == nil)
    }
}
