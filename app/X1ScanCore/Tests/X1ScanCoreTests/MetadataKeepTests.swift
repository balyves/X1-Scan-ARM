// SPDX-License-Identifier: MIT
import Foundation
import ImageIO
import Testing
@testable import X1ScanCore
import X1Image

/// User's tests of 2026-11-29 (lot 3a+): editing the metadata of an export
/// must keep every other field (make, model, lens, owner, the rest of the
/// XMP and the TIFF tags). Written, then everything of the original read back.
@MainActor
struct MetadataKeepTests {
    /// What ImageIO (Preview, the Finder) reads: TIFF, Exif, ExifAux.
    static func properties(_ url: URL) -> [String: [String: String]] {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let all = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any] else { return [:] }
        var out: [String: [String: String]] = [:]
        for group in ["{TIFF}", "{Exif}", "{ExifAux}"] {
            guard let values = all[group] as? [String: Any] else { continue }
            out[group] = values.mapValues { String(describing: $0) }
        }
        return out
    }

    /// The attributes and child elements of the packet's rdf:Description, as "name=value".
    static func description(_ url: URL) throws -> Set<String> {
        let packet = try #require(TIFFXMP.packet(in: Data(contentsOf: url)))
        let document = try XMLDocument(data: packet, options: [])
        let node = try #require(try document.nodes(forXPath: "//*[local-name()='Description']").first as? XMLElement)
        var items: Set<String> = []
        for attribute in node.attributes ?? [] where attribute.name != "xmp:MetadataDate" {
            items.insert("\(attribute.name ?? "")=\(attribute.stringValue ?? "")")
        }
        for case let child as XMLElement in node.children ?? [] {
            items.insert("\(child.name ?? "")=\(child.stringValue ?? "")")
        }
        return items
    }

    /// A scan saved with a holder and an owner, then exported.
    static func export(_ type: ExportFileType) async throws -> URL {
        let model = OpenImageTests.model()
        model.exportSettings.folder = try OpenImageTests.folder()
        model.exportSettings.nameTemplate = "keep-{n}"
        model.exportSettings.compression = .none
        model.exportSettings.scannerOwner = "Owner Name"
        model.exportSettings.fileType = type
        model.scanSettings.holderID = model.holders.ownedHolders.first?.id
        var template = MetadataTemplate(name: "Studio")
        template.creator = "A. Author"
        model.metadataTemplates = MetadataTemplates(templates: [template], defaultID: template.id)
        model.startPreview()
        await model.session.waitUntilIdle()
        model.startScan()
        await model.session.waitUntilIdle()
        guard case .success(let url) = await model.export() else { throw TimeoutError() }
        return url
    }

    /// Everything of `before` is still there, with the same value.
    static func expectKept(_ url: URL, before: [String: [String: String]], description: Set<String>, tags: [UInt16]) throws {
        let after = properties(url)
        for (group, values) in before {
            for (key, value) in values {
                #expect(after[group]?[key] == value, "\(group) \(key): \(value) → \(after[group]?[key] ?? "missing")")
            }
        }
        let kept = try Self.description(url)
        #expect(description.subtracting(kept).isEmpty, "lost: \(description.subtracting(kept))")
        let data = try Data(contentsOf: url)
        #expect(try TIFFFile(data).entries.keys.sorted() == tags, "the TIFF tags are the same")
        let packet = String(decoding: try #require(TIFFXMP.packet(in: data)), as: UTF8.self)
        #expect(packet.hasPrefix("<?xpacket begin=\"\u{FEFF}\"") && !packet.contains("<?xml"), "the usual packet form")
        #expect(packet.hasSuffix(#"<?xpacket end="w"?>"#))
        // ImageIO parses the packet itself (not only the TIFF tags): the owner comes from the XMP.
        let source = try #require(CGImageSourceCreateWithURL(url as CFURL, nil))
        let metadata = try #require(CGImageSourceCopyMetadataAtIndex(source, 0, nil))
        let owner = CGImageMetadataCopyStringValueWithPath(metadata, nil, "aux:OwnerName" as CFString) as String?
        #expect(owner == "Owner Name", "the XMP read by ImageIO")
    }

    @Test func metadataToolKeepsEverythingElse() async throws {
        for type in [ExportFileType.tiff, .dng] {
            let url = try await Self.export(type)
            let before = Self.properties(url)
            #expect(before["{ExifAux}"]?["OwnerName"] == "Owner Name" && before["{ExifAux}"]?["LensModel"] != nil)
            let description = try Self.description(url)
            let tags = try TIFFFile(Data(contentsOf: url)).entries.keys.sorted()
            let previous = ImageMetadata.read(url)
            var fields = previous
            fields.caption = "Pebbles"
            fields.keywords = ["film"]
            guard case .embedded = ImageMetadata.save(fields, previous: previous, to: url) else {
                Issue.record("\(type): not written inside"); continue
            }
            try Self.expectKept(url, before: before, description: description, tags: tags)
            #expect(ImageMetadata.read(url).caption == "Pebbles" && ImageMetadata.read(url).creator == "A. Author")
        }
    }

    /// Lot 2's File › Edit Metadata of Files… follows the same rule.
    @Test func batchEditKeepsEverythingElse() async throws {
        let url = try await Self.export(.tiff)
        let before = Self.properties(url)
        let description = try Self.description(url)
        let tags = try TIFFFile(Data(contentsOf: url)).entries.keys.sorted()
        var template = MetadataTemplate(name: "Batch")
        template.copyright = "© 2026"
        guard case .embedded = MetadataEditor.apply(template, to: url) else { Issue.record("not written inside"); return }
        // The author written by the export stays; the copyright is added.
        try Self.expectKept(url, before: before, description: description, tags: tags)
        #expect(ImageMetadata.read(url).copyright == "© 2026")
    }
}

/// User's tests of 2026-11-29: the TIFF exports of a master opened with
/// File › Open… had lost the holder and the owner. Every export path, converted or raw.
@MainActor
struct ExportDeviceTests {
    static func check(_ url: URL, _ label: String) {
        let p = MetadataKeepTests.properties(url)
        #expect(p["{TIFF}"]?["Make"] == "X1 Scan" && p["{TIFF}"]?["Model"] == "Flextight X1", "\(label): make, model")
        #expect(p["{ExifAux}"]?["LensModel"]?.hasPrefix("Film holder") == true, "\(label): lens")
        #expect(p["{ExifAux}"]?["OwnerName"] == "Owner Name", "\(label): owner")
    }

    @Test func scanAndOpenedMasterExportsKeepTheDevice() async throws {
        let model = OpenImageTests.model()
        model.exportSettings.folder = try OpenImageTests.folder()
        model.exportSettings.nameTemplate = "dev-{n}"
        model.exportSettings.scannerOwner = "Owner Name"
        model.scanSettings.holderID = model.holders.ownedHolders.first?.id
        model.startPreview()
        await model.session.waitUntilIdle()
        model.startScan()
        await model.session.waitUntilIdle()
        let master = try #require(model.scanMaster)
        guard case .success(let scanTIFF) = await model.export() else { Issue.record("export"); return }
        Self.check(scanTIFF, "scan, raw TIFF")
        // The owner changed in Settings since the scan: an opened master keeps its own.
        model.exportSettings.scannerOwner = "Someone Else"
        _ = await model.openImage(at: master)
        guard case .success(let rawTIFF) = await model.export() else { Issue.record("export"); return }
        Self.check(rawTIFF, "opened master, raw TIFF")
        model.setFilmType(.colorNegative)
        guard case .success(let convertedTIFF) = await model.export() else { Issue.record("export"); return }
        Self.check(convertedTIFF, "opened master, converted TIFF")
        model.exportSettings.fileType = .dng
        guard case .success(let dng) = await model.export() else { Issue.record("export"); return }
        Self.check(dng, "opened master, positive DNG")
    }
}
