// SPDX-License-Identifier: MIT
import Foundation
import X1Image

/// The IPTC-IIM fields FlexColor writes in a 3F (tag 33723; lot 4, step A):
/// FlexColor's Signature, Copyright and Caption. Read only.
public struct IPTCRecords: Sendable, Hashable {
    /// 2:80 By-line: FlexColor's Signature.
    public var byline: String?
    /// 2:116 Copyright notice.
    public var copyright: String?
    /// 2:120 Caption / abstract.
    public var caption: String?

    public init(byline: String? = nil, copyright: String? = nil, caption: String? = nil) {
        self.byline = byline
        self.copyright = copyright
        self.caption = caption
    }

    /// The IPTC tag of a TIFF.
    public static let tag: UInt16 = 33_723
    static let readLimit = 1_000_000

    /// Nothing is set.
    public var isEmpty: Bool { byline == nil && copyright == nil && caption == nil }

    /// The fields of `file`; nil without the tag.
    public static func read(_ file: TIFFFile) -> IPTCRecords? {
        guard let entry = file.entries[tag] else { return nil }
        let unit = entry.type == 4 ? 4 : 1  // FlexColor declares it as LONG; others as BYTE or UNDEFINED
        guard [1, 4, 7].contains(entry.type) else { return nil }
        let length = entry.count * unit
        let start = entry.valueOffset
        guard length > 0, length <= readLimit, start >= 0, start + length <= file.count else { return nil }
        return read(file.data.subdata(in: (file.data.startIndex + start)..<(file.data.startIndex + start + length)))
    }

    /// From IIM datasets: 0x1C, record, dataset, length (2 bytes), value.
    /// Extended lengths are not read (FlexColor does not write them); the
    /// parse stops at anything that is not a dataset (padding).
    static func read(_ data: Data) -> IPTCRecords {
        let bytes = [UInt8](data)
        var records = IPTCRecords()
        var utf8 = false
        var at = 0
        while at + 5 <= bytes.count, bytes[at] == 0x1C {
            let record = bytes[at + 1]
            let dataset = bytes[at + 2]
            let length = Int(bytes[at + 3]) << 8 | Int(bytes[at + 4])
            guard length & 0x8000 == 0, at + 5 + length <= bytes.count else { break }
            let value = Array(bytes[(at + 5)..<(at + 5 + length)])
            at += 5 + length
            // 1:90 coded character set: ESC % G is UTF-8.
            if record == 1, dataset == 90 { utf8 = value == [0x1B, 0x25, 0x47] }
            guard record == 2 else { continue }
            let text = decode(value, utf8: utf8)
            switch dataset {
            case 80: records.byline = text
            case 116: records.copyright = text
            case 120: records.caption = text
            default: break
            }
        }
        return records
    }

    /// The text of a value: UTF-8 when declared or when the bytes are valid
    /// UTF-8, Mac OS Roman otherwise (FlexColor ran on the Mac); nil when
    /// empty after trimming.
    static func decode(_ value: [UInt8], utf8: Bool) -> String? {
        let text: String?
        if let unicode = String(bytes: value, encoding: .utf8) {
            text = unicode
        } else {
            text = utf8 ? String(decoding: value, as: UTF8.self) : String(bytes: value, encoding: .macOSRoman)
        }
        let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters))
        return trimmed?.isEmpty == false ? trimmed : nil
    }
}
