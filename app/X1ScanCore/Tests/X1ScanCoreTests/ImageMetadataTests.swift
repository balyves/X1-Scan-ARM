// SPDX-License-Identifier: MIT
import Foundation
import Testing
@testable import X1ScanCore
import X1Image

/// Lot 3a+: the Metadata tool reads and writes the fields of the image shown.
@MainActor
struct ImageMetadataTests {
    static func template() -> MetadataTemplate {
        var t = MetadataTemplate(name: "Studio")
        t.creator = "A. Author"
        t.copyright = "© 2026"
        t.keywords = ["film", "6×7"]
        t.caption = "Pebbles"
        return t
    }

    /// An opened master: never rewritten, its fields go to a sidecar and read back.
    @Test func masterGetsASidecarAndReadsBack() async throws {
        let url = try DisplayConversionTests.negativeFile(width: 64, height: 20)
        var recipe = Recipe()
        recipe.master = MasterReference(file: url.lastPathComponent, sha256: "00")
        try recipe.jsonData().write(to: Recipe.fileURL(forImage: url))
        let before = try Data(contentsOf: url)
        let model = OpenImageTests.model()
        _ = await model.openImage(at: url)
        let file = try #require(model.metadataFileURL)
        #expect(ImageMetadata.writesSidecar(file))
        let previous = ImageMetadata.read(file)
        let outcome = ImageMetadata.save(Self.template(), previous: previous, to: file)
        guard case .sidecar(let sidecar) = outcome else { Issue.record("\(outcome)"); return }
        #expect(sidecar.pathExtension == "xmp")
        #expect(try Data(contentsOf: url) == before, "the master is never rewritten")
        let read = ImageMetadata.read(file)
        #expect(read.creator == "A. Author" && read.copyright == "© 2026" && read.caption == "Pebbles")
        #expect(read.keywords == ["film", "6×7"])
        // A field emptied is removed.
        var edited = read
        edited.caption = ""
        _ = ImageMetadata.save(edited, previous: read, to: file)
        #expect(ImageMetadata.read(file).caption.isEmpty && ImageMetadata.read(file).creator == "A. Author")
    }

    @Test func aPreviewHasNoFile() async {
        let model = OpenImageTests.model()
        model.startPreview()
        await model.session.waitUntilIdle()
        #expect(model.metadataFileURL == nil)
    }

    @Test func fillFromATemplateKeepsWhatItDoesNotFill() {
        var fields = MetadataTemplate(id: "image", name: "")
        fields.credit = "Lab"
        let filled = ImageMetadata.filling(fields, from: Self.template())
        #expect(filled.credit == "Lab" && filled.creator == "A. Author")
    }

    /// A DNG export with XMP: written inside, a field emptied removed from the file's packet, other fields untouched.
    @Test func exportIsEditedInsideAndAFieldRemoved() async throws {
        let url = try DisplayConversionTests.negativeFile(width: 64, height: 20)
        let model = OpenImageTests.model()
        let folder = try OpenImageTests.folder()
        model.exportSettings.folder = folder
        model.exportSettings.nameTemplate = "meta-{n}"
        model.exportSettings.fileType = .dng
        _ = await model.openImage(at: url)
        guard case .success(let export) = await model.export() else { Issue.record("export failed"); return }
        #expect(!ImageMetadata.writesSidecar(export))
        let empty = ImageMetadata.read(export)
        guard case .embedded = ImageMetadata.save(Self.template(), previous: empty, to: export) else {
            Issue.record("not written inside"); return
        }
        let written = ImageMetadata.read(export)
        #expect(written.caption == "Pebbles" && written.creator == "A. Author")
        var edited = written
        edited.caption = ""
        _ = ImageMetadata.save(edited, previous: written, to: export)
        let packet = try #require(TIFFXMP.packet(in: Data(contentsOf: export)))
        let fields = XMPFields.read(packet)
        #expect(fields.caption.isEmpty && fields.creator == "A. Author")
        #expect(!FileManager.default.fileExists(atPath: MetadataEditor.sidecarURL(for: export).path))
    }

    /// A saved scan: its master is the file.
    @Test func aSavedScanUsesItsMaster() async throws {
        let model = OpenImageTests.model()
        model.exportSettings.folder = try OpenImageTests.folder()
        model.startPreview()
        await model.session.waitUntilIdle()
        model.startScan()
        await model.session.waitUntilIdle()
        let master = try #require(model.scanMaster)
        #expect(model.imageKind == .scan && model.metadataFileURL == master)
    }
}
