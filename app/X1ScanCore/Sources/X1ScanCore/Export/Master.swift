// SPDX-License-Identifier: MIT
import CryptoKit
import Darwin
import Foundation
import X1Image

/// What the master says about its scan (docs/decisions.md, "Master DNG").
/// Nothing personal: no serial number, no path, no client.
public struct MasterInfo: Sendable, Hashable {
    /// Where the pixels come from.
    public enum Source: String, Sendable, Hashable {
        /// The X1 itself.
        case real = "Flextight X1"
        /// The virtual X1 (captures replayed, or discovery mode's sample film).
        case virtual = "virtual X1"
    }

    public var source: Source
    /// Scan resolution, pixels per inch.
    public var resolution: Int
    /// The holder chosen in the panel (format, Hasselblad reference, holder
    /// code slots when known); nil when not specified.
    public var holderFormat: String?
    public var holderReference: String?
    public var holderCode: [Int]?
    /// The holder as the raw developers' Lens field shows it, always in
    /// English like Software (user's decision of 2026-11-26): "Film holder
    /// 6×7 (50200401)" in XMP aux:Lens and exifEX:LensModel, "Film holder
    /// 6x7 (50200401)" in EXIF LensModel (ASCII).
    public var lens: String?

    /// "Film holder 6×7 (50200401)", without the reference when there is none.
    public static func lens(for holder: Holder) -> String {
        "Film holder " + holder.format + (holder.reference.map { " (\($0))" } ?? "")
    }

    /// The scanner's owner (Settings › Export; empty by default): EXIF
    /// CameraOwnerName and XMP aux:OwnerName ("Owner" in Lightroom).
    /// Nothing is written when empty.
    public var owner: String?
    /// The image window sent to the scanner: first CCD pixel (offset 14),
    /// pixels per line (offset 22), binning (byte 49), and the lines received.
    public var windowFirstColumn: Int?
    public var windowWidth: Int?
    public var windowBinning: Int?
    public var lines: Int?
    /// The focus position sent in the scan's window (read on page 0x20 just
    /// before). Not filled for now (user's decision of 2026-11-26: it comes
    /// with step 2 of the window calculator; docs/decisions.md, "Master DNG").
    public var focusPosition: Int?
    /// "0.2".
    public var appVersion: String
    /// Who publishes the app, read from its copyright line (`publisher(fromCopyright:)`);
    /// nil: "X1 Scan 0.2" alone.
    public var publisher: String?
    public var date: Date
    /// Discovery mode: a synthetic image, never a scan.
    public var sample: Bool
    /// From the default metadata template, written once (user's decision of
    /// 2026-11-26); nil or empty: nothing written.
    public var creator: String?
    public var rights: String?
    /// The film stock of an export (a FlexColor preset's film, lot 4, step
    /// C): x1scan:FilmStock; nil for a master.
    public var filmStock: String?

    public init(source: Source, resolution: Int, appVersion: String, date: Date, sample: Bool = false) {
        self.source = source
        self.resolution = resolution
        self.appVersion = appVersion
        self.date = date
        self.sample = sample
    }

    /// TIFF Software and xmp:CreatorTool: "X1 Scan 0.2 by <publisher>" (user's
    /// request of 2026-11-26), "X1 Scan 0.2" without a publisher.
    public var software: String {
        guard let publisher, !publisher.isEmpty else { return "X1 Scan \(appVersion)" }
        return "X1 Scan \(appVersion) by \(publisher)"
    }

    /// The publisher's name from the app's copyright line ("© 2026 <name>
    /// <legal form>. Code: …"): the text after the year up to the first
    /// full stop, without a trailing legal form (Sàrl, SA, AG, GmbH, Ltd,
    /// Inc, LLC…). The name itself is written only in that line (CLAUDE.md,
    /// rule 2). Nil when the line does not have that shape.
    public static func publisher(fromCopyright line: String?) -> String? {
        guard let line, let symbol = line.firstIndex(of: "©") else { return nil }
        var rest = line[line.index(after: symbol)...].trimmingCharacters(in: .whitespaces)
        if let year = rest.prefix(while: \.isNumber).nonEmpty { rest = String(rest.dropFirst(year.count)) }
        let name = rest.prefix { $0 != "." }.trimmingCharacters(in: .whitespaces)
        var words = name.split(separator: " ").map(String.init)
        let legalForms: Set<String> = ["sàrl", "sarl", "sa", "ag", "gmbh", "ltd", "inc", "llc", "sas", "sàrl.", "s.a."]
        while let last = words.last, words.count > 1, legalForms.contains(last.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ","))) {
            words.removeLast()
        }
        let result = words.joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: ", "))
        return result.isEmpty ? nil : result
    }
}

extension MasterInfo {
    /// The scan's fields written in a master's XMP (`XMPPacket.master`), read
    /// back for the exports of a master opened with File › Open… (user's tests
    /// of 2026-11-29: they lost the holder and the owner). Fields the packet
    /// does not have keep their value in `self`.
    public func reading(masterPacket packet: Data) -> MasterInfo {
        guard let document = try? XMLDocument(data: packet, options: []) else { return self }
        func value(_ name: String) -> String? {
            // X1 Scan's own namespace for its fields; aux for Lens and OwnerName.
            let uri = name == "Lens" || name == "OwnerName" ? "http://ns.adobe.com/exif/1.0/aux/" : XMPPacket.namespace
            let nodes = (try? document.nodes(forXPath: "//*[local-name()='\(name)']")) ?? []
            if let text = nodes.first(where: { ($0 as? XMLElement)?.uri == uri })?.stringValue?
                .trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty { return text }
            let descriptions = (try? document.nodes(forXPath: "//*[local-name()='Description']")) ?? []
            for case let description as XMLElement in descriptions {
                for attribute in description.attributes ?? [] where attribute.localName == name && attribute.uri == uri {
                    if let text = attribute.stringValue, !text.isEmpty { return text }
                }
            }
            return nil
        }
        var info = self
        if let source = value("Source").flatMap(Source.init(rawValue:)) { info.source = source }
        if let resolution = value("Resolution").flatMap(Int.init) { info.resolution = resolution }
        info.holderFormat = value("HolderFormat") ?? info.holderFormat
        info.holderReference = value("HolderReference") ?? info.holderReference
        if let code = value("HolderCode") { info.holderCode = code.split(separator: ",").compactMap { Int($0) } }
        info.lens = value("Lens") ?? info.lens
        info.owner = value("OwnerName") ?? info.owner
        info.windowFirstColumn = value("WindowFirstColumn").flatMap(Int.init) ?? info.windowFirstColumn
        info.windowWidth = value("WindowWidth").flatMap(Int.init) ?? info.windowWidth
        info.windowBinning = value("WindowBinning").flatMap(Int.init) ?? info.windowBinning
        info.focusPosition = value("FocusPosition").flatMap(Int.init) ?? info.focusPosition
        if value("Sample") == "True" { info.sample = true }
        return info
    }
}

/// The XMP packet of a master: XMP basic, Dublin Core (creator and rights
/// only when given) and X1 Scan's own namespace for the scan.
public enum XMPPacket {
    /// X1 Scan's namespace (a name, not a web page).
    public static let namespace = "http://ns.x1scanarm.org/x1scan/1.0/"

    /// `develop`: an export's instructions for raw developers (orientation,
    /// crop, angle); nil for the master.
    /// `template`: the IPTC fields of an export (its author and copyright
    /// replace the master's when given).
    public static func master(_ info: MasterInfo, develop: DevelopInstructions? = nil, template: MetadataTemplate? = nil,
                              timeZone: TimeZone = .current) -> Data {
        var properties: [String] = []
        func add(_ name: String, _ value: String?) {
            guard let value, !value.isEmpty else { return }
            properties.append("   <x1scan:\(name)>\(escaped(value))</x1scan:\(name)>")
        }
        add("Source", info.source.rawValue)
        add("Resolution", String(info.resolution))
        // The scan resolution also in XMP, as in IFD 0. [hypothesis] Camera Raw
        // may still open a raw file at its Workflow Options resolution (300 ppi
        // by default) whatever the file says.
        let ppi = max(info.resolution, 1)
        properties.append("   <tiff:XResolution>\(ppi)/1</tiff:XResolution>")
        properties.append("   <tiff:YResolution>\(ppi)/1</tiff:YResolution>")
        properties.append("   <tiff:ResolutionUnit>2</tiff:ResolutionUnit>")
        add("HolderFormat", info.holderFormat)
        add("HolderReference", info.holderReference)
        add("HolderCode", info.holderCode.map { $0.map(String.init).joined(separator: ",") })
        // The scanner's owner ("Owner" in Lightroom).
        if let owner = info.owner?.trimmingCharacters(in: .whitespacesAndNewlines), !owner.isEmpty {
            properties.append("   <aux:OwnerName>\(escaped(owner))</aux:OwnerName>")
        }
        // The holder in the Lens field of raw developers (aux:Lens) and EXIF's namespace;
        // set aside in x1scan:Holder when the film fields give the camera's lens (lot 2c).
        let film = template?.film ?? FilmFields()
        if let lens = info.lens, !lens.isEmpty {
            if film.hasLens {
                add("Holder", lens)
            } else {
                properties.append("   <aux:Lens>\(escaped(lens))</aux:Lens>")
                properties.append("   <exifEX:LensModel>\(escaped(lens))</exifEX:LensModel>")
            }
        }
        // The camera in the XMP's make and model (and in IFD 0, `DNGMetadata.cameraMake`),
        // the scanner's kept beside them; UniqueCameraModel keeps the scanner's name,
        // and the DNG develops as before in Lightroom (user's tests of 2026-12-09).
        if film.hasCamera {
            add("ScannerMake", DNGMetadata.make)
            add("ScannerModel", DNGMetadata.model)
        }
        add("WindowFirstColumn", info.windowFirstColumn.map(String.init))
        add("WindowWidth", info.windowWidth.map(String.init))
        add("WindowBinning", info.windowBinning.map(String.init))
        add("Lines", info.lines.map(String.init))
        add("FocusPosition", info.focusPosition.map(String.init))
        add("AppVersion", info.appVersion)
        if info.sample { add("Sample", "True") }
        if film.stock.trimmed.isEmpty { add("FilmStock", info.filmStock) }  // otherwise among the film fields

        if let develop {
            properties.append("   <tiff:Orientation>\(develop.orientation)</tiff:Orientation>")
            if let crop = develop.crop {
                func number(_ value: Double) -> String { String(format: "%.6f", value) }
                properties.append("   <crs:HasCrop>True</crs:HasCrop>")
                properties.append("   <crs:CropTop>\(number(crop.minY))</crs:CropTop>")
                properties.append("   <crs:CropLeft>\(number(crop.minX))</crs:CropLeft>")
                properties.append("   <crs:CropBottom>\(number(crop.maxY))</crs:CropBottom>")
                properties.append("   <crs:CropRight>\(number(crop.maxX))</crs:CropRight>")
                properties.append("   <crs:CropAngle>\(number(develop.angle))</crs:CropAngle>")
            }
        }
        var dublinCore: [String] = template?.xmpElements ?? []
        if let keyword = film.hierarchicalKeyword() {
            dublinCore.append("   <lr:hierarchicalSubject><rdf:Bag><rdf:li>\(escaped(keyword))</rdf:li></rdf:Bag></lr:hierarchicalSubject>")
        }
        let replaced = Set((template?.writtenProperties ?? []).map(\.name))
        if !replaced.contains("creator"), let creator = info.creator?.trimmingCharacters(in: .whitespacesAndNewlines), !creator.isEmpty {
            dublinCore.append("   <dc:creator><rdf:Seq><rdf:li>\(escaped(creator))</rdf:li></rdf:Seq></dc:creator>")
        }
        if !replaced.contains("rights"), let rights = info.rights?.trimmingCharacters(in: .whitespacesAndNewlines), !rights.isEmpty {
            dublinCore.append(#"   <dc:rights><rdf:Alt><rdf:li xml:lang="x-default">"#
                              + "\(escaped(rights))</rdf:li></rdf:Alt></dc:rights>")
        }
        let date = isoDate(info.date, timeZone)
        let header: [String] = [
            #"<?xpacket begin="﻿" id="W5M0MpCehiHzreSzNTczkc9d"?>"#,
            #"<x:xmpmeta xmlns:x="adobe:ns:meta/">"#,
            #" <rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">"#,
            #"  <rdf:Description rdf:about="""#,
            #"    xmlns:xmp="http://ns.adobe.com/xap/1.0/""#,
            #"    xmlns:dc="http://purl.org/dc/elements/1.1/""#,
            #"    xmlns:aux="http://ns.adobe.com/exif/1.0/aux/""#,
            #"    xmlns:exifEX="http://cipa.jp/exif/1.0/""#,
            #"    xmlns:tiff="http://ns.adobe.com/tiff/1.0/""#,
            #"    xmlns:photoshop="http://ns.adobe.com/photoshop/1.0/""#,
            #"    xmlns:Iptc4xmpCore="http://iptc.org/std/Iptc4xmpCore/1.0/xmlns/""#,
            #"    xmlns:crs="http://ns.adobe.com/camera-raw-settings/1.0/""#,
            "    xmlns:x1scan=\"\(namespace)\"",
        ]
        // The film fields' namespaces (lot 2c), only when they are written.
        let filmNamespaces: [String] = film.isEmpty ? [] : [
            #"    xmlns:exif="http://ns.adobe.com/exif/1.0/""#,
            #"    xmlns:lr="http://ns.adobe.com/lightroom/1.0/""#,
        ]
        let opening: [String] = [
            "    xmp:CreatorTool=\"\(escaped(info.software))\"",
            "    xmp:CreateDate=\"\(date)\"",
            "    xmp:MetadataDate=\"\(date)\">",
        ]
        let lines: [String] = header + filmNamespaces + opening + dublinCore + properties + [
            "  </rdf:Description>",
            " </rdf:RDF>",
            "</x:xmpmeta>",
            #"<?xpacket end="r"?>"#,
        ]
        return Data(lines.joined(separator: "\n").utf8)
    }

    static func escaped(_ text: String) -> String {
        var out = ""
        for scalar in text.unicodeScalars {
            switch scalar {
            case "&": out += "&amp;"
            case "<": out += "&lt;"
            case ">": out += "&gt;"
            case "\"": out += "&quot;"
            case _ where scalar.value < 0x20 && scalar != "\t" && scalar != "\n": out += " "
            default: out.unicodeScalars.append(scalar)
            }
        }
        return out
    }

    /// "2026-11-26T18:42:07+01:00".
    static func isoDate(_ date: Date, _ timeZone: TimeZone) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = timeZone
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.string(from: date)
    }
}

private extension Substring {
    var nonEmpty: Substring? { isEmpty ? nil : self }
}

/// What `MasterWriter.write` wrote.
public struct MasterSave: Sendable, Hashable {
    /// The master DNG.
    public var url: URL
    public var recipeURL: URL
    /// SHA-256 of the DNG as read back from the disk, lowercase hex.
    public var sha256: String
    /// The master is locked ("Locked" in the Finder). False when the volume
    /// refused it (some network volumes): the master is written all the same.
    public var locked: Bool
    /// The raw TIFF beside it (Settings > Export), when asked for.
    public var rawTIFF: Result<URL, ExportError>?
    /// The value `{n}` took in the name (nil without `{n}`), remembered for the folder.
    public var counter: Int?
}

/// Writes a scan's master once (docs/decisions.md, "Master DNG"): a linear
/// DNG of the scanner's pixels, still a negative, never turned or cropped.
/// Written under a temporary name then renamed without replacing anything
/// (on a volume that refuses that rename, created exclusively instead),
/// read back to compute its SHA-256, which goes into the recipe; then locked.
/// Never overwritten, never written again.
public enum MasterWriter {
    public static let fileExtension = "dng"

    /// `folder` must exist. The name follows `settings` (the template, with
    /// `.dng`); it counts as taken when the DNG, its recipe or (`rawTIFF`)
    /// its TIFF exists. `lock`: false only in tests.
    public static func write(_ image: RGB16Image, info: MasterInfo, recipe: Recipe, settings: ExportSettings,
                             folder: URL, sample: SampleMark? = nil, rawTIFF: Bool = false, lock: Bool = true,
                             context: NameContext = NameContext(), minimumCounter: Int? = nil,
                             timeZone: TimeZone = .current,
                             renameExclusive: @Sendable (String, String) -> Int32 = MasterWriter.renameExclusive,
                             fileManager: FileManager = .default) throws(ExportError) -> MasterSave {
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: folder.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            throw .folderMissing(folder.path)
        }
        let dng = DNGWriter.data(for: image, metadata: DNGMetadata(
            software: info.software, date: info.date, timeZone: timeZone, resolution: info.resolution,
            xmp: XMPPacket.master(info, timeZone: timeZone),
            description: sample.map { _ in SampleMark.description }, lensModel: info.lens,
            ownerName: info.owner?.trimmingCharacters(in: .whitespacesAndNewlines)))
        let taken = isTaken(in: folder, rawTIFF: rawTIFF, fileManager: fileManager)
        // The DNG under a temporary name, then renamed only if the name is still free
        // (RENAME_EXCL). Some volumes refuse that rename (ENOTSUP on a Synology SMB
        // share, 2026-11-26, confirmed by the fallback working there):
        // the final file is then created exclusively (O_CREAT | O_EXCL) and written.
        // Either way an existing file is never replaced.
        let temporary = folder.appending(path: ".x1scan-\(UUID().uuidString).tmp")
        do {
            try dng.write(to: temporary, options: .withoutOverwriting)
        } catch {
            try? fileManager.removeItem(at: temporary)  // a fresh UUID name: only ever ours
            throw ExportError(writing: error)
        }
        var url: URL
        var counter: Int?
        var refused: Set<String> = []
        var renames = true
        while true {
            let choice = ExportService.fileNameChoice(settings: settings, date: info.date, context: context,
                                                      minimumCounter: minimumCounter, suffix: sample?.suffix ?? "",
                                                      fileExtension: fileExtension) { taken($0) || refused.contains($0) }
            let name = choice.name
            counter = choice.counter
            url = folder.appending(path: name)
            let code = renames ? renameExclusive(temporary.path, url.path) : createExclusive(url.path, with: dng)
            if code == 0 { break }
            if code == EEXIST {
                refused.insert(name)  // appeared in between: the next free name
                continue
            }
            if renames && Self.renameUnsupported.contains(code) {
                renames = false  // the same name again, created exclusively
                continue
            }
            try? fileManager.removeItem(at: temporary)
            throw ExportError(errno: code)
        }
        if !renames { try? fileManager.removeItem(at: temporary) }
        // Read back: the fingerprint is of what the disk holds.
        let sha256: String
        do {
            let written = try Data(contentsOf: url)
            guard written == dng else {
                try? fileManager.removeItem(at: url)
                throw ExportError.write("the file read back differs from the file written")
            }
            sha256 = SHA256.hash(data: written).map { String(format: "%02x", $0) }.joined()
        } catch let error as ExportError {
            throw error
        } catch {
            try? fileManager.removeItem(at: url)
            throw ExportError(writing: error)
        }
        // The recipe, with the master's name and fingerprint. Without it the master is removed:
        // a master is never left without its recipe.
        var recipe = recipe
        recipe.sample = sample != nil
        recipe.master = MasterReference(file: url.lastPathComponent, sha256: sha256)
        let recipeURL = Recipe.fileURL(forImage: url)
        do {
            try recipe.jsonData().write(to: recipeURL, options: .withoutOverwriting)
        } catch {
            try? fileManager.removeItem(at: url)
            throw ExportError(writing: error)
        }
        let locked = lock && (try? fileManager.setAttributes([.immutable: true], ofItemAtPath: url.path)) != nil
        var save = MasterSave(url: url, recipeURL: recipeURL, sha256: sha256, locked: locked, counter: counter)
        if rawTIFF {
            let tiffURL = url.deletingPathExtension().appendingPathExtension("tif")
            var tiffSettings = settings
            tiffSettings.format = .rgb16
            save.rawTIFF = Result { () throws(ExportError) -> URL in
                do {
                    try ExportService.tiffData(for: image, settings: tiffSettings, resolution: info.resolution,
                                               description: sample.map { _ in SampleMark.description })
                        .write(to: tiffURL, options: .withoutOverwriting)
                } catch {
                    throw ExportError(writing: error)
                }
                return tiffURL
            }
        }
        return save
    }

    /// A master's name is taken in `folder` when the DNG, its recipe or
    /// (`rawTIFF`) its TIFF exists. Shared with the "Next scan" preview.
    public static func isTaken(in folder: URL, rawTIFF: Bool, fileManager: FileManager = .default) -> (String) -> Bool {
        { name in
            let url = folder.appending(path: name)
            return fileManager.fileExists(atPath: url.path)
                || fileManager.fileExists(atPath: Recipe.fileURL(forImage: url).path)
                || (rawTIFF && fileManager.fileExists(atPath: url.deletingPathExtension().appendingPathExtension("tif").path))
        }
    }

    /// `renamex_np(RENAME_EXCL)`: 0, or the `errno` of the failure.
    public static let renameExclusive: @Sendable (String, String) -> Int32 = { from, to in
        renamex_np(from, to, UInt32(RENAME_EXCL)) == 0 ? 0 : errno
    }

    /// What a volume answers when it cannot rename without replacing.
    static let renameUnsupported: Set<Int32> = [ENOTSUP, EOPNOTSUPP, EINVAL, ENOSYS]

    /// Creates `path` only if it does not exist (O_CREAT | O_EXCL), writes
    /// `data` and flushes it; 0, or the `errno` of the failure. A file left
    /// half written is removed: it was created by this call with O_EXCL.
    static func createExclusive(_ path: String, with data: Data) -> Int32 {
        var descriptor: Int32
        repeat { descriptor = open(path, O_WRONLY | O_CREAT | O_EXCL, 0o644) } while descriptor < 0 && errno == EINTR
        guard descriptor >= 0 else { return errno }
        var failure: Int32 = 0
        data.withUnsafeBytes { buffer in
            var offset = 0
            while offset < buffer.count {
                let written = Darwin.write(descriptor, buffer.baseAddress! + offset, buffer.count - offset)
                if written < 0 {
                    if errno == EINTR { continue }
                    failure = errno
                    return
                }
                if written == 0 {
                    failure = EIO
                    return
                }
                offset += written
            }
        }
        if failure == 0, fsync(descriptor) != 0 { failure = errno }
        if close(descriptor) != 0, failure == 0 { failure = errno }
        if failure != 0 { unlink(path) }
        return failure
    }

    /// SHA-256 of a file, lowercase hex (to check a master against its recipe).
    public static func sha256(of url: URL) throws -> String {
        SHA256.hash(data: try Data(contentsOf: url)).map { String(format: "%02x", $0) }.joined()
    }
}
