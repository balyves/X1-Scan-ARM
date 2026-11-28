// SPDX-License-Identifier: MIT
import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import X1ScanCore
import X1Transport

/// Lot 2, step D: the recipe as instructions for a raw developer, and the DNG export.
struct DevelopInstructionsTests {
    @Test func exifOrientationOfEveryCase() {
        let values: [Int] = (0..<8).map { (index: Int) -> Int in
            DevelopInstructions.exifOrientation(Orientation(quarterTurns: index % 4, mirrored: index >= 4))
        }
        #expect(values == [1, 6, 3, 8, 2, 7, 4, 5])
    }

    @Test func noCropWithoutFrameOrAngle() {
        let develop = DevelopInstructions(recipe: Recipe(orientation: Orientation(quarterTurns: 1)), width: 600, height: 400)
        #expect(develop.orientation == 6 && develop.crop == nil && develop.angle == 0)
    }

    /// A frame drawn in the turned image comes back in stored coordinates.
    @Test func frameBackInStoredCoordinates() throws {
        var crop = CropSettings()
        crop.frame = CGRect(x: 0, y: 0, width: 0.5, height: 0.25)  // top left of the turned image
        let develop = DevelopInstructions(recipe: Recipe(orientation: Orientation(quarterTurns: 1), crop: crop),
                                          width: 600, height: 400)
        // Turned a quarter clockwise, the top left of the shown image is the bottom left of the stored one.
        let rect = try #require(develop.crop)
        #expect(abs(rect.minX - 0) < 1e-9 && abs(rect.width - 0.25) < 1e-9)
        #expect(abs(rect.minY - 0.5) < 1e-9 && abs(rect.height - 0.5) < 1e-9)
    }

    /// An angle alone: the largest frame without empty corners, as Export renders it; a mirror reverses the angle.
    @Test func angleGivesTheLargestFrame() throws {
        var crop = CropSettings()
        crop.angle = 2
        let plain = DevelopInstructions(recipe: Recipe(crop: crop), width: 600, height: 400)
        let rect = try #require(plain.crop)
        #expect(rect.width < 1 && rect.height < 1 && plain.angle == 2)
        let mirrored = DevelopInstructions(recipe: Recipe(orientation: Orientation(mirrored: true), crop: crop),
                                           width: 600, height: 400)
        #expect(mirrored.angle == -2)
    }

    /// An angle with the constraint off: no frame, but the angle is still written (whole image).
    @Test func angleWithoutConstraint() {
        var crop = CropSettings()
        crop.angle = 1.5
        crop.constrained = false
        let develop = DevelopInstructions(recipe: Recipe(crop: crop), width: 600, height: 400)
        #expect(develop.crop == CGRect(x: 0, y: 0, width: 1, height: 1) && develop.angle == 1.5)
    }

    /// A TIFF and a DNG version never share a number (they would share a recipe).
    @Test func versionNumbersAcrossTypes() {
        let master = URL(filePath: "/tmp/X1-001.dng")
        let taken: Set<String> = ["X1-001_v1.tif", "X1-001_v2.dng"]
        #expect(ExportService.versionFileName(of: master, fileExtension: "dng") { taken.contains($0) } == "X1-001_v3.dng")
        #expect(ExportService.versionFileName(of: master) { taken.contains($0) } == "X1-001_v3.tif")
    }

    @Test func settingsRoundTrip() throws {
        var settings = ExportSettings()
        settings.fileType = .dng
        settings.openAfterExport = .other
        settings.openApplication = URL(filePath: "/Applications/Example.app")
        settings.exportsAfterScan = true
        let decoded = try JSONDecoder().decode(ExportSettings.self, from: JSONEncoder().encode(settings))
        #expect(decoded.fileType == .dng && decoded.openAfterExport == .other && decoded.exportsAfterScan)
        #expect(decoded.openApplication?.lastPathComponent == "Example.app")
        let old = try JSONDecoder().decode(ExportSettings.self, from: Data(#"{"nameTemplate":"A"}"#.utf8))
        #expect(old.fileType == .tiff && old.openAfterExport == .none && !old.exportsAfterScan && old.openApplication == nil)
    }
}

@MainActor
final class ExportDNGTests {
    private var suites: [String] = []
    private var folders: [URL] = []

    deinit {
        for suite in suites { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
        for folder in folders { MasterTests.remove(folder) }
    }

    private func model() throws -> (AppModel, URL) {
        let folder = try temporaryDirectory()
        folders.append(folder)
        let suite = "X1ScanCoreTests-\(UUID().uuidString)"
        suites.append(suite)
        let scanner = try TestFixtures.scanner()
        let model = AppModel(virtualScanner: { scanner }, inspector: ScannerInspector {
            FakeConnection(responses: [:], openError: TransportError.deviceBusy)
        }, defaults: UserDefaults(suiteName: suite)!)
        model.exportSettings = ExportSettings(folder: folder, nameTemplate: "D-{n}")
        model.locksMasters = false
        return (model, folder)
    }

    /// DNG export of a saved scan: the master's pixels, not turned, with the
    /// orientation and the crop as instructions; the master untouched.
    @Test func dngVersionOfTheMaster() async throws {
        let (model, _) = try model()
        model.startScan()
        await model.session.waitUntilIdle()
        model.refreshImage()
        let master = try #require(try model.lastScanSave?.get())
        let fingerprint = try MasterWriter.sha256(of: master)
        model.exportSettings.fileType = .dng
        model.rotateClockwise()
        model.setCropAngle(1.5)
        #expect(model.toolbar.canExport && model.nextExportFileName() == "D-001_v1.dng")
        let url = try await model.export().get()
        #expect(url.lastPathComponent == "D-001_v1.dng")
        let data = try Data(contentsOf: url)
        let file = try MiniDNG(data)
        #expect(try file.uints(274) == [6], "TIFF Orientation: a quarter turn clockwise")
        #expect(try file.uints(256) == [609], "pixels not turned")
        let text = String(decoding: data, as: UTF8.self)
        #expect(text.contains("<tiff:Orientation>6</tiff:Orientation>"))
        #expect(text.contains("<crs:HasCrop>True</crs:HasCrop>") && text.contains("<crs:CropAngle>1.500000</crs:CropAngle>"))
        #expect(try MasterWriter.sha256(of: master) == fingerprint, "the master is never touched")
        let recipe = try Recipe.decode(from: Data(contentsOf: Recipe.fileURL(forImage: url)))
        #expect(recipe.orientation == Orientation(quarterTurns: 1))
        // Then a TIFF version: the next number.
        model.exportSettings.fileType = .tiff
        #expect(try await model.export().get().lastPathComponent == "D-001_v2.tif")
    }

    /// Settings › Export › Scanner owner, filled before the scan, reaches the
    /// master (EXIF CameraOwnerName, XMP aux:OwnerName); the scan resolution
    /// is in IFD 0 and in XMP (user's tests of 2026-11-28).
    @Test func ownerAndResolutionInTheMaster() async throws {
        let (model, _) = try model()
        model.exportSettings.scannerOwner = "Atelier Exemple"
        model.startScan()
        await model.session.waitUntilIdle()
        let master = try #require(try model.lastScanSave?.get())
        let data = try Data(contentsOf: master)
        let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let exif = properties?[kCGImagePropertyExifDictionary] as? [CFString: Any]
        #expect(exif?[kCGImagePropertyExifCameraOwnerName] as? String == "Atelier Exemple")
        let file = try MiniDNG(data)
        for tag in [UInt16(282), UInt16(283)] {
            let entry = try #require(file.entries[tag])
            let numerator: Int = Self.le32(file.bytes, at: entry.valueOffset)
            let denominator: Int = Self.le32(file.bytes, at: entry.valueOffset + 4)
            #expect(entry.type == 5 && numerator == 2000 && denominator == 1, "tag \(tag): 2000/1")
        }
        let text = String(decoding: data, as: UTF8.self)
        #expect(text.contains("<aux:OwnerName>Atelier Exemple</aux:OwnerName>"))
        #expect(text.contains("<tiff:XResolution>2000/1</tiff:XResolution>"))
        #expect(text.contains("<tiff:YResolution>2000/1</tiff:YResolution>"))
        #expect(text.contains("<tiff:ResolutionUnit>2</tiff:ResolutionUnit>"))
    }

    private static func le32(_ bytes: [UInt8], at offset: Int) -> Int {
        (0..<4).reduce(0) { (sum: Int, i: Int) -> Int in sum | Int(bytes[offset + i]) << (8 * i) }
    }

    /// The owner typed in Settings is kept in the preferences: a new model on
    /// the same defaults (the app launched again) reads it back.
    @Test func ownerKeptInThePreferences() throws {
        let suite = "X1ScanCoreTests-\(UUID().uuidString)"
        suites.append(suite)
        let defaults = try #require(UserDefaults(suiteName: suite))
        let first = AppModel(virtualScanner: { throw TimeoutError() }, inspector: ScannerInspector {
            FakeConnection(responses: [:], openError: TransportError.deviceBusy)
        }, defaults: defaults)
        first.exportSettings.scannerOwner = "Atelier Exemple"
        let again = AppModel(virtualScanner: { throw TimeoutError() }, inspector: ScannerInspector {
            FakeConnection(responses: [:], openError: TransportError.deviceBusy)
        }, defaults: defaults)
        #expect(again.exportSettings.scannerOwner == "Atelier Exemple")
    }

    /// DNG needs a saved scan: Export is disabled on a preview.
    @Test func dngNeedsASavedScan() async throws {
        let (model, _) = try model()
        model.startPreview()
        await model.session.waitUntilIdle()
        model.exportSettings.fileType = .dng
        #expect(model.exportNeedsSavedScan && !model.toolbar.canExport)
        model.exportSettings.fileType = .tiff
        #expect(!model.exportNeedsSavedScan && model.toolbar.canExport)
    }

    /// "Also export after each scan": the master, then its first version; the opener is called.
    @Test func exportAfterEachScan() async throws {
        let (model, folder) = try model()
        model.exportSettings.exportsAfterScan = true
        var opened: [URL] = []
        model.openExported = { opened.append($0) }
        model.startScan()
        await model.session.waitUntilIdle()
        try await waitUntil { model.lastExport != nil }
        let version = try #require(try model.lastExport?.get())
        #expect(version.lastPathComponent == "D-001_v1.tif")
        #expect(opened == [version])
        #expect(FileManager.default.fileExists(atPath: folder.appending(path: "D-001.dng").path))
    }
}
