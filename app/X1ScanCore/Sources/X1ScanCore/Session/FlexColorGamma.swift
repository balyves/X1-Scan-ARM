// SPDX-License-Identifier: MIT
import Foundation
import X1Image

/// The "Gamma" setting of a FlexColor 3F (lot 3b, step B3; user's decision
/// of 2026-11-30). A 3F's pixels are stored encoded with that gamma
/// (docs/hypotheses.md: a value v holds a transmission of about v^gamma);
/// X1 Scan undoes it when the file is opened, so that the conversion works
/// on linear transmissions, as on a master. Since lot 4 the whole settings
/// block is read (`FlexColorSettings`) and the encoding is the current
/// version's `Gamma` ÷ its midtone factor (`encodingGamma(in:settings:)`).
public enum FlexColorGamma {
    /// The private tag holding FlexColor's settings: an XML property list
    /// after a few bytes.
    static let settingsTag: UInt16 = 50_457
    /// Gammas taken as such; any other value is ignored (the file is then linear).
    public static let accepted: ClosedRange<Double> = 1...3
    /// The longest part of the tag read: the property list is at its start.
    static let readLimit = 400_000

    /// The gamma declared by the 3F `file`; nil without the setting, or
    /// outside `accepted`: the file is then taken as linear.
    public static func gamma(in file: TIFFFile) -> Double? {
        guard let entry = file.entries[settingsTag], entry.type == 1 || entry.type == 7, entry.count > 0 else { return nil }
        let start = entry.valueOffset
        let end = min(start + min(entry.count, readLimit), file.count)
        guard start >= 0, end > start else { return nil }
        return gamma(inSettings: file.data.subdata(in: (file.data.startIndex + start)..<(file.data.startIndex + end)))
    }

    /// The gamma the pixels of the 3F `file` are encoded with (lot 4,
    /// step B; docs/decisions.md, "Lot 4: FlexColor heritage"): the current
    /// version's `Gamma` ÷ its midtone factor (2.0 in every file of the
    /// user's archive) when `settings` has a current version; otherwise
    /// lot 3b's reading, the first `Gamma` of the tag. Nil outside
    /// `accepted`: the file is then taken as linear.
    public static func encodingGamma(in file: TIFFFile, settings: FlexColorSettingsBlock?) -> Double? {
        if let current = settings?.current {
            return current.encodingGamma.flatMap { $0.isFinite && accepted.contains($0) ? $0 : nil }
        }
        return gamma(in: file)
    }

    /// The first `<key>Gamma</key>` of the property list in `settings`,
    /// followed by a `<real>` or an `<integer>`.
    static func gamma(inSettings settings: Data) -> Double? {
        let key = Data("<key>Gamma</key>".utf8)
        guard let found = settings.range(of: key) else { return nil }
        let after = settings[found.upperBound..<min(found.upperBound + 80, settings.endIndex)]
        let text = String(decoding: after, as: UTF8.self)
        guard let open = text.range(of: #"^\s*<(real|integer)>"#, options: .regularExpression),
              let close = text.range(of: "</", range: open.upperBound..<text.endIndex) else { return nil }
        let number = text[open.upperBound..<close.lowerBound].trimmingCharacters(in: .whitespaces)
        guard let value = Double(number), value.isFinite, accepted.contains(value) else { return nil }
        return value
    }

    /// `samples` (16 bits) with `gamma` undone: v ↦ v^gamma, through a table.
    public static func linearized(_ samples: [UInt16], gamma: Double) -> [UInt16] {
        guard gamma != 1 else { return samples }
        let table: [UInt16] = (0...65_535).map { (v: Int) -> UInt16 in
            UInt16((pow(Double(v) / 65_535, gamma) * 65_535).rounded())
        }
        // Unsafe buffers: a 60 Mpx file holds 180 million samples, and a plain map is
        // slow in a debug build (lot 3a: a loop per sample took 105 s for 35 Mpx).
        var out = [UInt16](repeating: 0, count: samples.count)
        table.withUnsafeBufferPointer { t in
            samples.withUnsafeBufferPointer { s in
                out.withUnsafeMutableBufferPointer { o in
                    for i in 0..<s.count { o[i] = t[Int(s[i])] }
                }
            }
        }
        return out
    }
}
