// SPDX-License-Identifier: MIT
import Foundation

/// A named set of IPTC fields (lot 2, step E; docs/decisions.md,
/// "Metadata"): applied to exports, author and copyright also written once
/// in the master (user's decision 4 of 2026-11-26).
public struct MetadataTemplate: Sendable, Hashable, Codable, Identifiable {
    public var id: String
    public var name: String
    /// dc:creator.
    public var creator: String = ""
    /// dc:rights.
    public var copyright: String = ""
    /// Iptc4xmpCore:CreatorContactInfo / CiEmailWork.
    public var contact: String = ""
    /// dc:subject, one keyword per item.
    public var keywords: [String] = []
    /// dc:description.
    public var caption: String = ""
    /// photoshop:Credit.
    public var credit: String = ""

    public init(id: String = UUID().uuidString, name: String) {
        self.id = id
        self.name = name
    }

    /// Nothing to write.
    public var isEmpty: Bool {
        [creator, copyright, contact, caption, credit].allSatisfy { $0.trimmed.isEmpty } && cleanKeywords.isEmpty
    }

    /// Keywords without blanks or duplicates, in their order.
    public var cleanKeywords: [String] {
        var seen: Set<String> = []
        return keywords.map(\.trimmed).filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    /// "a, b; c" → ["a", "b", "c"] (the keywords field).
    public static func keywords(from text: String) -> [String] {
        text.split(whereSeparator: { $0 == "," || $0 == ";" || $0 == "\n" }).map { String($0).trimmed }.filter { !$0.isEmpty }
    }

    /// The XMP properties of the fields that are not empty, as elements of an
    /// rdf:Description (namespaces dc, photoshop, Iptc4xmpCore).
    public var xmpElements: [String] {
        var lines: [String] = []
        let e = XMPPacket.escaped
        if !creator.trimmed.isEmpty {
            lines.append("   <dc:creator><rdf:Seq><rdf:li>\(e(creator.trimmed))</rdf:li></rdf:Seq></dc:creator>")
        }
        if !copyright.trimmed.isEmpty {
            lines.append(#"   <dc:rights><rdf:Alt><rdf:li xml:lang="x-default">"# + e(copyright.trimmed) + "</rdf:li></rdf:Alt></dc:rights>")
        }
        if !caption.trimmed.isEmpty {
            lines.append(#"   <dc:description><rdf:Alt><rdf:li xml:lang="x-default">"# + e(caption.trimmed) + "</rdf:li></rdf:Alt></dc:description>")
        }
        if !cleanKeywords.isEmpty {
            let items = cleanKeywords.map { "<rdf:li>\(e($0))</rdf:li>" }.joined()
            lines.append("   <dc:subject><rdf:Bag>\(items)</rdf:Bag></dc:subject>")
        }
        if !credit.trimmed.isEmpty {
            lines.append("   <photoshop:Credit>\(e(credit.trimmed))</photoshop:Credit>")
        }
        if !contact.trimmed.isEmpty {
            lines.append(#"   <Iptc4xmpCore:CreatorContactInfo rdf:parseType="Resource"><Iptc4xmpCore:CiEmailWork>"#
                         + e(contact.trimmed) + "</Iptc4xmpCore:CiEmailWork></Iptc4xmpCore:CreatorContactInfo>")
        }
        return lines
    }

    /// The (prefix, name) of each property this template writes when not empty.
    var writtenProperties: [(prefix: String, name: String)] {
        var list: [(String, String)] = []
        if !creator.trimmed.isEmpty { list.append(("dc", "creator")) }
        if !copyright.trimmed.isEmpty { list.append(("dc", "rights")) }
        if !caption.trimmed.isEmpty { list.append(("dc", "description")) }
        if !cleanKeywords.isEmpty { list.append(("dc", "subject")) }
        if !credit.trimmed.isEmpty { list.append(("photoshop", "Credit")) }
        if !contact.trimmed.isEmpty { list.append(("Iptc4xmpCore", "CreatorContactInfo")) }
        return list
    }
}

/// The templates and the default one, saved with the app's preferences.
public struct MetadataTemplates: Sendable, Hashable, Codable {
    public var templates: [MetadataTemplate] = []
    /// The template applied to exports and whose author and copyright go in
    /// the master; nil: none.
    public var defaultID: String?

    public init(templates: [MetadataTemplate] = [], defaultID: String? = nil) {
        self.templates = templates
        self.defaultID = defaultID
    }

    public var defaultTemplate: MetadataTemplate? {
        defaultID.flatMap { id in templates.first { $0.id == id } }
    }

    public func template(id: String?) -> MetadataTemplate? {
        id.flatMap { id in templates.first { $0.id == id } }
    }

    /// Adds a template named `name` and returns its id.
    @discardableResult
    public mutating func add(named name: String) -> String {
        let template = MetadataTemplate(name: name)
        templates.append(template)
        if defaultID == nil { defaultID = template.id }
        return template.id
    }

    public mutating func remove(id: String) {
        templates.removeAll { $0.id == id }
        if defaultID == id { defaultID = templates.first?.id }
    }
}

/// The namespaces of the IPTC properties, declared on an rdf:Description.
enum XMPNamespaces {
    static let all: [(prefix: String, uri: String)] = [
        ("xmp", "http://ns.adobe.com/xap/1.0/"),
        ("dc", "http://purl.org/dc/elements/1.1/"),
        ("photoshop", "http://ns.adobe.com/photoshop/1.0/"),
        ("Iptc4xmpCore", "http://iptc.org/std/Iptc4xmpCore/1.0/xmlns/"),
    ]
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
