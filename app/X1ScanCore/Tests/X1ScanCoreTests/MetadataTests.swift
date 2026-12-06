// SPDX-License-Identifier: MIT
import Foundation
import Testing
@testable import X1ScanCore
import X1Image
import X1Transport

/// Lot 2, step E: metadata templates, and writing them into files already saved.
struct MetadataTests {
    static func template() -> MetadataTemplate {
        var template = MetadataTemplate(name: "Studio")
        template.creator = "A. Author"
        template.copyright = "© 2026 A. Author"
        template.contact = "author@example.com"
        template.keywords = MetadataTemplate.keywords(from: "film, 6×7; film ,  negative")
        template.caption = "Roll <12> & more"
        template.credit = "Example"
        return template
    }

    static let date = Date(timeIntervalSince1970: 1_795_000_000)

    @Test func keywordsAndEmptiness() {
        #expect(Self.template().cleanKeywords == ["film", "6×7", "negative"])
        #expect(MetadataTemplate(name: "Empty").isEmpty)
        #expect(!Self.template().isEmpty)
    }

    @Test func templatesDefault() throws {
        var templates = MetadataTemplates()
        let first = templates.add(named: "A")
        let second = templates.add(named: "B")
        #expect(templates.defaultID == first, "the first one is the default")
        templates.defaultID = second
        templates.remove(id: second)
        #expect(templates.defaultID == first)
        let decoded = try JSONDecoder().decode(MetadataTemplates.self, from: JSONEncoder().encode(templates))
        #expect(decoded == templates)
    }

    /// Merging replaces what the template writes and keeps everything else.
    @Test func mergeKeepsOtherProperties() throws {
        var info = MasterInfo(source: .virtual, resolution: 2_000, appVersion: "0.2", date: Self.date)
        info.creator = "Old Author"
        let packet = XMPPacket.master(info)
        let merged = try XMPMerge.apply(Self.template(), to: packet, date: Self.date)
        let text = String(decoding: merged, as: UTF8.self)
        #expect(text.contains("A. Author") && !text.contains("Old Author"))
        #expect(text.contains("<x1scan:Resolution>2000</x1scan:Resolution>"), "the scan's fields stay")
        #expect(text.contains("author@example.com") && text.contains("Roll &lt;12&gt; &amp; more"))
        #expect(text.contains("<rdf:li>negative</rdf:li>"))
        _ = try XMLDocument(data: merged)
        // An empty field leaves the packet's value.
        var partial = MetadataTemplate(name: "Keywords only")
        partial.keywords = ["new"]
        let again = String(decoding: try XMPMerge.apply(partial, to: merged, date: Self.date), as: UTF8.self)
        #expect(again.contains("A. Author") && again.contains("<rdf:li>new</rdf:li>") && !again.contains("negative"))
    }

    /// An export's packet is replaced inside the file; every other byte is unchanged.
    @Test func embeddedInAnExport() throws {
        let folder = try temporaryDirectory()
        defer { MasterTests.remove(folder) }
        let samples: [UInt16] = (0..<(300 * 200 * 3)).map { (index: Int) -> UInt16 in UInt16(truncatingIfNeeded: index * 7) }
        let image = RGB16Image(width: 300, height: 200, samples: samples)
        let info = MasterInfo(source: .virtual, resolution: 2_000, appVersion: "0.2", date: Self.date)
        // A DNG export's packet (with its TIFF orientation), not a master's.
        let develop = DevelopInstructions(recipe: Recipe(), width: 300, height: 200)
        let original = DNGWriter.data(for: image, metadata: DNGMetadata(software: "X1 Scan 0.2", date: Self.date,
                                                                         resolution: 2_000,
                                                                         xmp: XMPPacket.master(info, develop: develop)))
        let url = folder.appending(path: "X1-001_v1.dng")
        try original.write(to: url)
        #expect(MetadataEditor.apply(Self.template(), to: url, date: Self.date) == .embedded)
        let edited = try Data(contentsOf: url)
        #expect(edited.prefix(original.count).count == original.count)
        let packet = try #require(TIFFXMP.packet(in: edited))
        #expect(String(decoding: packet, as: UTF8.self).contains("A. Author"))
        #expect(try MiniDNG(edited).samples() == image.samples, "pixels unchanged")
        // Bytes other than the tag 700 entry are those of the original.
        let entry = try #require(TIFFXMP.entry(in: original))
        var differing: [Int] = []
        for index in 0..<original.count where original[index] != edited[index] { differing.append(index) }
        #expect(differing.allSatisfy { ($0 >= entry.position + 4) && ($0 < entry.position + 12) })
        #expect(!FileManager.default.fileExists(atPath: MetadataEditor.sidecarURL(for: url).path))
    }

    /// A master (named by its recipe, or locked) and a .3f get a sidecar; the file is untouched.
    @Test func sidecarForMastersAndReadOnlyFiles() throws {
        let folder = try temporaryDirectory()
        defer { MasterTests.remove(folder) }
        let save = try MasterWriter.write(MasterTests.image, info: MasterTests.info(), recipe: Recipe(),
                                          settings: MasterTests.settings(), folder: folder)
        let before = try MasterWriter.sha256(of: save.url)
        guard case .sidecar(let sidecar) = MetadataEditor.apply(Self.template(), to: save.url, date: Self.date) else {
            Issue.record("a master gets a sidecar")
            return
        }
        #expect(sidecar.lastPathComponent == "Scan-001.xmp")
        #expect(try MasterWriter.sha256(of: save.url) == before, "the master is never written")
        #expect(String(decoding: try Data(contentsOf: sidecar), as: UTF8.self).contains("A. Author"))
        // Applied again: merged into the same sidecar.
        var other = MetadataTemplate(name: "Other")
        other.credit = "Second"
        _ = MetadataEditor.apply(other, to: save.url, date: Self.date)
        let text = String(decoding: try Data(contentsOf: sidecar), as: UTF8.self)
        #expect(text.contains("A. Author") && text.contains("Second") && !text.contains(">Example<"))
        let raw = folder.appending(path: "old.3f")
        try Data("not a real 3F".utf8).write(to: raw)
        guard case .sidecar = MetadataEditor.apply(Self.template(), to: raw, date: Self.date) else {
            Issue.record("a .3f gets a sidecar")
            return
        }
        #expect(try String(contentsOf: raw, encoding: .utf8) == "not a real 3F")
        #expect(MetadataEditor.apply(Self.template(), to: folder.appending(path: "a.jpg"), date: Self.date) == .skipped)
    }

    /// The raw TIFF beside a master gets `<name>.tif.xmp`: the master keeps
    /// `<name>.xmp` (user's decision of 2026-11-28, option a).
    @Test func rawTIFFSidecarDoesNotShareTheMasters() throws {
        let folder = try temporaryDirectory()
        defer { MasterTests.remove(folder) }
        let save = try MasterWriter.write(MasterTests.image, info: MasterTests.info(), recipe: Recipe(),
                                          settings: MasterTests.settings(), folder: folder, rawTIFF: true)
        let tiff = try #require(try save.rawTIFF?.get())
        let before = try Data(contentsOf: tiff)
        guard case .sidecar(let tiffSidecar) = MetadataEditor.apply(Self.template(), to: tiff, date: Self.date),
              case .sidecar(let masterSidecar) = MetadataEditor.apply(Self.template(), to: save.url, date: Self.date) else {
            Issue.record("the raw TIFF and the master get a sidecar each")
            return
        }
        #expect(tiffSidecar.lastPathComponent == "Scan-001.tif.xmp")
        #expect(masterSidecar.lastPathComponent == "Scan-001.xmp")
        #expect(try Data(contentsOf: tiff) == before, "the raw TIFF is not written")
        // A TIFF alone, or a .fff beside the master, keeps Adobe's usual name.
        let alone = folder.appending(path: "Other.tif")
        #expect(MetadataEditor.sidecarURL(for: alone).lastPathComponent == "Other.xmp")
        #expect(MetadataEditor.sidecarURL(for: folder.appending(path: "Scan-001.fff")).lastPathComponent == "Scan-001.xmp")
        // A TIFF beside a DNG edited inside (a DNG export, or one from another application) keeps it too.
        let export = folder.appending(path: "Edited.dng")
        let image = RGB16Image(width: 4, height: 2, samples: [UInt16](repeating: 9, count: 24))
        let packet = XMPPacket.export(software: "X1 Scan 0.2", date: Self.date, template: nil)
        try TIFFWriter.data(for: image, format: .rgb16, compression: .none, iccProfile: nil, xmp: packet).write(to: export)
        #expect(MetadataEditor.sidecarURL(for: folder.appending(path: "Edited.tif")).lastPathComponent == "Edited.xmp")
    }

    /// A broken XMP packet is said as such, the file left as it was.
    @Test func unreadablePacket() throws {
        let folder = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let image = RGB16Image(width: 4, height: 2, samples: [UInt16](repeating: 9, count: 24))
        let original = TIFFWriter.data(for: image, format: .rgb16, compression: .none, iccProfile: nil,
                                       xmp: Data("<not xml".utf8))
        let url = folder.appending(path: "x.tif")
        try original.write(to: url)
        #expect(MetadataEditor.apply(Self.template(), to: url) == .failed(.unreadableMetadata))
        #expect(try Data(contentsOf: url) == original)
    }

    /// A master unlocked and away from its recipe is still recognised by its packet: a sidecar.
    @Test func unlockedMasterWithoutRecipe() throws {
        let folder = try temporaryDirectory()
        defer { MasterTests.remove(folder) }
        let save = try MasterWriter.write(MasterTests.image, info: MasterTests.info(), recipe: Recipe(),
                                          settings: MasterTests.settings(), folder: folder, lock: false)
        let moved = folder.appending(path: "renamed.dng")
        try FileManager.default.moveItem(at: save.url, to: moved)
        let before = try MasterWriter.sha256(of: moved)
        guard case .sidecar = MetadataEditor.apply(Self.template(), to: moved, date: Self.date) else {
            Issue.record("a master gets a sidecar")
            return
        }
        #expect(try MasterWriter.sha256(of: moved) == before)
    }

    /// A big-endian TIFF from another application: only the tag 700 entry and the end change.
    @Test func bigEndianTIFF() throws {
        var packet = Data(XMPPacket.empty(date: Self.date).utf8)
        if packet.count % 2 == 1 { packet.append(0x20) }
        // Header MM, IFD at 8 with 2 entries: 256 (SHORT 1) and 700 (BYTE, count, offset 38).
        var file = Data([0x4D, 0x4D, 0x00, 0x2A, 0x00, 0x00, 0x00, 0x08, 0x00, 0x02])
        file += Data([0x01, 0x00, 0x00, 0x03, 0x00, 0x00, 0x00, 0x01, 0x00, 0x01, 0x00, 0x00])
        let count = UInt32(packet.count)
        let countBytes: [UInt8] = [UInt8(count >> 24), UInt8(count >> 16 & 0xFF), UInt8(count >> 8 & 0xFF), UInt8(count & 0xFF)]
        file += Data([0x02, 0xBC, 0x00, 0x01] + countBytes + [0x00, 0x00, 0x00, 0x26])
        file += Data([0x00, 0x00, 0x00, 0x00])  // no next IFD
        file += packet
        #expect(TIFFXMP.packet(in: file) == packet)
        let merged = try XMPMerge.apply(Self.template(), to: packet, date: Self.date)
        let patched = try TIFFXMP.replacingPacket(in: file, with: merged)
        #expect(TIFFXMP.packet(in: patched) == merged)
        let entry = try #require(TIFFXMP.entry(in: file))
        let changed: [Int] = (0..<file.count).filter { (index: Int) -> Bool in file[index] != patched[index] }
        #expect(changed.allSatisfy { (index: Int) -> Bool in index >= entry.position + 4 && index < entry.position + 12 })
        #expect(patched.count >= file.count + merged.count)
    }

    @Test func filesOfAFolder() throws {
        let folder = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: folder) }
        for name in ["b.tif", "a.DNG", "c.3f", "d.jpg", "e.x1recipe.json", ".hidden.tif"] {
            try Data().write(to: folder.appending(path: name))
        }
        #expect(MetadataEditor.files(in: [folder]).map(\.lastPathComponent) == ["a.DNG", "b.tif", "c.3f"])
    }
}

/// The default template in the app: author and copyright in the master,
/// everything in exports, which stay editable in place.
@MainActor
final class MetadataAppTests {
    private var suites: [String] = []
    private var folders: [URL] = []

    deinit {
        for suite in suites { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
        for folder in folders { MasterTests.remove(folder) }
    }

    @Test func defaultTemplateInMasterAndExports() async throws {
        let folder = try temporaryDirectory()
        folders.append(folder)
        let suite = "X1ScanCoreTests-\(UUID().uuidString)"
        suites.append(suite)
        let scanner = try TestFixtures.scanner()
        let model = AppModel(virtualScanner: { scanner }, inspector: ScannerInspector {
            FakeConnection(responses: [:], openError: TransportError.deviceBusy)
        }, defaults: UserDefaults(suiteName: suite)!, renderEngine: nil)
        model.exportSettings = ExportSettings(folder: folder, nameTemplate: "M-{n}")
        model.locksMasters = false
        var templates = MetadataTemplates(templates: [MetadataTests.template()])
        templates.defaultID = templates.templates[0].id
        model.metadataTemplates = templates
        model.startScan()
        await model.session.waitUntilIdle()
        let master = String(decoding: try Data(contentsOf: try #require(try model.lastScanSave?.get())), as: UTF8.self)
        #expect(master.contains("A. Author") && master.contains("© 2026 A. Author"))
        #expect(!master.contains("author@example.com") && !master.contains("negative"), "only author and copyright")
        let tiff = try await model.export().get()
        let packet = try #require(TIFFXMP.packet(in: Data(contentsOf: tiff)))
        let text = String(decoding: packet, as: UTF8.self)
        #expect(text.contains("author@example.com") && text.contains("<rdf:li>negative</rdf:li>"))
        #expect(MetadataEditor.apply(MetadataTemplate(name: "x"), to: tiff) == .embedded, "editable in place")
        model.exportSettings.fileType = .dng
        let dng = String(decoding: try Data(contentsOf: try await model.export().get()), as: UTF8.self)
        #expect(dng.contains("author@example.com") && dng.contains("<photoshop:Credit>Example</photoshop:Credit>"))
        // Saved with the preferences.
        let again = AppModel(virtualScanner: { scanner }, inspector: ScannerInspector {
            FakeConnection(responses: [:], openError: TransportError.deviceBusy)
        }, defaults: UserDefaults(suiteName: suite)!, renderEngine: nil)
        #expect(again.metadataTemplates == templates)
    }
}
