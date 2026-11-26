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
    /// The image window sent to the scanner: first CCD pixel (offset 14),
    /// pixels per line (offset 22), binning (byte 49), and the lines received.
    public var windowFirstColumn: Int?
    public var windowWidth: Int?
    public var windowBinning: Int?
    public var lines: Int?
    /// The focus position sent in the scan's window (read on page 0x20 just
    /// before); nil when not recorded.
    public var focusPosition: Int?
    /// "0.2".
    public var appVersion: String
    public var date: Date
    /// Discovery mode: a synthetic image, never a scan.
    public var sample: Bool
    /// From the default metadata template, written once (user's decision of
    /// 2026-11-26); nil or empty: nothing written.
    public var creator: String?
    public var rights: String?

    public init(source: Source, resolution: Int, appVersion: String, date: Date, sample: Bool = false) {
        self.source = source
        self.resolution = resolution
        self.appVersion = appVersion
        self.date = date
        self.sample = sample
    }

    public var software: String { "X1 Scan \(appVersion)" }
}

/// The XMP packet of a master: XMP basic, Dublin Core (creator and rights
/// only when given) and X1 Scan's own namespace for the scan.
public enum XMPPacket {
    /// X1 Scan's namespace (a name, not a web page).
    public static let namespace = "http://ns.x1scanarm.org/x1scan/1.0/"

    public static func master(_ info: MasterInfo, timeZone: TimeZone = .current) -> Data {
        var properties: [String] = []
        func add(_ name: String, _ value: String?) {
            guard let value, !value.isEmpty else { return }
            properties.append("   <x1scan:\(name)>\(escaped(value))</x1scan:\(name)>")
        }
        add("Source", info.source.rawValue)
        add("Resolution", String(info.resolution))
        add("HolderFormat", info.holderFormat)
        add("HolderReference", info.holderReference)
        add("HolderCode", info.holderCode.map { $0.map(String.init).joined(separator: ",") })
        add("WindowFirstColumn", info.windowFirstColumn.map(String.init))
        add("WindowWidth", info.windowWidth.map(String.init))
        add("WindowBinning", info.windowBinning.map(String.init))
        add("Lines", info.lines.map(String.init))
        add("FocusPosition", info.focusPosition.map(String.init))
        add("AppVersion", info.appVersion)
        if info.sample { add("Sample", "True") }

        var dublinCore: [String] = []
        if let creator = info.creator?.trimmingCharacters(in: .whitespacesAndNewlines), !creator.isEmpty {
            dublinCore.append("   <dc:creator><rdf:Seq><rdf:li>\(escaped(creator))</rdf:li></rdf:Seq></dc:creator>")
        }
        if let rights = info.rights?.trimmingCharacters(in: .whitespacesAndNewlines), !rights.isEmpty {
            dublinCore.append(#"   <dc:rights><rdf:Alt><rdf:li xml:lang="x-default">"#
                              + "\(escaped(rights))</rdf:li></rdf:Alt></dc:rights>")
        }
        let date = isoDate(info.date, timeZone)
        let lines = [
            #"<?xpacket begin="﻿" id="W5M0MpCehiHzreSzNTczkc9d"?>"#,
            #"<x:xmpmeta xmlns:x="adobe:ns:meta/">"#,
            #" <rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">"#,
            #"  <rdf:Description rdf:about="""#,
            #"    xmlns:xmp="http://ns.adobe.com/xap/1.0/""#,
            #"    xmlns:dc="http://purl.org/dc/elements/1.1/""#,
            "    xmlns:x1scan=\"\(namespace)\"",
            "    xmp:CreatorTool=\"\(escaped(info.software))\"",
            "    xmp:CreateDate=\"\(date)\"",
            "    xmp:MetadataDate=\"\(date)\">",
        ] + dublinCore + properties + [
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
}

/// Writes a scan's master once (docs/decisions.md, "Master DNG"): a linear
/// DNG of the scanner's pixels, still a negative, never turned or cropped.
/// Written under a temporary name then renamed without replacing anything,
/// read back to compute its SHA-256, which goes into the recipe; then locked.
/// Never overwritten, never written again.
public enum MasterWriter {
    public static let fileExtension = "dng"

    /// `folder` must exist. The name follows `settings` (the template, with
    /// `.dng`); it counts as taken when the DNG, its recipe or (`rawTIFF`)
    /// its TIFF exists. `lock`: false only in tests.
    public static func write(_ image: RGB16Image, info: MasterInfo, recipe: Recipe, settings: ExportSettings,
                             folder: URL, sample: SampleMark? = nil, rawTIFF: Bool = false, lock: Bool = true,
                             timeZone: TimeZone = .current,
                             fileManager: FileManager = .default) throws(ExportError) -> MasterSave {
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: folder.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            throw .folderMissing(folder.path)
        }
        let dng = DNGWriter.data(for: image, metadata: DNGMetadata(
            software: info.software, date: info.date, timeZone: timeZone, resolution: info.resolution,
            xmp: XMPPacket.master(info, timeZone: timeZone),
            description: sample.map { _ in SampleMark.description }))
        let taken = { (name: String) -> Bool in
            let url = folder.appending(path: name)
            return fileManager.fileExists(atPath: url.path)
                || fileManager.fileExists(atPath: Recipe.fileURL(forImage: url).path)
                || (rawTIFF && fileManager.fileExists(atPath: url.deletingPathExtension().appendingPathExtension("tif").path))
        }
        // The DNG under a temporary name, then renamed only if the name is still free.
        let temporary = folder.appending(path: ".x1scan-\(UUID().uuidString).tmp")
        do {
            try dng.write(to: temporary, options: .withoutOverwriting)
        } catch {
            throw .write(error.localizedDescription)
        }
        var url: URL
        var refused: Set<String> = []
        while true {
            let name = ExportService.fileName(settings: settings, date: info.date, suffix: sample?.suffix ?? "",
                                              fileExtension: fileExtension) { taken($0) || refused.contains($0) }
            url = folder.appending(path: name)
            if renamex_np(temporary.path, url.path, UInt32(RENAME_EXCL)) == 0 { break }
            let code = errno
            guard code == EEXIST else {
                try? fileManager.removeItem(at: temporary)
                throw .write(String(cString: strerror(code)))
            }
            refused.insert(name)  // appeared in between: the next free name
        }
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
            throw .write(error.localizedDescription)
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
            throw .write(error.localizedDescription)
        }
        let locked = lock && (try? fileManager.setAttributes([.immutable: true], ofItemAtPath: url.path)) != nil
        var save = MasterSave(url: url, recipeURL: recipeURL, sha256: sha256, locked: locked)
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
                    throw .write(error.localizedDescription)
                }
                return tiffURL
            }
        }
        return save
    }

    /// SHA-256 of a file, lowercase hex (to check a master against its recipe).
    public static func sha256(of url: URL) throws -> String {
        SHA256.hash(data: try Data(contentsOf: url)).map { String(format: "%02x", $0) }.joined()
    }
}
