// SPDX-License-Identifier: MIT
import Foundation
import X1Image

/// An image opened from a file (lot 3a, File > Open…): a master DNG written
/// by X1 Scan, or the pixels of an old FlexColor 3F file. The file is only
/// read, never written: changes go to the recipe, then to an export.
public struct OpenedImage: Sendable, Equatable {
    public enum Format: String, Sendable, Hashable {
        /// A master DNG written by X1 Scan (lot 2).
        case masterDNG
        /// A FlexColor 3F file (.fff, .3f): its pixels, linearised at opening
        /// (lot 3b), and its settings, taken on request (lot 4;
        /// docs/decisions.md, "Lot 4: FlexColor heritage").
        case flexColor3F
    }

    /// Extensions File > Open accepts, lowercase.
    public static let fileExtensions = ["dng", "fff", "3f"]

    public var url: URL
    public var format: Format
    /// The pixels, as the rest of the app handles images: linear RGB 16-bit.
    /// `raw` shares `corrected`'s storage (a file has no sensor values).
    public var image: PreviewImage
    /// Pixels per inch the file states; nil when it does not.
    public var statedResolution: Int?
    /// Pixels per inch from the file; 72 when it does not say.
    public var resolution: Int { statedResolution ?? 72 }
    /// 1 for a grey 3F, 3 otherwise.
    public var sourceChannels: Int
    /// The recipe found next to the file, or a new one.
    public var recipe: Recipe
    /// Why the recipe next to the file was not used; nil when it was, or when there is none.
    public var recipeProblem: String?
    /// True when a recipe file was found and read.
    public var recipeFound: Bool
    /// The gamma a 3F declares, undone when it was read (`FlexColorGamma`);
    /// nil for a DNG, or a 3F without it (taken as linear).
    public var sourceGamma: Double? = nil
    /// A 3F's settings (tag 50457, lot 4); nil for a DNG or without them.
    public var flexColorSettings: FlexColorSettingsBlock? = nil
    /// A 3F's creator, copyright and caption: from a `.xmp` next to it,
    /// otherwise from its IPTC fields (lot 4); nil when it has none.
    public var flexColorMetadata: MetadataTemplate? = nil

    public static func format(of url: URL) -> Format? {
        switch url.pathExtension.lowercased() {
        case "dng": .masterDNG
        case "fff", "3f": .flexColor3F
        default: nil
        }
    }

    /// Reads `url` (off the main actor: a large file takes a moment).
    public static func read(_ url: URL) throws(OpenError) -> OpenedImage {
        guard let format = format(of: url) else { throw .unknownType(url.pathExtension) }
        let data: Data
        do {
            data = try Data(contentsOf: url, options: .mappedIfSafe)
        } catch {
            throw .unreadable((error as NSError).localizedDescription)
        }
        let decoded: DecodedImage
        var gamma: Double?
        var settings: FlexColorSettingsBlock?
        var iptc: IPTCRecords?
        do {
            switch format {
            case .masterDNG:
                decoded = try DNGReader.read(data)
            case .flexColor3F:
                let file = try TIFFFile(data)
                decoded = try TIFFImageReader.read(file)
                settings = FlexColorSettingsBlock.read(file)
                gamma = FlexColorGamma.encodingGamma(in: file, settings: settings)
                iptc = IPTCRecords.read(file)
            }
        } catch {
            throw .format(error)
        }
        // A 3F's pixels are encoded with its gamma: linear transmissions again, as a master's.
        let samples = gamma.map { FlexColorGamma.linearized(decoded.image.samples, gamma: $0) } ?? decoded.image.samples
        let image = PreviewImage(width: decoded.image.width, corrected: samples, raw: samples)
        var opened = OpenedImage(url: url, format: format, image: image, statedResolution: decoded.resolution,
                                 sourceChannels: decoded.sourceChannels, recipe: Recipe(), recipeProblem: nil,
                                 recipeFound: false)
        let recipeURL = Recipe.fileURL(forImage: url)
        if let recipeData = try? Data(contentsOf: recipeURL) {
            do {
                opened.recipe = try Recipe.decode(from: recipeData)
                opened.recipeFound = true
            } catch {
                opened.recipeProblem = String(describing: error)
            }
        }
        // The file decides what was undone; the recipe records it (user's decision of 2026-11-30).
        opened.sourceGamma = gamma
        if format == .flexColor3F {
            opened.recipe.sourceGamma = gamma
            opened.flexColorSettings = settings
            opened.flexColorMetadata = flexColorMetadata(sidecar: url.deletingPathExtension().appendingPathExtension("xmp"),
                                                         iptc: iptc)
        }
        return opened
    }

    /// The creator, copyright and caption of a 3F: those of the `.xmp` at
    /// `sidecar` when it holds any (edited later, in Bridge or Lightroom),
    /// otherwise the IPTC fields; nil when neither has one.
    static func flexColorMetadata(sidecar: URL, iptc: IPTCRecords?) -> MetadataTemplate? {
        if let data = try? Data(contentsOf: sidecar) {
            let read = XMPFields.read(data)
            var fields = MetadataTemplate(id: "flexcolor", name: "FlexColor")
            fields.creator = read.creator
            fields.copyright = read.copyright
            fields.caption = read.caption
            if !fields.isEmpty { return fields }
        }
        guard let iptc, !iptc.isEmpty else { return nil }
        var fields = MetadataTemplate(id: "flexcolor", name: "FlexColor")
        fields.creator = iptc.byline ?? ""
        fields.copyright = iptc.copyright ?? ""
        fields.caption = iptc.caption ?? ""
        return fields
    }

    /// A reduced copy of a 3F, read in a moment (one whole row in N), shown
    /// stretched while the whole file is read; nil for a DNG (its tiles must
    /// all be decoded) or when the file cannot be read. `longSide`: the
    /// copy's height at most (its width is the file's).
    public static func readReduced(_ url: URL, longSide: Int = 1_500) -> (image: RGB16Image, width: Int, height: Int)? {
        guard format(of: url) == .flexColor3F, let data = try? Data(contentsOf: url, options: .alwaysMapped),
              let file = try? TIFFFile(data), let width = try? file.integer(256), let height = try? file.integer(257),
              width > 0, height > 0 else { return nil }
        // Whole rows, one in `step`: fast to read; shown stretched to the image's height.
        let step = max(1, (height + longSide - 1) / longSide)
        guard step > 1, let reduced = try? TIFFImageReader.readRows(file, rowStep: step) else { return nil }
        guard let gamma = FlexColorGamma.encodingGamma(in: file, settings: FlexColorSettingsBlock.read(file)) else {
            return (reduced.image, width, height)
        }
        let image = RGB16Image(width: reduced.image.width, height: reduced.image.height,
                               samples: FlexColorGamma.linearized(reduced.image.samples, gamma: gamma))
        return (image, width, height)
    }

    public enum OpenError: Error, Equatable, CustomStringConvertible {
        case unknownType(String)
        case unreadable(String)
        case format(ImageReadError)

        public var description: String {
            switch self {
            case .unknownType(let ext): "file type not supported: .\(ext)"
            case .unreadable(let detail): "the file cannot be read: \(detail)"
            case .format(let error): String(describing: error)
            }
        }
    }
}

/// What the image shown is (lot 3a).
public enum ShownImageKind: Sendable, Hashable {
    case preview
    case scan
    /// A file opened with File > Open….
    case file
}

/// Identifies one state of the image shown: the session's revision and the
/// opened file's. `refreshImage` renders again whenever it changes.
public struct ImageRevision: Sendable, Hashable {
    public var session: Int
    public var opened: Int

    public init(session: Int, opened: Int) {
        self.session = session
        self.opened = opened
    }

    /// Before any image: never equal to a real revision.
    static let none = ImageRevision(session: -1, opened: -1)
}
