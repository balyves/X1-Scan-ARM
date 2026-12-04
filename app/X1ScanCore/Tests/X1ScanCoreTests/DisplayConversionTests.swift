// SPDX-License-Identifier: MIT
import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import X1ScanCore
import X1Image

/// Lot 3a, step 4: the conversion on the screen and in the TIFF export.
@MainActor
struct DisplayConversionTests {
    /// A master DNG of a synthetic colour negative (base 0.8 0.45 0.25, clear edge on the left).
    static func negativeFile(width: Int = 1_500, height: Int = 300) throws -> URL {
        let image = ConversionTests.negative(width: width, height: height, edge: 30)
        let url = try OpenImageTests.folder().appending(path: "X1-neg.dng")
        try DNGWriter.data(for: image, metadata: OpenImageTests.metadata).write(to: url)
        return url
    }

    @Test func negativeIsShownInvertedAndExported() async throws {
        let url = try Self.negativeFile()
        let model = OpenImageTests.model()
        model.viewSizeChanged(CGSize(width: 800, height: 600))
        _ = await model.openImage(at: url)
        model.refreshImage()
        await model.waitForRendering()
        #expect(model.activeConversion == nil, "shown raw before a choice")
        #expect(model.displayFactor == (1, 1))

        model.setFilmType(.colorNegative)
        model.refreshImage()
        await model.waitForRendering()
        #expect(model.activeConversion?.filmType == .colorNegative)
        let base = try #require(model.resolvedBase)
        #expect(abs(base[0] - 0.8) < 1e-3 && abs(base[2] - 0.25) < 1e-3, "the clear edge, estimated")
        // Fitted in 800 points at 2 pixels per point: the full 1 500 pixels are kept (scale ≥ 1).
        #expect(model.displayImage?.width == 1_500)

        // Zoomed out, a reduced level is converted.
        model.zoom(to: 0.2)
        model.refreshImage()
        await model.waitForRendering()
        #expect(model.displayImage?.width == 750 && model.displayFactor.x == 2)

        // Undo conversion: raw again, the settings kept.
        model.setConversionEnabled(false)
        model.refreshImage()
        await model.waitForRendering()
        #expect(model.activeConversion == nil && model.conversionSettings.filmType == .colorNegative)
        #expect(model.displayImage?.width == 1_500)
    }

    @Test func tiffExportIsThePositive() async throws {
        let url = try Self.negativeFile(width: 400, height: 40)
        let model = OpenImageTests.model()
        let folder = try OpenImageTests.folder()
        model.exportSettings.folder = folder
        model.exportSettings.nameTemplate = "positive"
        model.exportSettings.compression = .none  // read back by TIFFImageReader
        _ = await model.openImage(at: url)
        model.setFilmType(.colorNegative)
        guard case .success(let exported) = await model.export() else { Issue.record("export failed"); return }
        // In the export folder, not next to the opened file, with the conversion in its recipe.
        #expect(exported.deletingLastPathComponent().resolvingSymlinksInPath() == folder.resolvingSymlinksInPath())
        #expect(exported.lastPathComponent == "positive.tif", "\(exported.lastPathComponent)")
        let recipe = try Recipe.decode(from: Data(contentsOf: Recipe.fileURL(forImage: exported)))
        #expect(recipe.conversion?.filmType == .colorNegative)
        let decoded = try TIFFImageReader.read(Data(contentsOf: exported))
        // Left: the clear edge, now black; right: the densest part, now light.
        let row = decoded.image.samples
        let left = Int(row[40 * 3 + 1]), right = Int(row[390 * 3 + 1])
        #expect(left < 3_000 && right > 40_000, "\(left) \(right)")
    }

    /// Lot 3b: the tones reach the screen and the export (the same kernel):
    /// one stop less halves the linear values of the exported positive.
    @Test func tonesAreShownAndExported() async throws {
        let url = try Self.negativeFile(width: 400, height: 40)
        let model = OpenImageTests.model()
        let folder = try OpenImageTests.folder()
        model.exportSettings.folder = folder
        model.exportSettings.compression = .none
        model.viewSizeChanged(CGSize(width: 800, height: 600))
        _ = await model.openImage(at: url)
        model.setFilmType(.colorNegative)
        model.refreshImage()
        await model.waitForRendering()
        let neutral = try #require(model.displayImage)
        model.exportSettings.nameTemplate = "neutral"
        guard case .success(let first) = await model.export() else { Issue.record("export failed"); return }

        var tones = model.toneSettings
        tones.exposure = -1
        model.setTones(tones)
        model.refreshImage()
        await model.waitForRendering()
        #expect(model.displayImage !== neutral, "rendered again with the tones")
        model.exportSettings.nameTemplate = "darker"
        guard case .success(let second) = await model.export() else { Issue.record("export failed"); return }
        let recipe = try Recipe.decode(from: Data(contentsOf: Recipe.fileURL(forImage: second)))
        #expect(recipe.tones?.exposure == -1)
        let a = try TIFFImageReader.read(Data(contentsOf: first)).image.samples
        let b = try TIFFImageReader.read(Data(contentsOf: second)).image.samples
        let i = (20 * 400 + 300) * 3 + 1
        #expect(Int(a[i]) > 4_000)
        #expect(abs(Int(b[i]) * 2 - Int(a[i])) <= 4, "\(a[i]) → \(b[i])")
    }

    /// Lot 3b, step E: the colour reaches the screen and the export (the same
    /// kernel): +4 points of cyan multiply the exported red by 10^−0.1,
    /// green untouched; the recipe keeps the colour.
    @Test func colourIsShownAndExported() async throws {
        let url = try Self.negativeFile(width: 400, height: 40)
        let model = OpenImageTests.model()
        let folder = try OpenImageTests.folder()
        model.exportSettings.folder = folder
        model.exportSettings.compression = .none
        model.viewSizeChanged(CGSize(width: 800, height: 600))
        _ = await model.openImage(at: url)
        model.setFilmType(.colorNegative)
        model.refreshImage()
        await model.waitForRendering()
        model.exportSettings.nameTemplate = "neutral"
        guard case .success(let first) = await model.export() else { Issue.record("export failed"); return }
        let neutral = try #require(model.displayImage)
        var color = model.colorSettings
        color.global.cyan = 4
        model.setColor(color)
        model.refreshImage()
        await model.waitForRendering()
        #expect(model.displayImage !== neutral, "rendered again with the colour")
        model.exportSettings.nameTemplate = "cyan"
        guard case .success(let second) = await model.export() else { Issue.record("export failed"); return }
        let recipe = try Recipe.decode(from: Data(contentsOf: Recipe.fileURL(forImage: second)))
        #expect(recipe.color?.global.cyan == 4)
        let a = try TIFFImageReader.read(Data(contentsOf: first)).image.samples
        let b = try TIFFImageReader.read(Data(contentsOf: second)).image.samples
        let i = (20 * 400 + 300) * 3
        let red: Double = Double(a[i]) * pow(10, -0.1)
        #expect(Int(a[i]) > 4_000)
        #expect(abs(Double(b[i]) - red) <= 4, "\(a[i]) → \(b[i])")
        #expect(abs(Int(b[i + 1]) - Int(a[i + 1])) <= 2, "green untouched")
    }

    /// User's tests of 2026-12-04: an export that lasted long enough is
    /// handed over for a macOS notification; a short one is not.
    @Test func longExportsAreNotified() async throws {
        let url = try Self.negativeFile(width: 64, height: 16)
        let model = OpenImageTests.model()
        model.exportSettings.folder = try OpenImageTests.folder()
        _ = await model.openImage(at: url)
        model.exportNotificationThreshold = .seconds(3_600)
        model.exportSettings.nameTemplate = "short"
        guard case .success = await model.export() else { Issue.record("export failed"); return }
        #expect(model.exportToNotify == nil, "a short export: the status bar is enough")
        model.exportNotificationThreshold = .zero
        model.exportSettings.nameTemplate = "long"
        guard case .success(let file) = await model.export() else { Issue.record("export failed"); return }
        #expect(model.exportToNotify?.url == file)
        model.exportNotified()
        #expect(model.exportToNotify == nil)
    }

    /// DNG of an opened file: in the export folder; the positive by default,
    /// the negative when Output asks for it (lot 3a, user's decision 3).
    @Test func dngExportPositiveOrNegative() async throws {
        let url = try Self.negativeFile(width: 400, height: 40)
        let model = OpenImageTests.model()
        let folder = try OpenImageTests.folder()
        model.exportSettings.folder = folder
        model.exportSettings.nameTemplate = "dng-{n}"
        model.exportSettings.fileType = .dng
        _ = await model.openImage(at: url)
        model.setFilmType(.colorNegative)
        guard case .success(let positive) = await model.export() else { Issue.record("export failed"); return }
        #expect(positive.deletingLastPathComponent().resolvingSymlinksInPath() == folder.resolvingSymlinksInPath())
        #expect(positive.pathExtension == "dng")
        let converted = try DNGReader.read(Data(contentsOf: positive)).image.samples
        #expect(Int(converted[40 * 3 + 1]) < 3_000, "the clear edge is black in the positive")
        model.exportSettings.dngContent = .negative
        guard case .success(let negative) = await model.export() else { Issue.record("export failed"); return }
        let raw = try DNGReader.read(Data(contentsOf: negative)).image.samples
        #expect(Int(raw[40 * 3 + 1]) > 20_000, "the clear edge stays clear in the negative")
        // The positive carries a linear ProfileToneCurve (no curve added by a raw developer); the raw DNG none.
        let positiveFile = try TIFFFile(Data(contentsOf: positive))
        let curve = try #require(positiveFile.entries[50_940])
        #expect(curve.type == 11 && curve.count == 4)
        let floats: [Float] = (0..<4).map { (k: Int) -> Float in
            let bytes = positiveFile.data.subdata(in: (curve.valueOffset + 4 * k)..<(curve.valueOffset + 4 * k + 4))
            return Float(bitPattern: bytes.withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) })
        }
        #expect(floats == [0, 0, 1, 1])
        #expect(try TIFFFile(Data(contentsOf: negative)).entries[50_940] == nil)
        #expect(negative != positive)
        // The TIFF and the positive DNG hold the same pixels (user's tests of 2026-11-29):
        // what differs when they are opened comes from the applications, not from X1 Scan.
        model.exportSettings.fileType = .tiff
        model.exportSettings.compression = .none
        guard case .success(let tiff) = await model.export() else { Issue.record("export failed"); return }
        let tiffSamples = try TIFFImageReader.read(Data(contentsOf: tiff)).image.samples
        #expect(tiffSamples == converted)
        // A converted 16-bit TIFF carries ColorSync's linear sRGB profile (user's decision of 2026-11-29).
        let profile = try #require(TIFFFile(Data(contentsOf: tiff)).entries[34_675])
        #expect(profile.count == ExportService.linearSRGBProfile?.count)
        // Opened again, the positive DNG is not converted a second time.
        _ = await model.openImage(at: positive)
        #expect(model.activeConversion == nil && model.filmType == .positive)
    }

    /// One film per image, shown by Prepare and Develop; a new preview takes
    /// Prepare's film; an opened file keeps its own (user's decision of 2026-11-29).
    @Test func filmTypeIsOneValueSharedByBothMenus() async throws {
        let model = OpenImageTests.model()
        model.startPreview()
        await model.session.waitUntilIdle()
        model.setFilmType(.colorNegative)
        #expect(model.filmType == .colorNegative && model.scanSettings.filmType == .colorNegative)
        #expect(model.recipe.conversion?.filmType == .colorNegative)
        // An opened file: its film changes, not Prepare's saved one.
        _ = await model.openImage(at: try Self.negativeFile(width: 100, height: 20))
        model.setFilmType(.blackAndWhiteNegative)
        #expect(model.filmType == .blackAndWhiteNegative && model.scanSettings.filmType == .colorNegative)
        // Prepare's film changed meanwhile: the next preview takes it.
        model.closeOpenedImage()
        model.scanSettings.filmType = .positive
        model.startPreview()
        #expect(model.filmType == .positive)
        await model.session.waitUntilIdle()
    }
}

@MainActor
struct RollBaseTests {
    /// A base applied to the roll goes to the next image of the roll without a base (lot 3a, step C).
    @Test func baseAppliedToTheRollIsTakenByTheNextImage() async throws {
        let model = OpenImageTests.model()
        model.exportSettings.roll = "Lot-A"
        model.startPreview()
        await model.session.waitUntilIdle()
        model.refreshImage()
        model.setFilmType(.colorNegative)
        model.refreshImage()
        await model.waitForRendering()
        #expect(model.canApplyBaseToRoll)
        model.applyBaseToRoll()
        let applied = try #require(model.rollBases["Lot-A"])
        #expect(model.recipe.conversion?.base?.roll == "Lot-A")
        // The next preview: its own base forgotten, the roll's taken.
        model.startPreview()
        await model.session.waitUntilIdle()
        model.refreshImage()
        let base = try #require(model.recipe.conversion?.base)
        #expect(base.origin == .roll && base.roll == "Lot-A" && base.transmission == applied)
        // Another roll: no base taken.
        model.exportSettings.roll = "Lot-B"
        model.startPreview()
        await model.session.waitUntilIdle()
        model.refreshImage()
        #expect(model.recipe.conversion?.base == nil)
    }

    @Test func noRollNoButton() async throws {
        let model = OpenImageTests.model()
        // A base applied to "Lot-A" from a preview first.
        model.exportSettings.roll = "Lot-A"
        model.startPreview()
        await model.session.waitUntilIdle()
        model.refreshImage()
        model.setFilmType(.colorNegative)
        model.refreshImage()
        await model.waitForRendering()
        model.applyBaseToRoll()
        #expect(model.rollBases["Lot-A"] != nil)
        model.exportSettings.roll = ""
        _ = await model.openImage(at: try DisplayConversionTests.negativeFile(width: 200, height: 30))
        model.setFilmType(.colorNegative)
        model.refreshImage()
        await model.waitForRendering()
        #expect(model.currentRoll.isEmpty && !model.canApplyBaseToRoll)
        // A file opened never takes a roll's base.
        model.exportSettings.roll = "Lot-A"
        model.adoptRollBase()
        #expect(model.recipe.conversion?.base == nil)
        model.setAnalysisMargin(0.07)
        #expect(model.conversionSettings.analysisMargin == 0.07)
    }

    /// Grey 16-bit converted: a linear grey profile; RGB 16-bit not converted: none (lot 2 kept).
    @Test func profilesOfGreyAndRawExports() async throws {
        let url = try DisplayConversionTests.negativeFile(width: 200, height: 20)
        let model = OpenImageTests.model()
        let folder = try OpenImageTests.folder()
        model.exportSettings.folder = folder
        model.exportSettings.nameTemplate = "p-{n}"
        model.exportSettings.compression = .none
        _ = await model.openImage(at: url)
        guard case .success(let raw) = await model.export() else { Issue.record("export failed"); return }
        #expect(try TIFFFile(Data(contentsOf: raw)).entries[34_675] == nil, "raw values: no profile")
        model.setFilmType(.colorNegative)
        model.exportSettings.format = .gray16
        guard case .success(let grey) = await model.export() else { Issue.record("export failed"); return }
        let profile = try #require(TIFFFile(Data(contentsOf: grey)).entries[34_675])
        #expect(profile.count == ExportService.linearGrayProfile?.count)
    }
}

/// Lot 3a+: the export's progress in the status bar, then "Export done" with its file.
@MainActor
struct ExportProgressTests {
    @Test func doneAfterAnExport() async throws {
        let model = OpenImageTests.model()
        model.exportSettings.folder = try OpenImageTests.folder()
        model.exportSettings.nameTemplate = "progress-{n}"
        _ = await model.openImage(at: try DisplayConversionTests.negativeFile(width: 64, height: 20))
        #expect(model.exportProgress == nil && model.exportDone == nil)
        guard case .success(let url) = await model.export() else { Issue.record("export failed"); return }
        #expect(model.exportProgress == nil, "the bar goes when the file is written")
        #expect(model.exportDone == url)
    }

    /// The progress report does nothing without an export (it once crashed on an
    /// exclusive access while the export ran); the name shown is the file written.
    @Test func progressReports() async throws {
        let model = OpenImageTests.model()
        model.reportExportProgress(0.5)
        #expect(model.exportProgress == nil)
        model.exportSettings.folder = try OpenImageTests.folder()
        _ = await model.openImage(at: try DisplayConversionTests.negativeFile(width: 64, height: 20))
        let date = Date()
        let name = (model.nextExportFileName(date: date) as NSString).lastPathComponent
        guard case .success(let url) = await model.export(date: date) else { Issue.record("export failed"); return }
        #expect(url.lastPathComponent == name, "the name shown is the file written")
    }
}
