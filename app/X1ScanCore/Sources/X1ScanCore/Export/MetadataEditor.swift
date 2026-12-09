// SPDX-License-Identifier: MIT
import Foundation
import X1Image

/// Writes a metadata template into files already saved (lot 2, step E;
/// docs/decisions.md, "Metadata"), never their pixels:
/// - an export (TIFF or DNG) whose first IFD has an XMP packet (tag 700):
///   the merged packet is appended at the end of a copy, the entry points
///   to it, and the copy replaces the file; every other byte is unchanged;
/// - a master (locked, or named as master by the recipe beside it), a
///   Hasselblad .fff / .3f (read only: never written), or a TIFF without an
///   XMP packet: a sidecar `<name>.xmp`, created or merged.
public enum MetadataEditor {
    public enum Outcome: Sendable, Hashable {
        /// The XMP inside the file was updated.
        case embedded
        /// A sidecar `.xmp` was written next to the file.
        case sidecar(URL)
        /// Not a file this editor handles.
        case skipped
        case failed(Failure)
    }

    /// Why a file could not be edited (the app says it in its language).
    public enum Failure: Sendable, Hashable {
        /// The file's XMP packet could not be read as XML.
        case unreadableMetadata
        /// macOS refused to read or write; its reason (not translated by the app).
        case file(String)
    }

    static func failure(_ error: any Error) -> Failure {
        error is XMPMerge.MergeError || error is TIFFXMP.PatchError || (error as NSError).domain == XMLParser.errorDomain
            ? .unreadableMetadata : .file(error.localizedDescription)
    }

    /// Extensions of the files a folder brings in.
    public static let handledExtensions: Set<String> = ["tif", "tiff", "dng", "fff", "3f"]
    /// Read only: only a sidecar, never a write into the file.
    public static let readOnlyExtensions: Set<String> = ["fff", "3f"]

    /// The files of `urls` (files as given, folders listed without going
    /// into sub-folders) this editor handles, sorted by name.
    public static func files(in urls: [URL], fileManager: FileManager = .default) -> [URL] {
        var result: [URL] = []
        for url in urls {
            var isDirectory: ObjCBool = false
            guard fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory) else { continue }
            if isDirectory.boolValue {
                let names = (try? fileManager.contentsOfDirectory(atPath: url.path)) ?? []
                result += names.filter { !$0.hasPrefix(".") }.map { url.appending(path: $0) }
                    .filter { handledExtensions.contains($0.pathExtension.lowercased()) }
            } else if handledExtensions.contains(url.pathExtension.lowercased()) {
                result.append(url)
            }
        }
        return result.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    /// Applies `template` to `url`.
    /// `clearing` (lot 3a+, the Metadata tool): properties removed as well,
    /// fields emptied by the user.
    /// `blanking` (lot 2c): X1 Scan's film properties written empty in a
    /// sidecar, so that a value the file itself holds reads as emptied.
    public static func apply(_ template: MetadataTemplate, to url: URL, date: Date = Date(),
                             clearing: [(prefix: String, name: String)] = [], blanking: [String] = [],
                             fileManager: FileManager = .default) -> Outcome {
        let ext = url.pathExtension.lowercased()
        guard handledExtensions.contains(ext) else { return .skipped }
        if readOnlyExtensions.contains(ext) || isProtected(url, fileManager: fileManager) {
            return writeSidecar(template, for: url, date: date, clearing: clearing, blanking: blanking, fileManager: fileManager)
        }
        do {
            let data = try Data(contentsOf: url)
            guard let packet = TIFFXMP.packet(in: data), !isMasterPacket(packet) else {
                return writeSidecar(template, for: url, date: date, clearing: clearing, blanking: blanking, fileManager: fileManager)
            }
            let merged = try XMPMerge.apply(template, to: packet, date: date, clearing: clearing)
            let patched = try TIFFXMP.replacingPacket(in: data, with: merged)
            // A copy beside it, then swapped in: the file is never left half written.
            let temporary = url.deletingLastPathComponent().appending(path: ".x1scan-\(UUID().uuidString).tmp")
            try patched.write(to: temporary, options: .withoutOverwriting)
            do {
                _ = try fileManager.replaceItemAt(url, withItemAt: temporary)
            } catch {
                try? fileManager.removeItem(at: temporary)
                throw error
            }
            return .embedded
        } catch {
            return .failed(failure(error))
        }
    }

    /// A master's own packet, even unlocked and away from its recipe: X1
    /// Scan's scan fields without an export's TIFF orientation (a DNG export
    /// always writes one; a TIFF export has no x1scan field).
    static func isMasterPacket(_ packet: Data) -> Bool {
        let text = String(decoding: packet, as: UTF8.self)
        return text.contains("<x1scan:Source>") && !text.contains("<tiff:Orientation>")
    }

    /// A master: locked, or named as the master by the recipe beside it.
    static func isProtected(_ url: URL, fileManager: FileManager) -> Bool {
        if (try? fileManager.attributesOfItem(atPath: url.path)[.immutable] as? Bool) == true { return true }
        guard let data = try? Data(contentsOf: Recipe.fileURL(forImage: url)),
              let recipe = try? Recipe.decode(from: data) else { return false }
        return recipe.master?.file == url.lastPathComponent
    }

    /// `<name>.xmp` beside `url` (Adobe's sidecar name), merged if it exists.
    /// A TIFF beside a master DNG of the same name (the raw TIFF of a scan)
    /// gets `<name>.tif.xmp` instead: `<name>.xmp` is the master's (user's
    /// decision of 2026-11-28, option a). Not Adobe's convention: no other
    /// software is expected to read it. Any other file (a .fff beside a DNG
    /// made by another application, a TIFF alone) keeps `<name>.xmp`.
    public static func sidecarURL(for url: URL, fileManager: FileManager = .default) -> URL {
        let stem = url.deletingPathExtension()
        if ["tif", "tiff"].contains(url.pathExtension.lowercased()),
           let master = ["dng", "DNG"].lazy.map({ stem.appendingPathExtension($0) })
               .first(where: { fileManager.fileExists(atPath: $0.path) }),
           takesSidecar(master, fileManager: fileManager) {
            return url.appendingPathExtension("xmp")
        }
        return stem.appendingPathExtension("xmp")
    }

    /// A DNG that gets a sidecar rather than an edit inside: a master.
    static func takesSidecar(_ dng: URL, fileManager: FileManager) -> Bool {
        if isProtected(dng, fileManager: fileManager) { return true }
        guard let data = try? Data(contentsOf: dng), let packet = TIFFXMP.packet(in: data) else { return true }
        return isMasterPacket(packet)
    }

    static func writeSidecar(_ template: MetadataTemplate, for url: URL, date: Date,
                             clearing: [(prefix: String, name: String)] = [], blanking: [String] = [],
                             fileManager: FileManager) -> Outcome {
        let sidecar = sidecarURL(for: url, fileManager: fileManager)
        do {
            let existing = fileManager.fileExists(atPath: sidecar.path) ? try Data(contentsOf: sidecar) : nil
            let merged = try XMPMerge.apply(template, to: existing, date: date, clearing: clearing, blanking: blanking)
            try merged.write(to: sidecar, options: .atomic)
            return .sidecar(sidecar)
        } catch {
            return .failed(failure(error))
        }
    }
}

/// Merges a template into an XMP packet: the template's non-empty
/// properties replace those of the packet, everything else is kept.
public enum XMPMerge {
    public enum MergeError: Error { case noDescription }

    /// `packet` nil: a new packet with the template only.
    /// `keywordRoot`: the root of the film keyword (lot 2c), in the interface's language.
    public static func apply(_ template: MetadataTemplate, to packet: Data?, date: Date,
                             clearing: [(prefix: String, name: String)] = [], blanking: [String] = [],
                             keywordRoot: String = FilmFields.keywordRoot()) throws -> Data {
        let source = packet ?? Data(XMPPacket.empty(date: date).utf8)
        let document = try XMLDocument(data: source, options: [.nodePreserveWhitespace])
        let rdf = "http://www.w3.org/1999/02/22-rdf-syntax-ns#"
        guard let description = try document.nodes(forXPath: "//*[local-name()='Description']").first as? XMLElement,
              description.uri == rdf else { throw MergeError.noDescription }
        // The film fields' namespaces only when film fields are written or removed.
        let filmPrefixes = Set(XMPNamespaces.film.map(\.prefix))
        let touchesFilm = !template.film.isEmpty || !blanking.isEmpty || clearing.contains { filmPrefixes.contains($0.prefix) }
        for (prefix, uri) in XMPNamespaces.all + (touchesFilm ? XMPNamespaces.film : [])
        where description.namespace(forPrefix: prefix) == nil {
            description.addNamespace(XMLNode.namespace(withName: prefix, stringValue: uri) as! XMLNode)
        }
        let uris = Dictionary(XMPNamespaces.merged.map { ($0.prefix, $0.uri) }, uniquingKeysWith: { first, _ in first })
        let own = XMPPacket.namespace
        // The scanner's make, model and holder set aside before the camera or lens replace them (lot 2c).
        var keptAside: [String] = []
        for entry in FilmFields.setAside where entry.camera ? template.film.hasCamera : template.film.hasLens {
            guard let uri = uris[entry.standard.prefix], value(of: entry.own, uri: own, in: description) == nil,
                  let old = value(of: entry.standard.name, uri: uri, in: description) else { continue }
            keptAside.append("   <x1scan:\(entry.own)>\(XMPPacket.escaped(old))</x1scan:\(entry.own)>")
        }
        // The hierarchical keywords kept: all but the film keyword X1 Scan wrote
        // before, rebuilt from the film the packet names (in either language).
        var previousFilm = FilmFields()
        previousFilm.brand = value(of: "FilmBrand", uri: own, in: description) ?? ""
        previousFilm.stock = value(of: "FilmStock", uri: own, in: description) ?? ""
        let previousKeywords: Set<String> = Set(FilmFields.keywordRoots.compactMap { previousFilm.hierarchicalKeyword(root: $0) })
        let otherKeywords = items(of: "hierarchicalSubject", uri: uris["lr"]!, in: description).filter { !previousKeywords.contains($0) }
        let filmKeyword = template.film.hierarchicalKeyword(root: keywordRoot)
        let rewritesKeywords = filmKeyword != nil || clearing.contains { $0.prefix == "x1scan" && ["FilmBrand", "FilmStock"].contains($0.name) }
        // dc:subject (lot 2c): the user's keywords (the template's when it gives
        // some, emptied when the user emptied them, otherwise the packet's own
        // without the former film keyword's levels), then the film's levels.
        // Only the levels of a film keyword the packet really holds (a user's own
        // "Film" or "FUJI" keyword stays otherwise).
        let hierarchical: Set<String> = Set(items(of: "hierarchicalSubject", uri: uris["lr"]!, in: description))
        let previousLevels: Set<String> = Set(FilmFields.keywordRoots.flatMap { (root: String) -> [String] in
            guard let keyword = previousFilm.hierarchicalKeyword(root: root), hierarchical.contains(keyword) else { return [] }
            return previousFilm.keywordLevels(root: root)
        })
        let clearsKeywords = clearing.contains { $0.prefix == "dc" && $0.name == "subject" }
        let userKeywords: [String] = !template.cleanKeywords.isEmpty ? template.cleanKeywords
            : clearsKeywords ? []
            : items(of: "subject", uri: uris["dc"]!, in: description).filter { !previousLevels.contains($0) }
        let rewritesSubject = !template.cleanKeywords.isEmpty || clearsKeywords || rewritesKeywords
        var subjectSeen: Set<String> = []
        let subject: [String] = (userKeywords + template.film.keywordLevels(root: keywordRoot)).filter { subjectSeen.insert($0).inserted }
        // Remove what the template replaces, as element or attribute.
        let keywordProperty: [(prefix: String, name: String)] = (rewritesKeywords ? [("lr", "hierarchicalSubject")] : [])
            + (rewritesSubject ? [("dc", "subject")] : [])
        let blanked: [(prefix: String, name: String)] = blanking.map { ("x1scan", $0) }
        for (prefix, name) in template.writtenProperties + clearing + keywordProperty + blanked {
            guard let uri = uris[prefix] else { continue }
            remove(name, uri: uri, from: description)
        }
        // A camera or lens emptied by the user (its property among `clearing`):
        // the scanner's values come back; any other edit leaves them aside.
        var restored: [String] = []
        for entry in FilmFields.setAside where !(entry.camera ? template.film.hasCamera : template.film.hasLens)
            && clearing.contains(where: { $0.prefix == entry.standard.prefix && $0.name == entry.standard.name }) {
            guard let uri = uris[entry.standard.prefix], value(of: entry.standard.name, uri: uri, in: description) == nil,
                  let old = value(of: entry.own, uri: own, in: description) else { continue }
            remove(entry.own, uri: own, from: description)
            let name = "\(entry.standard.prefix):\(entry.standard.name)"
            restored.append("   <\(name)>\(XMPPacket.escaped(old))</\(name)>")
            if !entry.camera, value(of: "LensModel", uri: uris["exifEX"]!, in: description) == nil {
                restored.append("   <exifEX:LensModel>\(XMPPacket.escaped(old))</exifEX:LensModel>")
            }
        }
        var keywordLines: [String] = []
        if rewritesKeywords {
            let all = otherKeywords + (filmKeyword.map { [$0] } ?? [])
            if !all.isEmpty {
                let lis = all.map { "<rdf:li>\(XMPPacket.escaped($0))</rdf:li>" }.joined()
                keywordLines.append("   <lr:hierarchicalSubject><rdf:Bag>\(lis)</rdf:Bag></lr:hierarchicalSubject>")
            }
        }
        // The new elements, parsed inside a wrapper that declares the namespaces.
        let declarations = (XMPNamespaces.merged + [("rdf", rdf)]).map { #"xmlns:\#($0.0)="\#($0.1)""# }.joined(separator: " ")
        // A film field emptied that the file itself still holds: written empty.
        let blanks: [String] = blanking.filter { name in !template.film.ownProperties.contains { $0.name == name } }
            .map { "   <x1scan:\($0)></x1scan:\($0)>" }
        let elements = template.xmpElements(subject: rewritesSubject ? subject : []) + keywordLines + keptAside + restored + blanks
        let fragment = "<wrapper \(declarations)>" + elements.joined() + "</wrapper>"
        let wrapper = try XMLDocument(xmlString: fragment, options: []).rootElement()
        for child in wrapper?.children ?? [] {
            child.detach()
            description.addChild(child)
        }
        if let modify = description.attribute(forName: "xmp:MetadataDate") {
            modify.stringValue = XMPPacket.isoDate(date, .current)
        } else {
            description.addAttribute(XMLNode.attribute(withName: "xmp:MetadataDate", uri: uris["xmp"]!,
                                                       stringValue: XMPPacket.isoDate(date, .current)) as! XMLNode)
        }
        // The packet in its usual form: the xpacket wrapper first, no XML
        // declaration. `XMLDocument.xmlData` put `<?xml version="1.0"?>` before
        // the wrapper; the user's application then lost the device fields (make,
        // model, lens, owner) after a Save (user's tests of 2026-11-29, lot 3a+):
        // that this declaration was the cause is a [hypothesis]
        // (docs/hypotheses.md). Everything else of the packet is kept as it was.
        guard let root = document.rootElement() else { throw MergeError.noDescription }
        let body = root.xmlString(options: [.nodePreserveWhitespace])
        let packet = #"<?xpacket begin="\#u{FEFF}" id="W5M0MpCehiHzreSzNTczkc9d"?>"# + "\n" + body + "\n" + #"<?xpacket end="w"?>"#
        return Data(packet.utf8)
    }

    /// A property of `description` (element or attribute), its text; nil when absent or empty.
    static func value(of name: String, uri: String, in description: XMLElement) -> String? {
        for child in description.children ?? [] {
            if let element = child as? XMLElement, element.localName == name, element.uri == uri,
               let text = element.stringValue?.trimmed, !text.isEmpty { return text }
        }
        for attribute in description.attributes ?? [] where attribute.localName == name && attribute.uri == uri {
            if let text = attribute.stringValue?.trimmed, !text.isEmpty { return text }
        }
        return nil
    }

    /// The items of a list property (rdf:li) of `description`.
    static func items(of name: String, uri: String, in description: XMLElement) -> [String] {
        var out: [String] = []
        for child in description.children ?? [] {
            guard let element = child as? XMLElement, element.localName == name, element.uri == uri else { continue }
            let lis = (try? element.nodes(forXPath: ".//*[local-name()='li']")) ?? []
            out += lis.compactMap { $0.stringValue?.trimmed }.filter { !$0.isEmpty }
        }
        return out
    }

    static func remove(_ name: String, uri: String, from description: XMLElement) {
        for child in description.children ?? [] {
            if let element = child as? XMLElement, element.localName == name, element.uri == uri { element.detach() }
        }
        for attribute in description.attributes ?? [] where attribute.localName == name && attribute.uri == uri {
            description.removeAttribute(forName: attribute.name ?? "")
        }
    }
}

/// The XMP packet (tag 700) of the first IFD of a classic TIFF or DNG.
public enum TIFFXMP {
    public enum PatchError: Error { case notTIFF, noPacket, tooLarge }

    struct Entry { var position: Int; var type: UInt16; var count: Int; var offset: Int; var bigEndian: Bool }

    static func entry(in data: Data) -> Entry? {
        let bytes = [UInt8](data.prefix(16))
        guard bytes.count >= 8 else { return nil }
        let big: Bool
        switch (bytes[0], bytes[1]) {
        case (0x49, 0x49): big = false
        case (0x4D, 0x4D): big = true
        default: return nil
        }
        func u16(_ o: Int) -> Int {
            guard o + 2 <= data.count else { return 0 }
            let a = Int(data[data.startIndex + o]), b = Int(data[data.startIndex + o + 1])
            return big ? a << 8 | b : b << 8 | a
        }
        func u32(_ o: Int) -> Int { big ? u16(o) << 16 | u16(o + 2) : u16(o + 2) << 16 | u16(o) }
        guard u16(2) == 42 else { return nil }
        let ifd = u32(4)
        let count = u16(ifd)
        guard ifd > 0, ifd + 2 + count * 12 <= data.count else { return nil }
        for i in 0..<count {
            let at = ifd + 2 + 12 * i
            guard u16(at) == 700 else { continue }
            let type = UInt16(u16(at + 2)), n = u32(at + 4)
            guard type == 1 || type == 7 else { return nil }
            let offset = n <= 4 ? at + 8 : u32(at + 8)
            guard offset + n <= data.count else { return nil }
            return Entry(position: at, type: type, count: n, offset: offset, bigEndian: big)
        }
        return nil
    }

    /// The packet, nil without one.
    public static func packet(in data: Data) -> Data? {
        guard let e = entry(in: data) else { return nil }
        return data.subdata(in: (data.startIndex + e.offset)..<(data.startIndex + e.offset + e.count))
    }

    /// `data` with `packet` appended (at an even offset) and the tag 700
    /// entry pointing to it. Every other byte is unchanged.
    public static func replacingPacket(in data: Data, with packet: Data) throws -> Data {
        guard let e = entry(in: data) else { throw PatchError.noPacket }
        var out = data
        if out.count % 2 == 1 { out.append(0) }
        let offset = out.count
        guard offset + packet.count <= Int(UInt32.max), packet.count > 4 else { throw PatchError.tooLarge }
        out.append(packet)
        func put32(_ value: Int, at position: Int) {
            let v = UInt32(value)
            let bytes: [UInt8] = e.bigEndian
                ? [UInt8(v >> 24 & 0xFF), UInt8(v >> 16 & 0xFF), UInt8(v >> 8 & 0xFF), UInt8(v & 0xFF)]
                : [UInt8(v & 0xFF), UInt8(v >> 8 & 0xFF), UInt8(v >> 16 & 0xFF), UInt8(v >> 24 & 0xFF)]
            out.replaceSubrange((out.startIndex + position)..<(out.startIndex + position + 4), with: bytes)
        }
        put32(packet.count, at: e.position + 4)
        put32(offset, at: e.position + 8)
        return out
    }
}

extension XMPPacket {
    /// The packet of a TIFF export: the creating software and date, the
    /// scan's device fields as in the master (`device`: make, model, the
    /// holder as the lens, the scanner's owner; user's tests of 2026-11-28),
    /// and the template's fields. Always written, so that its metadata can be
    /// edited later inside the file (`MetadataEditor`). Never X1 Scan's own
    /// scan fields: a packet with them is a master's (`isMasterPacket`);
    /// `filmStock` only (x1scan:FilmStock, lot 4).
    public static func export(software: String, date: Date, template: MetadataTemplate?,
                              device: MasterInfo? = nil, filmStock: String? = nil) -> Data {
        var attributes = "    xmp:CreatorTool=\"\(escaped(software))\"\n    xmp:CreateDate=\"\(isoDate(date, .current))\"\n"
        // The film stock (lot 4, step C) in X1 Scan's namespace; never x1scan:Source,
        // which marks a master's packet (`isMasterPacket`).
        if let stock = filmStock?.trimmingCharacters(in: .whitespacesAndNewlines), !stock.isEmpty {
            attributes += "    xmlns:x1scan=\"\(namespace)\"\n    x1scan:FilmStock=\"\(escaped(stock))\"\n"
        }
        if let device {
            attributes += deviceNamespaces.map { "    xmlns:\($0.prefix)=\"\($0.uri)\"\n" }.joined()
            for (name, value) in deviceFields(device) { attributes += "    \(name)=\"\(escaped(value))\"\n" }
        }
        let base = empty(date: date).replacingOccurrences(of: "    xmp:MetadataDate=", with: attributes + "    xmp:MetadataDate=")
        guard let template, !template.isEmpty,
              let merged = try? XMPMerge.apply(template, to: Data(base.utf8), date: date) else { return Data(base.utf8) }
        return merged
    }

    static let deviceNamespaces: [(prefix: String, uri: String)] = [
        ("tiff", "http://ns.adobe.com/tiff/1.0/"),
        ("aux", "http://ns.adobe.com/exif/1.0/aux/"),
        ("exifEX", "http://cipa.jp/exif/1.0/"),
    ]

    /// Make and model as in the master's IFD 0, the holder as the lens and
    /// the owner as in its XMP; empty values are left out.
    static func deviceFields(_ info: MasterInfo) -> [(name: String, value: String)] {
        var fields: [(name: String, value: String)] = [("tiff:Make", DNGMetadata.make), ("tiff:Model", DNGMetadata.model)]
        if let lens = info.lens, !lens.isEmpty {
            fields += [("aux:Lens", lens), ("exifEX:LensModel", lens)]
        }
        if let owner = info.owner?.trimmingCharacters(in: .whitespacesAndNewlines), !owner.isEmpty {
            fields.append(("aux:OwnerName", owner))
        }
        return fields
    }

    /// A packet with an empty description, for a new sidecar.
    static func empty(date: Date) -> String {
        let namespaces = XMPNamespaces.all.map { "    xmlns:\($0.prefix)=\"\($0.uri)\"" }.joined(separator: "\n")
        return [
            #"<?xpacket begin="﻿" id="W5M0MpCehiHzreSzNTczkc9d"?>"#,
            #"<x:xmpmeta xmlns:x="adobe:ns:meta/">"#,
            #" <rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">"#,
            #"  <rdf:Description rdf:about="""#,
            namespaces + "\n    xmp:MetadataDate=\"\(isoDate(date, .current))\">",
            "  </rdf:Description>",
            " </rdf:RDF>",
            "</x:xmpmeta>",
            #"<?xpacket end="w"?>"#,
        ].joined(separator: "\n")
    }
}
