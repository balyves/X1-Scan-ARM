// SPDX-License-Identifier: MIT
import Foundation

/// The brand of a film from its name (lot 4, step C; user's list of
/// 2026-12-06): Develop › Conversion › Preset sorts presets by brand, and
/// a preset's folder does not always say it ("Gold100 06-231" in a
/// collection folder is a Kodak film). Public film names only.
public enum FilmBrands {
    /// A name beginning with one of these words: that brand.
    static let prefixes: [(word: String, brand: String)] = [
        ("kodak", "KODAK"), ("fujifilm", "FUJI"), ("fujicolor", "FUJI"), ("fuji", "FUJI"),
        ("ilford", "ILFORD"), ("harman", "HARMAN"), ("cinestill", "CINESTILL"), ("lomography", "LOMOGRAPHY"),
        ("kentmere", "KENTMERE"), ("foma", "FOMA"), ("rollei", "ROLLEI"), ("agfa", "AGFA"),
        ("konica", "KONICA"), ("polaroid", "POLAROID"), ("imation", "IMATION"), ("mitsubishi", "MITSUBISHI"),
    ]

    /// Films known by their name alone: a word of the name (letters and
    /// digits, case and spaces aside) that is the key, or the key followed
    /// by digits ("Gold100"; not "Golden", not "Portrait").
    static let films: [(key: String, brand: String)] = [
        // Colour negatives.
        ("portra", "KODAK"), ("ektar", "KODAK"), ("gold", "KODAK"), ("ultramax", "KODAK"),
        ("colorplus", "KODAK"), ("proimage", "KODAK"), ("kodacolor", "KODAK"),
        ("pro160ns", "FUJI"), ("pro400h", "FUJI"), ("superia", "FUJI"), ("reala", "FUJI"),
        ("phoenix", "HARMAN"), ("cinestill", "CINESTILL"), ("lomography", "LOMOGRAPHY"),
        // Black and white negatives.
        ("hp5", "ILFORD"), ("fp4", "ILFORD"), ("delta", "ILFORD"), ("panf", "ILFORD"), ("xp2", "ILFORD"),
        ("kentmere", "KENTMERE"), ("trix", "KODAK"), ("tmax", "KODAK"), ("acros", "FUJI"),
        ("fomapan", "FOMA"), ("rpx", "ROLLEI"),
    ]

    /// Lower-case letters and digits only: "Tri-X 400" → "trix400".
    static func squeezed(_ text: String) -> String {
        String(text.lowercased().unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) && $0.isASCII }
            .map(Character.init))
    }

    /// The brand of the film `name`; nil when the name says none.
    public static func brand(of name: String) -> String? {
        let whole = squeezed(name)
        if let match = prefixes.first(where: { whole.hasPrefix($0.word) }) { return match.brand }
        // Each word, and each pair of words ("Pan F", "Pro Image", "T-Max").
        let words: [String] = name.split(whereSeparator: { $0 == " " || $0 == "_" }).map { squeezed(String($0)) }
        var pieces: [String] = words
        if words.count > 1 { pieces += (0..<(words.count - 1)).map { (i: Int) -> String in words[i] + words[i + 1] } }
        for piece in pieces {
            if let match = films.first(where: { (film: (key: String, brand: String)) -> Bool in
                guard piece.hasPrefix(film.key) else { return false }
                let rest = piece.dropFirst(film.key.count)
                return rest.isEmpty || rest.first?.isNumber == true
            }) { return match.brand }
        }
        return nil
    }

    /// A folder named after a known brand, whatever its case ("Kodak" →
    /// "KODAK"), so that one brand is one submenu; other folders as they are.
    public static func canonical(folder: String) -> String {
        let word = squeezed(folder)
        return prefixes.first { $0.word == word }?.brand ?? folder
    }
}
