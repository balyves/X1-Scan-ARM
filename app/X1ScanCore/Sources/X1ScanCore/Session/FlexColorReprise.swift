// SPDX-License-Identifier: MIT
import CoreGraphics
import Foundation

/// A FlexColor setting X1 Scan does not reproduce (lot 4; docs/decisions.md,
/// "Lot 4: FlexColor heritage"): listed to the user and kept in the recipe.
public enum FlexColorSetting: String, Sendable, Hashable, Codable, CaseIterable {
    case colorCorrection
    case curves
    case sharpening
    case dust
    case colorNoise
    case enhancedShadow
    /// Scale to measure (reference TIFFs): not reproduced until then.
    case contrast
    case brightness
    case lightness
    case autoLevels
    case neutralize
    case filmCurve
    case exposureValue
    case colorTemperature
    case outputMode
    /// The histogram tool was off: its levels and midtones are not taken.
    case levelsOff
}

/// One setting not reproduced, with its value as stored (for the record).
public struct FlexColorNote: Sendable, Hashable, Codable {
    public var setting: FlexColorSetting
    public var value: String

    public init(_ setting: FlexColorSetting, _ value: String) {
        self.setting = setting
        self.value = value
    }
}

/// What a recipe keeps of FlexColor (lot 4): where the settings came from,
/// what was not reproduced, the metadata taken, the approval level and the
/// film stock. A record: rendering reads none of it (the levels live in
/// `ConversionSettings.flexColorLevels`).
public struct FlexColorHeritage: Sendable, Hashable, Codable {
    public enum Origin: String, Sendable, Hashable, Codable {
        /// The settings of the 3F itself.
        case file
        /// A FlexColor preset (step C).
        case preset
    }

    public var origin: Origin
    /// The version's name (a 3F) or the preset's.
    public var name: String?
    /// The version taken from a 3F: its index in the settings block.
    public var version: Int?
    public var notApplied: [FlexColorNote] = []
    /// Taken into the export's metadata (creator, copyright, caption).
    public var creator: String?
    public var copyright: String?
    public var caption: String?
    /// The approval level, when found (lot 6 rates); nil: none found.
    public var approval: Int?
    /// The film stock (a preset's name, step C), written in XMP at export.
    public var filmStock: String?

    public init(origin: Origin, name: String? = nil, version: Int? = nil) {
        self.origin = origin
        self.name = name
        self.version = version
    }

    /// The metadata taken, as a template to put over the default one at export.
    public var metadata: MetadataTemplate? {
        var fields = MetadataTemplate(id: "flexcolor", name: "FlexColor")
        fields.creator = creator ?? ""
        fields.copyright = copyright ?? ""
        fields.caption = caption ?? ""
        return fields.isEmpty ? nil : fields
    }
}

/// The settings of a 3F version turned into recipe values (lot 4, step B):
/// what has an equivalent is taken, the rest listed (docs/decisions.md,
/// "Lot 4: FlexColor heritage"; docs/format-3f.md for the units).
public struct FlexColorReprise: Sendable, Hashable {
    public var filmType: FilmType?
    public var orientation: Orientation?
    /// The crop, normalised in the oriented image (as `CropSettings.frame`); nil: none.
    public var cropFrame: CGRect?
    public var levels: FlexColorLevels?
    /// Develop › Tones › Midtones (−100…100), from the master grey's factor.
    public var midtones: Double?
    /// Develop › Colour › Saturation, one for one [hypothesis].
    public var saturation: Double?
    public var heritage: FlexColorHeritage

    /// What is taken from `settings` for an image of `width` × `height`
    /// pixels (the 3F's own). `version`: the index of the version.
    /// `metadata`: the file's creator, copyright and caption (a `.xmp` next
    /// to it first, otherwise its IPTC fields).
    public init(_ settings: FlexColorSettings, origin: FlexColorHeritage.Origin = .file, name: String? = nil,
                version: Int? = nil, width: Int, height: Int, metadata: MetadataTemplate? = nil) {
        heritage = FlexColorHeritage(origin: origin, name: name ?? settings.name, version: version)
        var notes: [FlexColorNote] = []
        filmType = settings.film
        // Geometry: a 3F's own; a preset's is ignored (step C).
        if origin == .file {
            let turns = settings.quarterTurnsClockwise ?? 0
            let oriented = Orientation(quarterTurns: turns, mirrored: settings.mirror ?? false)
            orientation = oriented
            cropFrame = settings.normalizedCrop(imageWidth: width, imageHeight: height)
                .map { Self.oriented($0, by: oriented) }
        }
        // Levels and midtones: the histogram tool, unless it was off.
        if settings.applyHistogram == false {
            notes.append(FlexColorNote(.levelsOff, "ApplyHistogram false"))
        } else {
            // The levels are read on the film type's encoding (√T or 1 − √T):
            // none without a known film type (x1-reviewer, 2026-12-06).
            if filmType != nil { levels = FlexColorLevels(settings) }
            let factor = settings.midtoneFactor
            if factor != 1 { midtones = FlexColorSettings.midtonesSetting(factor: factor) }
        }
        if let value = settings.saturation, value != 0, settings.applyColorCorrection != false {
            saturation = DevelopRanges.clamp(Double(value), to: DevelopRanges.slider, default: 0)
        }
        notes += Self.notApplied(settings)
        heritage.notApplied = notes
        if let metadata {
            heritage.creator = metadata.creator.trimmed.isEmpty ? nil : metadata.creator.trimmed
            heritage.copyright = metadata.copyright.trimmed.isEmpty ? nil : metadata.copyright.trimmed
            heritage.caption = metadata.caption.trimmed.isEmpty ? nil : metadata.caption.trimmed
        }
    }

    /// The settings of `settings` that change FlexColor's image and have no
    /// equivalent here, with their values.
    static func notApplied(_ settings: FlexColorSettings) -> [FlexColorNote] {
        var notes: [FlexColorNote] = []
        func add(_ setting: FlexColorSetting, _ value: String) { notes.append(FlexColorNote(setting, value)) }
        if settings.applyColorCorrection != false, let cc = settings.colorCorrection, cc.contains(where: { $0 != 0 }) {
            add(.colorCorrection, cc.map(String.init).joined(separator: " "))
        }
        if settings.applyCurves != false, let curves = settings.curves, curves.contains(where: { !Self.isStraight($0) }) {
            // Typed steps: the CI's older type checker (CLAUDE.md, rule 8).
            var parts: [String] = []
            for (index, curve) in curves.enumerated() where !Self.isStraight(curve) {
                let points: [String] = curve.map { (point: FlexColorSettings.CurvePoint) -> String in "\(point.x),\(point.y)" }
                parts.append("\(index): " + points.joined(separator: " "))
            }
            add(.curves, parts.joined(separator: "; "))
        }
        if settings.applySharpening != false, let amount = settings.sharpeningAmount, amount != 0 {
            let parts: [Int?] = [amount, settings.sharpeningRadius, settings.sharpeningNoiseLimit, settings.sharpeningDarkLimit]
            add(.sharpening, parts.map { $0.map(String.init) ?? "-" }.joined(separator: "/"))
        }
        if settings.applyDust == true, let level = settings.dustLevel { add(.dust, String(level)) }
        if settings.applyColorNoiseFilter == true, let radius = settings.colorNoiseRadius, radius != 0 {
            add(.colorNoise, String(radius))
        }
        if settings.enhancedShadow == true { add(.enhancedShadow, "true") }
        if let value = settings.contrast, value != 0 { add(.contrast, String(value)) }
        if let value = settings.brightness, value != 0 { add(.brightness, String(value)) }
        if let value = settings.lightness, value != 0 { add(.lightness, String(value)) }
        if (settings.autoShadow ?? 0) != 0 || (settings.autoHighlight ?? 0) != 0 {
            add(.autoLevels, "\(settings.autoShadow ?? 0)/\(settings.autoHighlight ?? 0)")
        }
        if settings.removeCastShadow == true || settings.removeCastHighlight == true {
            add(.neutralize, "\(settings.removeCastShadow == true)/\(settings.removeCastHighlight == true)")
        }
        if let curve = settings.filmCurve, curve != 0 { add(.filmCurve, String(curve)) }
        if let ev = settings.exposureValue, ev != 1, ev != 0 { add(.exposureValue, String(ev)) }
        if (settings.colorTemperature ?? 0) != 0 || (settings.tint ?? 0) != 0 {
            add(.colorTemperature, "\(settings.colorTemperature ?? 0)/\(settings.tint ?? 0)")
        }
        // Grey output for a colour original, or CMYK: X1 Scan writes RGB.
        if let mode = settings.mode, mode == 4 || ((mode == 2 || mode == 5) && settings.filmType != 2) {
            add(.outputMode, String(mode))
        }
        return notes
    }

    /// A curve from (0, 0) to (255, 255) with nothing between.
    static func isStraight(_ curve: [FlexColorSettings.CurvePoint]) -> Bool {
        curve.allSatisfy { $0.x == $0.y }
    }

    /// `rect`, normalised in the source, in the image `orientation` gives.
    static func oriented(_ rect: CGRect, by orientation: Orientation) -> CGRect {
        let unit = CGSize(width: 1, height: 1)
        let a = orientation.orientedPoint(CGPoint(x: rect.minX, y: rect.minY), sourceSize: unit)
        let b = orientation.orientedPoint(CGPoint(x: rect.maxX, y: rect.maxY), sourceSize: unit)
        return CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(b.x - a.x), height: abs(b.y - a.y))
    }

    /// `recipe` with these settings: the film type, the orientation and the
    /// crop (a 3F), the FlexColor levels, Midtones, Saturation, the record.
    /// Every other value of the recipe is kept.
    public func applied(to recipe: Recipe) -> Recipe {
        var out = recipe
        if let filmType {
            var conversion = out.conversion ?? ConversionSettings(filmType: filmType)
            conversion.filmType = filmType
            conversion.enabled = true
            conversion.flexColorLevels = levels
            out.conversion = conversion
        } else if out.conversion != nil {
            out.conversion?.flexColorLevels = levels
        }
        if let orientation {
            out.orientation = orientation
            out.crop.frame = cropFrame
            out.crop.angle = 0
            out.crop.aspect = .free
        }
        var tones = out.appliedTones
        tones.midtones = midtones ?? 0
        out.tones = tones.isNeutral ? nil : tones
        var color = out.appliedColor
        color.saturation = saturation ?? 0
        out.color = color.isNeutral ? nil : color
        out.flexColor = heritage
        return out
    }

    /// What was taken, for the message (the order of the panel).
    public var taken: [Taken] {
        var list: [Taken] = []
        if filmType != nil { list.append(.filmType) }
        if orientation.map({ $0 != Orientation() }) == true { list.append(.orientation) }
        if cropFrame != nil { list.append(.crop) }
        if levels != nil { list.append(.levels) }
        if midtones != nil { list.append(.midtones) }
        if saturation != nil { list.append(.saturation) }
        if heritage.metadata != nil { list.append(.metadata) }
        return list
    }

    public enum Taken: String, Sendable, Hashable, CaseIterable {
        case filmType, orientation, crop, levels, midtones, saturation, metadata
    }
}
