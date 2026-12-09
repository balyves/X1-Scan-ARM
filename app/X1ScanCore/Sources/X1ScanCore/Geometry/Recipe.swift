// SPDX-License-Identifier: MIT
import Foundation

/// The master a recipe belongs to (lot 2): its file name, in the same
/// folder, and the SHA-256 of its bytes when it was written.
public struct MasterReference: Sendable, Hashable, Codable {
    public var file: String
    public var sha256: String

    public init(file: String, sha256: String) {
        self.file = file
        self.sha256 = sha256
    }
}

/// The non-destructive recipe of an image (lot 1): what to do with the
/// scanner's pixels, kept apart from them. Written as JSON next to every file
/// the app saves (`<name>.x1recipe.json`). Lot 3a adds the conversion (film
/// type, base, analysis margin), lot 3b the tones and the colour.
public struct Recipe: Sendable, Hashable, Codable {
    /// Format version of the JSON file. 2 (lot 2): `master`. 3 (lot 3a):
    /// `conversion`. 4 (lot 3b): `tones`, `color` and `sourceGamma`. 5 (lot 4):
    /// `flexColor`, `flexColorPreset`, and FlexColor's levels in `conversion`. 6 (lot 2c):
    /// `film`, the film fields. Versions 1 to 5 are still read; without these
    /// blocks they render as before.
    public static let currentVersion = 6
    /// Versions this application reads.
    public static let readableVersions = 1...6
    /// Extension of the recipe file, after the image's name without its own extension.
    public static let fileExtension = "x1recipe.json"

    public private(set) var version: Int = Recipe.currentVersion
    /// Quarter turns and mirror.
    public var orientation: Orientation = .identity
    /// Fine angle and crop frame, after the turns.
    public var crop = CropSettings()
    /// Written in discovery mode (lot A): the image is a sample, not a scan.
    /// In the file only when true, so that other recipes stay as they were.
    public var sample = false
    /// The master DNG these settings apply to; nil for a preview or a file
    /// written before lot 2. In the file only when set.
    public var master: MasterReference?
    /// Film type, base, analysis margin (lot 3a); nil: never set (the image
    /// is shown as scanned). In the file only when set.
    public var conversion: ConversionSettings?
    /// Tones after the conversion (lot 3b); nil: neutral. In the file only when set.
    public var tones: ToneSettings?
    /// Colour after the tones (lot 3b); nil: neutral. In the file only when set.
    public var color: ColorSettings?
    /// The gamma a FlexColor 3F declared and X1 Scan undid when it opened it
    /// (lot 3b, step B3): a record of where the pixels come from, never
    /// applied from the recipe (the 3F's own setting decides; the files X1
    /// Scan writes are linear). Nil for a scan or a master. In the file only when set.
    public var sourceGamma: Double?
    /// What was taken from FlexColor (lot 4): origin, settings not
    /// reproduced, metadata, film stock. A record; nil: nothing taken. In the
    /// file only when set.
    public var flexColor: FlexColorHeritage?
    /// The FlexColor preset chosen in Develop › Conversion (lot 4, step C),
    /// with the values it replaced; nil: none. In the file only when set.
    public var flexColorPreset: FlexColorPresetChoice?
    /// The film fields of the image (lot 2c, step B): kept with it, written in
    /// its exports' XMP. In the file only when some are given.
    public var film: FilmFields?

    /// The tones applied: the recipe's, or neutral.
    public var appliedTones: ToneSettings { tones ?? .neutral }
    /// The colour applied: the recipe's, or neutral.
    public var appliedColor: ColorSettings { color ?? .neutral }

    public init(orientation: Orientation = .identity, crop: CropSettings = CropSettings()) {
        self.orientation = orientation
        self.crop = crop
    }

    private enum CodingKeys: String, CodingKey { case version, orientation, crop, sample, master, conversion, tones, color, sourceGamma, flexColor, flexColorPreset, film }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        version = try container.decode(Int.self, forKey: .version)
        orientation = try container.decodeIfPresent(Orientation.self, forKey: .orientation) ?? .identity
        crop = try container.decodeIfPresent(CropSettings.self, forKey: .crop) ?? CropSettings()
        sample = try container.decodeIfPresent(Bool.self, forKey: .sample) ?? false
        master = try container.decodeIfPresent(MasterReference.self, forKey: .master)
        conversion = try container.decodeIfPresent(ConversionSettings.self, forKey: .conversion)
        tones = try container.decodeIfPresent(ToneSettings.self, forKey: .tones)
        color = try container.decodeIfPresent(ColorSettings.self, forKey: .color)
        sourceGamma = try container.decodeIfPresent(Double.self, forKey: .sourceGamma)
            .flatMap { $0.isFinite && FlexColorGamma.accepted.contains($0) ? $0 : nil }
        flexColor = try container.decodeIfPresent(FlexColorHeritage.self, forKey: .flexColor)
        flexColorPreset = try container.decodeIfPresent(FlexColorPresetChoice.self, forKey: .flexColorPreset)
        film = try container.decodeIfPresent(FilmFields.self, forKey: .film)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(version, forKey: .version)
        try container.encode(orientation, forKey: .orientation)
        try container.encode(crop, forKey: .crop)
        if sample { try container.encode(true, forKey: .sample) }
        try container.encodeIfPresent(master, forKey: .master)
        try container.encodeIfPresent(conversion, forKey: .conversion)
        try container.encodeIfPresent(tones, forKey: .tones)
        try container.encodeIfPresent(color, forKey: .color)
        try container.encodeIfPresent(sourceGamma, forKey: .sourceGamma)
        try container.encodeIfPresent(flexColor, forKey: .flexColor)
        try container.encodeIfPresent(flexColorPreset, forKey: .flexColorPreset)
        if let film, !film.isEmpty { try container.encode(film, forKey: .film) }
    }

    /// The recipe as written to disk: pretty, keys sorted, stable.
    public func jsonData() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(self)
    }

    public enum DecodingError: Error, Equatable {
        /// A version this application does not know (written by a newer one).
        case unsupportedVersion(Int)
    }

    public static func decode(from data: Data) throws -> Recipe {
        let recipe = try JSONDecoder().decode(Recipe.self, from: data)
        guard readableVersions.contains(recipe.version) else { throw DecodingError.unsupportedVersion(recipe.version) }
        // Written again, a recipe takes the current format (a version 1 file has no
        // master, a version 2 file no conversion, a version 3 file no tones nor colour).
        var current = recipe
        current.version = currentVersion
        return current
    }

    /// The recipe file that goes with `imageURL` (same folder, same name, other extension).
    public static func fileURL(forImage imageURL: URL) -> URL {
        imageURL.deletingPathExtension().appendingPathExtension(fileExtension)
    }
}
