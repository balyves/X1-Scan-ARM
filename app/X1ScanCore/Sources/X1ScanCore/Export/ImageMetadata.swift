// SPDX-License-Identifier: MIT
import Foundation
import X1Image

/// The IPTC fields of the image shown (lot 3a+, the Metadata tool): read from
/// its file and its sidecar `.xmp`, edited, then written as lot 2 does
/// (`MetadataEditor`): inside an export that has XMP, in a sidecar `.xmp`
/// for a master or a 3F; a master is never rewritten.
public enum ImageMetadata {
    /// The fields of `url`: those of its file's own XMP, then those of its
    /// sidecar `.xmp`, which take precedence where they are filled.
    public static func read(_ url: URL, fileManager: FileManager = .default) -> MetadataTemplate {
        var fields = MetadataTemplate(id: "image", name: "")
        if let data = try? Data(contentsOf: url, options: .mappedIfSafe), let packet = TIFFXMP.packet(in: data) {
            fields = merged(fields, with: XMPFields.read(packet))
        }
        let sidecar = MetadataEditor.sidecarURL(for: url, fileManager: fileManager)
        if let packet = try? Data(contentsOf: sidecar) {
            fields = merged(fields, with: XMPFields.read(packet))
            // Film fields written empty in the sidecar: emptied, whatever the file holds
            // (lot 2c); only while the file still takes a sidecar: once it is edited
            // inside again (unlocked), what is typed there counts.
            if writesSidecar(url, fileManager: fileManager) {
                fields.film = fields.film.clearing(XMPFields.blankFilmProperties(packet))
            }
        }
        return fields
    }

    /// X1 Scan's film properties emptied in `fields` that the file itself
    /// (not its sidecar) still holds: written empty in the sidecar.
    static func blanking(_ fields: MetadataTemplate, previous: MetadataTemplate, file url: URL) -> [String] {
        guard writesSidecar(url), let data = try? Data(contentsOf: url, options: .mappedIfSafe),
              let packet = TIFFXMP.packet(in: data) else { return [] }
        let inside = Set(XMPFields.read(packet).film.ownProperties.map(\.name))
        let now = Set(fields.film.ownProperties.map(\.name))
        return previous.film.ownProperties.map(\.name).filter { inside.contains($0) && !now.contains($0) }
    }

    /// Where `save` writes for `url`: inside the file, or its sidecar.
    public static func writesSidecar(_ url: URL, fileManager: FileManager = .default) -> Bool {
        let ext = url.pathExtension.lowercased()
        if MetadataEditor.readOnlyExtensions.contains(ext) || MetadataEditor.isProtected(url, fileManager: fileManager) {
            return true
        }
        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe), let packet = TIFFXMP.packet(in: data) else {
            return true
        }
        return MetadataEditor.isMasterPacket(packet)
    }

    /// Writes for `url` the fields changed since `previous` (the others are
    /// left as they are, with their own structure); a field filled before and
    /// emptied now is removed from what is written.
    public static func save(_ fields: MetadataTemplate, previous: MetadataTemplate, to url: URL, date: Date = Date(),
                            fileManager: FileManager = .default) -> MetadataEditor.Outcome {
        var changed = MetadataTemplate(id: "image", name: "")
        if fields.creator.trimmed != previous.creator.trimmed { changed.creator = fields.creator }
        if fields.copyright.trimmed != previous.copyright.trimmed { changed.copyright = fields.copyright }
        if fields.contact.trimmed != previous.contact.trimmed { changed.contact = fields.contact }
        if fields.cleanKeywords != previous.cleanKeywords { changed.keywords = fields.keywords }
        if fields.caption.trimmed != previous.caption.trimmed { changed.caption = fields.caption }
        if fields.credit.trimmed != previous.credit.trimmed { changed.credit = fields.credit }
        if fields.film != previous.film { changed.film = fields.film }
        let cleared = previous.writtenProperties.filter { written in
            !fields.writtenProperties.contains { $0.prefix == written.prefix && $0.name == written.name }
        }
        let blanks = blanking(fields, previous: previous, file: url)
        return MetadataEditor.apply(changed, to: url, date: date, clearing: cleared, blanking: blanks, fileManager: fileManager)
    }

    /// Fields emptied in `fields` that the file itself still holds (a
    /// master's fields, written at the scan from the default template):
    /// removed from the sidecar only, they show again.
    public static func keptInFile(_ fields: MetadataTemplate, file url: URL) -> Bool {
        guard writesSidecar(url), let data = try? Data(contentsOf: url, options: .mappedIfSafe),
              let packet = TIFFXMP.packet(in: data) else { return false }
        let inside = XMPFields.read(packet)
        let pairs: [(String, String)] = [(fields.creator, inside.creator), (fields.copyright, inside.copyright),
                                         (fields.contact, inside.contact), (fields.caption, inside.caption),
                                         (fields.credit, inside.credit)]
        return pairs.contains { $0.0.trimmed.isEmpty && !$0.1.trimmed.isEmpty }
            || (fields.cleanKeywords.isEmpty && !inside.cleanKeywords.isEmpty)
    }

    /// `base` with the filled fields of `other` over it.
    static func merged(_ base: MetadataTemplate, with other: MetadataTemplate) -> MetadataTemplate {
        var out = base
        if !other.creator.trimmed.isEmpty { out.creator = other.creator }
        if !other.copyright.trimmed.isEmpty { out.copyright = other.copyright }
        if !other.contact.trimmed.isEmpty { out.contact = other.contact }
        if !other.cleanKeywords.isEmpty { out.keywords = other.keywords }
        if !other.caption.trimmed.isEmpty { out.caption = other.caption }
        if !other.credit.trimmed.isEmpty { out.credit = other.credit }
        out.film = base.film.merged(with: other.film)
        return out
    }

    /// `fields` with the filled fields of `template` over them (Fill from template).
    public static func filling(_ fields: MetadataTemplate, from template: MetadataTemplate) -> MetadataTemplate {
        merged(fields, with: template)
    }
}

/// Reads the IPTC fields X1 Scan writes (`MetadataTemplate.xmpElements`) from
/// an XMP packet, as elements or as attributes of rdf:Description.
public enum XMPFields {
    public static func read(_ packet: Data) -> MetadataTemplate {
        var fields = MetadataTemplate(id: "image", name: "")
        guard let document = try? XMLDocument(data: packet, options: []) else { return fields }
        func items(_ name: String, _ uri: String) -> [String] {
            let path = "//*[local-name()='\(name)']"
            guard let nodes = try? document.nodes(forXPath: path) else { return [] }
            var out: [String] = []
            for case let element as XMLElement in nodes where element.uri == uri {
                let lis = (try? element.nodes(forXPath: ".//*[local-name()='li']")) ?? []
                if lis.isEmpty {
                    out.append(element.stringValue ?? "")
                } else {
                    out += lis.compactMap(\.stringValue)
                }
            }
            if out.isEmpty, let descriptions = try? document.nodes(forXPath: "//*[local-name()='Description']") {
                for case let description as XMLElement in descriptions {
                    for attribute in description.attributes ?? [] where attribute.localName == name && attribute.uri == uri {
                        out.append(attribute.stringValue ?? "")
                    }
                }
            }
            return out.map(\.trimmed).filter { !$0.isEmpty }
        }
        let uris = Dictionary(XMPNamespaces.merged.map { ($0.prefix, $0.uri) }, uniquingKeysWith: { first, _ in first })
        let dc = uris["dc"]!, photoshop = uris["photoshop"]!, iptc = uris["Iptc4xmpCore"]!
        fields.creator = items("creator", dc).joined(separator: ", ")
        fields.copyright = items("rights", dc).first ?? ""
        fields.caption = items("description", dc).first ?? ""
        fields.keywords = items("subject", dc)
        fields.credit = items("Credit", photoshop).first ?? ""
        fields.contact = items("CiEmailWork", iptc).first ?? ""
        fields.film = FilmFields.read { items($0, XMPPacket.namespace).first }
        // The film keyword's levels X1 Scan put in dc:subject (lot 2c) are not
        // the user's keywords: left out when the packet holds that film keyword.
        let hierarchical = Set(items("hierarchicalSubject", uris["lr"]!))
        for root in FilmFields.keywordRoots {
            if let keyword = fields.film.hierarchicalKeyword(root: root), hierarchical.contains(keyword) {
                let levels = Set(fields.film.keywordLevels(root: root))
                fields.keywords = fields.keywords.filter { !levels.contains($0) }
            }
        }
        return fields
    }

    /// X1 Scan's film properties present but empty in `packet` (a sidecar's
    /// mark for a field emptied that the file still holds; lot 2c).
    static func blankFilmProperties(_ packet: Data) -> Set<String> {
        guard let document = try? XMLDocument(data: packet, options: []),
              let description = (try? document.nodes(forXPath: "//*[local-name()='Description']"))?.first as? XMLElement
        else { return [] }
        var names: Set<String> = []
        for child in description.children ?? [] {
            guard let element = child as? XMLElement, element.uri == XMPPacket.namespace, let name = element.localName,
                  FilmFields.ownNames.contains(name), (element.stringValue ?? "").trimmed.isEmpty else { continue }
            names.insert(name)
        }
        // Another application may write an empty simple property as an attribute.
        for attribute in description.attributes ?? [] {
            guard attribute.uri == XMPPacket.namespace, let name = attribute.localName,
                  FilmFields.ownNames.contains(name), (attribute.stringValue ?? "").trimmed.isEmpty else { continue }
            names.insert(name)
        }
        return names
    }
}
