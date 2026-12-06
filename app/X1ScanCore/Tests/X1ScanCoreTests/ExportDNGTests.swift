// SPDX-License-Identifier: MIT
import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import X1ScanCore
import X1Preview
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

    private func model(scanner given: VirtualScanner? = nil) throws -> (AppModel, URL) {
        let folder = try temporaryDirectory()
        folders.append(folder)
        let suite = "X1ScanCoreTests-\(UUID().uuidString)"
        suites.append(suite)
        let scanner: VirtualScanner = try given ?? TestFixtures.scanner()
        let model = AppModel(virtualScanner: { scanner }, inspector: ScannerInspector {
            FakeConnection(responses: [:], openError: TransportError.deviceBusy)
        }, defaults: UserDefaults(suiteName: suite)!, renderEngine: nil)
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
        model.setCropAngle(1.3)  // a tenth, as the slider, the field and the rule give (2026-12-02)
        #expect(model.toolbar.canExport && model.nextExportFileName() == "D-001_v1.dng")
        let url = try await model.export().get()
        #expect(url.lastPathComponent == "D-001_v1.dng")
        let data = try Data(contentsOf: url)
        let file = try MiniDNG(data)
        #expect(try file.uints(274) == [6], "TIFF Orientation: a quarter turn clockwise")
        #expect(try file.uints(256) == [609], "pixels not turned")
        let text = String(decoding: data, as: UTF8.self)
        #expect(text.contains("<tiff:Orientation>6</tiff:Orientation>"))
        #expect(text.contains("<crs:HasCrop>True</crs:HasCrop>") && text.contains("<crs:CropAngle>1.300000</crs:CropAngle>"))
        #expect(try MasterWriter.sha256(of: master) == fingerprint, "the master is never touched")
        let recipe = try Recipe.decode(from: Data(contentsOf: Recipe.fileURL(forImage: url)))
        #expect(recipe.orientation == Orientation(quarterTurns: 1) && recipe.crop.angle == 1.3, "the recipe keeps the tenth")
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
        }, defaults: defaults, renderEngine: nil)
        first.exportSettings.scannerOwner = "Atelier Exemple"
        let again = AppModel(virtualScanner: { throw TimeoutError() }, inspector: ScannerInspector {
            FakeConnection(responses: [:], openError: TransportError.deviceBusy)
        }, defaults: defaults, renderEngine: nil)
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

    /// TIFF and DNG versions carry the scan's fields as in the master (make,
    /// model, holder as the lens, owner) besides the template's (user's tests
    /// of 2026-11-28: a TIFF version had none of them).
    @Test func versionsCarryTheScanFields() async throws {
        let (model, _) = try model()
        model.holders.setOwned("50200401", true)
        model.scanSettings.holderID = "50200401"
        model.exportSettings.scannerOwner = "Atelier Exemple"
        var templates = MetadataTemplates(templates: [MetadataTests.template()])
        templates.defaultID = templates.templates[0].id
        model.metadataTemplates = templates
        model.startScan()
        await model.session.waitUntilIdle()
        model.refreshImage()
        let tiffURL = try await model.export().get()
        model.exportSettings.fileType = .dng
        let dngURL = try await model.export().get()
        #expect(tiffURL.pathExtension == "tif" && dngURL.pathExtension == "dng")
        for url in [tiffURL, dngURL] {
            let data = try Data(contentsOf: url)
            let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
            let tiff = properties?[kCGImagePropertyTIFFDictionary] as? [CFString: Any]
            #expect(tiff?[kCGImagePropertyTIFFMake] as? String == "X1 Scan", "\(url.lastPathComponent)")
            #expect(tiff?[kCGImagePropertyTIFFModel] as? String == "Flextight X1", "\(url.lastPathComponent)")
            let packet = try #require(TIFFXMP.packet(in: data))
            let text = String(decoding: packet, as: UTF8.self)
            #expect(text.contains("Film holder 24×36 / 36×24 (50200401)"), "lens: \(url.lastPathComponent)")
            #expect(text.contains("Atelier Exemple"), "owner: \(url.lastPathComponent)")
            #expect(text.contains("A. Author") && text.contains("author@example.com"), "template: \(url.lastPathComponent)")
            #expect(!MetadataEditor.isMasterPacket(packet), "a version is never taken for a master")
        }
        let tiffText = String(decoding: try #require(TIFFXMP.packet(in: Data(contentsOf: tiffURL))), as: UTF8.self)
        #expect(tiffText.contains(#"tiff:Make="X1 Scan""#) && tiffText.contains(#"aux:OwnerName="Atelier Exemple""#))
        #expect(!tiffText.contains("x1scan:"), "no scan fields in a TIFF version")
    }

    /// A preview's export carries the holder and owner set when the preview
    /// completed, not those changed afterwards (user's decision of 2026-11-29).
    @Test func previewExportKeepsItsHolderAndOwner() async throws {
        // The virtual X1 paused halfway through the image reads: the preview
        // is seen incomplete whatever the runner's speed.
        let script: [PreviewStep] = PreviewScript.flexColor4813
        let nonPoll: [PreviewStep] = script.filter { (step: PreviewStep) -> Bool in
            !SimulatedX1.pollingOpcodes.contains(step.command.opcode)
        }
        let imageReads: [Int] = nonPoll.indices.filter { (index: Int) -> Bool in nonPoll[index].kind == .read(.image) }
        let first: Int = try #require(imageReads.first)
        let last: Int = try #require(imageReads.last)
        let halfway: Int = first + (last - first) / 2
        #expect(halfway > first, "paused after some image reads")
        let gate = PreviewGate()
        let (model, _) = try model(scanner: TestFixtures.scanner(pausedAt: halfway, gate: gate))
        model.holders.setOwned("50200401", true)
        model.holders.setOwned("50200403", true)
        model.scanSettings.holderID = "50200401"
        model.exportSettings.scannerOwner = "Atelier Premier"
        model.startPreview()
        defer { Task { await gate.release() } }  // never leaves the runner paused, even if a wait throws
        try await waitUntil { gate.hasPaused }
        // Rendered while incomplete: nothing frozen yet, the panel can still change.
        try await waitUntil { model.session.image.map { !$0.isComplete } ?? false }
        model.refreshImage()
        model.scanSettings.holderID = "50200403"
        model.exportSettings.scannerOwner = "Atelier Exemple"
        await gate.release()
        await model.session.waitUntilIdle()
        model.refreshImage()  // complete: frozen here
        model.scanSettings.holderID = "50200401"
        model.exportSettings.scannerOwner = "Autre"
        let url = try await model.export().get()
        let packet = try #require(TIFFXMP.packet(in: Data(contentsOf: url)))
        let text = String(decoding: packet, as: UTF8.self)
        #expect(text.contains("(50200403)") && !text.contains("(50200401)"), "the holder when the preview completed")
        #expect(text.contains(#"aux:OwnerName="Atelier Exemple""#), "the owner when the preview completed")
    }

    /// "Also export after each scan": the master, then its first version; the opener is called.
    @Test func exportAfterEachScan() async throws {
        let (model, folder) = try model()
        model.exportSettings.exportsAfterScan = true
        var opened: [URL] = []
        model.openExported = { opened.append($0) }
        model.startScan()
        await model.session.waitUntilIdle()
        // The export follows the scan on its own; on the CI's busy runner it took more than 120 s (2026-11-30).
        try await waitUntil(timeout: .seconds(300)) { model.lastExport != nil }
        let version = try #require(try model.lastExport?.get())
        #expect(version.lastPathComponent == "D-001_v1.tif")
        #expect(opened == [version])
        #expect(FileManager.default.fileExists(atPath: folder.appending(path: "D-001.dng").path))
    }
}
