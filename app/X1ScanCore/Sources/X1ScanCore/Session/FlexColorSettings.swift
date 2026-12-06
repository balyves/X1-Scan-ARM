// SPDX-License-Identifier: MIT
import CoreGraphics
import Foundation
import X1Image

/// The settings FlexColor stores in a 3F (tag 50457) or in a preset file
/// (.xml), read from our own format notes (docs/format-3f.md, "Settings
/// block"; lot 4, step A). Read only: nothing here changes an image. Which
/// setting maps to which recipe value is lot 4's step B
/// (docs/decisions.md, "Lot 4: FlexColor heritage").
///
/// A 3F holds several *versions* of the settings (`ImageSettings`) and the
/// index of the current one (`CurrentIx`); a preset holds one
/// (`ImageSetting`). Every value is optional: a key missing or of another
/// type reads as nil, never as a default.
public struct FlexColorSettings: Sendable, Hashable {
    /// One point of a gradation curve, 0...255 both.
    public struct CurvePoint: Sendable, Hashable {
        public var x: Int
        public var y: Int
    }

    /// The version's name (often the preset it started from).
    public var name: String?

    // MARK: Image correction

    /// 0 positive, 1 colour negative, 2 black and white negative.
    public var filmType: Int?
    /// 0 RGB, 1 RGB "+", 2 and 5 grey, 4 CMYK [hypothesis].
    public var mode: Int?
    /// The "Gamma" setting (see `midtoneFactor` and `encodingGamma`).
    public var gamma: Double?
    /// Black and white points, [master, R, G, B], in 1/64 of an 8-bit level.
    public var shadow: [Int]?
    public var highlight: [Int]?
    /// Midtone points, [master, R, G, B], 0...255, 128 neutral.
    public var gray: [Int]?
    public var contrast: Int?
    public var brightness: Int?
    public var lightness: Int?
    public var saturation: Int?
    public var enhancedShadow: Bool?
    /// Auto %: the share of pixels the automatic levels clip.
    public var autoShadow: Int?
    public var autoHighlight: Int?
    /// Neutralise (remove the cast) in the shadows / highlights.
    public var removeCastShadow: Bool?
    public var removeCastHighlight: Bool?
    /// The CC correction, 36 integers (6 × 6).
    public var colorCorrection: [Int]?
    /// The gradation curves (7), each a list of points.
    public var curves: [[CurvePoint]]?
    public var applyCurves: Bool?
    public var applyHistogram: Bool?
    public var applySliders: Bool?
    public var applyColorCorrection: Bool?
    public var applySharpening: Bool?
    public var applyDust: Bool?
    public var applyColorNoiseFilter: Bool?
    /// Unsharp mask: amount, radius, noise limit, dark limit.
    public var sharpeningAmount: Int?
    public var sharpeningRadius: Int?
    public var sharpeningNoiseLimit: Int?
    public var sharpeningDarkLimit: Int?
    /// FlexTouch (dust) and the colour noise filter.
    public var dustLevel: Int?
    public var colorNoiseRadius: Int?
    /// Name of the output RGB profile.
    public var rgbProfile: String?
    /// Keys of later FlexColor versions, kept for the record only.
    public var filmCurve: Int?
    public var exposureValue: Double?
    public var colorTemperature: Double?
    public var tint: Double?

    // MARK: Image description

    /// Crop in centimetres at `resolution`, in the 3F's own (unturned)
    /// coordinates, from its top-left corner; right and bottom at 0: none.
    public var cropLeft: Double?
    public var cropTop: Double?
    public var cropRight: Double?
    public var cropBottom: Double?
    /// Degrees: 0, 90, 180, 270.
    public var rotation: Int?
    public var mirror: Bool?
    /// Output pixels per inch.
    public var resolution: Int?
    /// Output scale, %.
    public var zoom: Double?

    public init() {}

    /// One version, from an `ImageSetting` dictionary.
    init(_ dictionary: [String: Any]) {
        let read = PlistValues(dictionary["ImageCorrection"])
        let description = PlistValues(dictionary["ImageDescription"])
        name = dictionary["Name"] as? String
        filmType = read.int("FilmType")
        mode = read.int("Mode")
        gamma = read.double("Gamma")
        shadow = read.ints("Shadow", count: 4)
        highlight = read.ints("Highlight", count: 4)
        gray = read.ints("Gray", count: 4)
        contrast = read.int("Contrast")
        brightness = read.int("Brightness")
        lightness = read.int("Lightness")
        saturation = read.int("Saturation")
        enhancedShadow = read.bool("EnhancedShadow")
        autoShadow = read.int("AutoShadow")
        autoHighlight = read.int("AutoHighlight")
        removeCastShadow = read.bool("RemoveCastShadow")
        removeCastHighlight = read.bool("RemoveCastHighlight")
        colorCorrection = read.ints("ColorCorr", count: 36)
        curves = read.curves("Gradations")
        applyCurves = read.bool("ApplyCurves")
        applyHistogram = read.bool("ApplyHistogram")
        applySliders = read.bool("ApplySliders")
        applyColorCorrection = read.bool("ApplyCC")
        applySharpening = read.bool("ApplyUSM")
        applyDust = read.bool("ApplyDust")
        applyColorNoiseFilter = read.bool("ApplyCNFilter")
        sharpeningAmount = read.int("USMAmount")
        sharpeningRadius = read.int("USMRadius")
        sharpeningNoiseLimit = read.int("USMNoiseLimit")
        sharpeningDarkLimit = read.int("USMDarkLimit")
        dustLevel = read.int("DustLevel")
        colorNoiseRadius = read.int("ColorNoiseRadius")
        rgbProfile = read.profileName("RGBProfile")
        filmCurve = read.int("FilmCurve")
        exposureValue = read.double("EV")
        colorTemperature = read.double("ColorTemperature")
        tint = read.double("Tint")
        cropLeft = description.double("CropLeft")
        cropTop = description.double("CropTop")
        cropRight = description.double("CropRight")
        cropBottom = description.double("CropBottom")
        rotation = description.int("Rotation")
        mirror = description.bool("Mirror")
        resolution = description.int("Resolution")
        zoom = description.double("Zoom")
    }
}

// MARK: - Units

extension FlexColorSettings {
    /// One unit of `shadow` / `highlight` is 1/64 of an 8-bit level:
    /// 16 320 = 255 × 64 [confirmed, the presets' defaults].
    public static let levelUnitsPerLevel = 64.0

    /// An 8-bit level (0...255, fractional) from a stored `shadow` /
    /// `highlight` value.
    public static func level(_ stored: Int) -> Double {
        Double(stored) / levelUnitsPerLevel
    }

    /// The midtone factor a master `Gray` value stands for, 1 at 128
    /// [hypothesis, docs/format-3f.md]: in the user's 3F files `Gamma`
    /// is exactly 2 × this factor (Gray 110, 115, 120 under 128, 129 above).
    /// Below 128: (254 − g) / 127; above: (384 − g) / 256.
    public static func midtoneFactor(gray: Int) -> Double {
        let g = min(max(gray, 0), 255)
        if g == 128 { return 1 }
        return g < 128 ? Double(254 - g) / 127 : Double(384 - g) / 256
    }

    /// The midtone factor of this version: from the master `Gray`; 1 without it.
    public var midtoneFactor: Double {
        guard let master = gray?.first else { return 1 }
        return Self.midtoneFactor(gray: master)
    }

    /// The gamma the 3F's pixels are encoded with: `Gamma` ÷ the midtone
    /// factor (2.0 in every file of the user's archive) [hypothesis]; the
    /// rest of `Gamma` is the midtone setting. Nil without `Gamma`. To four
    /// decimals: FlexColor stores `Gamma` as a 32-bit float (2.267 716 6…
    /// ÷ 144/127 is 2.000 000 1).
    public var encodingGamma: Double? {
        guard let gamma, gamma.isFinite, gamma > 0 else { return nil }
        return (gamma / midtoneFactor * 10_000).rounded() / 10_000
    }

    /// The recipe's Midtones (−100...100, γ = 2^(m/100)) for a midtone
    /// factor: 100 · log2(factor), clamped. A factor above 1 (Gray under
    /// 128) brightens, as the grey slider of a levels tool [hypothesis].
    public static func midtonesSetting(factor: Double) -> Double {
        guard factor.isFinite, factor > 0 else { return 0 }
        return DevelopRanges.clamp(100 * log2(factor), to: DevelopRanges.slider, default: 0)
    }

    /// Centimetres at `resolution` pixels per inch, in pixels [confirmed on
    /// the strip of slides: 58.268 × 60 cm at 300 ppi, 6 882 × 7 087 px, the size
    /// FlexColor's own TIFF of that version has].
    public static func pixels(centimetres: Double, resolution: Int) -> Double {
        centimetres / 2.54 * Double(resolution)
    }

    /// The crop, normalised (0...1) in the 3F's own coordinates (before
    /// rotation and mirror); nil when there is none (right and bottom at 0),
    /// without a resolution, or when nothing of it lies inside the image.
    public func normalizedCrop(imageWidth: Int, imageHeight: Int) -> CGRect? {
        guard imageWidth > 0, imageHeight > 0,
              let left = cropLeft, let top = cropTop, let right = cropRight, let bottom = cropBottom,
              let resolution, resolution > 0,
              [left, top, right, bottom].allSatisfy(\.isFinite),
              right > 0 || bottom > 0 else { return nil }
        // On whole pixels of the 3F, inside it.
        func edge(_ centimetres: Double, _ size: Int) -> Int {
            min(max(Int(Self.pixels(centimetres: centimetres, resolution: resolution).rounded()), 0), size)
        }
        let x0 = edge(left, imageWidth), x1 = edge(right, imageWidth)
        let y0 = edge(top, imageHeight), y1 = edge(bottom, imageHeight)
        guard x1 > x0, y1 > y0 else { return nil }
        if x0 == 0 && y0 == 0 && x1 == imageWidth && y1 == imageHeight { return nil }
        let width = Double(imageWidth)
        let height = Double(imageHeight)
        return CGRect(x: Double(x0) / width, y: Double(y0) / height,
                      width: Double(x1 - x0) / width, height: Double(y1 - y0) / height)
    }

    /// Quarter turns clockwise for `rotation` (90° = one turn clockwise
    /// [hypothesis]); nil when it is not a multiple of 90.
    public var quarterTurnsClockwise: Int? {
        guard let rotation, rotation % 90 == 0 else { return nil }
        return ((rotation / 90) % 4 + 4) % 4
    }

    /// The film type: 0 positive, 1 colour negative, 2 black and white
    /// negative [confirmed by the presets' names]; nil otherwise.
    public var film: FilmType? {
        switch filmType {
        case 0: .positive
        case 1: .colorNegative
        case 2: .blackAndWhiteNegative
        default: nil
        }
    }
}

// MARK: - Reading

/// The settings of a 3F: every version, and the current one.
public struct FlexColorSettingsBlock: Sendable, Hashable {
    public var versions: [FlexColorSettings]
    /// `CurrentIx`; nil when missing or outside `versions`.
    public var currentIndex: Int?

    /// The current version; the only one when there is one and no index.
    public var current: FlexColorSettings? {
        if let currentIndex { return versions.indices.contains(currentIndex) ? versions[currentIndex] : nil }
        return versions.count == 1 ? versions[0] : nil
    }

    /// The private tag holding FlexColor's settings.
    public static let tag: UInt16 = 50_457
    /// The longest tag read (the user's files: 11 to 56 kB).
    static let readLimit = 2_000_000

    /// The settings of the 3F `file`; nil without the tag or when it is not
    /// a property list this reader knows.
    public static func read(_ file: TIFFFile) -> FlexColorSettingsBlock? {
        guard let entry = file.entries[tag], entry.type == 1 || entry.type == 7, entry.count > 0,
              entry.count <= readLimit else { return nil }
        let start = entry.valueOffset
        let end = start + entry.count
        guard start >= 0, end <= file.count else { return nil }
        return read(tagValue: file.data.subdata(in: (file.data.startIndex + start)..<(file.data.startIndex + end)))
    }

    /// From the tag's bytes: a length (4 bytes) then an XML property list.
    static func read(tagValue: Data) -> FlexColorSettingsBlock? {
        guard let start = tagValue.range(of: Data("<?xml".utf8)) ?? tagValue.range(of: Data("<plist".utf8)),
              let close = tagValue.range(of: Data("</plist>".utf8), options: .backwards),
              close.upperBound > start.lowerBound else { return nil }
        let xml = tagValue.subdata(in: start.lowerBound..<close.upperBound)
        guard let root = (try? PropertyListSerialization.propertyList(from: xml, format: nil)) as? [String: Any] else { return nil }
        return read(root: root)
    }

    static func read(root: [String: Any]) -> FlexColorSettingsBlock? {
        if let list = root["ImageSettings"] as? [Any] {
            let versions = list.compactMap { ($0 as? [String: Any]).map(FlexColorSettings.init) }
            guard !versions.isEmpty else { return nil }
            let index = PlistValues.integer(root["CurrentIx"]).flatMap { versions.indices.contains($0) ? $0 : nil }
            return FlexColorSettingsBlock(versions: versions, currentIndex: index)
        }
        if let one = root["ImageSetting"] as? [String: Any] {
            return FlexColorSettingsBlock(versions: [FlexColorSettings(one)], currentIndex: 0)
        }
        return nil
    }
}

/// Typed reads from a property list dictionary: a value of another type is nil.
struct PlistValues {
    let dictionary: [String: Any]

    init(_ value: Any?) { dictionary = value as? [String: Any] ?? [:] }

    /// An integer: an `<integer>`, or a `<real>` with no fraction. Booleans are not integers.
    static func integer(_ value: Any?) -> Int? {
        guard let number = value as? NSNumber, !isBoolean(number) else { return nil }
        let double = number.doubleValue
        guard double.isFinite, double == double.rounded(), abs(double) < 1e9 else { return nil }
        return Int(double)
    }

    static func isBoolean(_ number: NSNumber) -> Bool {
        CFGetTypeID(number) == CFBooleanGetTypeID()
    }

    func int(_ key: String) -> Int? { Self.integer(dictionary[key]) }

    func double(_ key: String) -> Double? {
        guard let number = dictionary[key] as? NSNumber, !Self.isBoolean(number) else { return nil }
        let value = number.doubleValue
        return value.isFinite ? value : nil
    }

    func bool(_ key: String) -> Bool? {
        guard let number = dictionary[key] as? NSNumber, Self.isBoolean(number) else { return nil }
        return number.boolValue
    }

    /// An array of exactly `count` integers.
    func ints(_ key: String, count: Int) -> [Int]? {
        guard let list = dictionary[key] as? [Any], list.count == count else { return nil }
        let values = list.compactMap(Self.integer)
        return values.count == count ? values : nil
    }

    /// The profile's name, in a dictionary with a `Name` (FlexColor writes `false` when there is none).
    func profileName(_ key: String) -> String? {
        guard let profile = dictionary[key] as? [String: Any], let name = profile["Name"] as? String,
              !name.isEmpty else { return nil }
        return name
    }

    func curves(_ key: String) -> [[FlexColorSettings.CurvePoint]]? {
        guard let list = dictionary[key] as? [Any] else { return nil }
        var curves: [[FlexColorSettings.CurvePoint]] = []
        for item in list {
            guard let points = (item as? [String: Any])?["Points"] as? [Any] else { return nil }
            var curve: [FlexColorSettings.CurvePoint] = []
            for point in points {
                let values = PlistValues(point)
                guard let x = values.int("X"), let y = values.int("Y") else { return nil }
                curve.append(FlexColorSettings.CurvePoint(x: x, y: y))
            }
            curves.append(curve)
        }
        return curves
    }
}
