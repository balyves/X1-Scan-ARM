// SPDX-License-Identifier: MIT
import Foundation

/// Lot 2c, step B: the film fields of an image (docs/decisions.md, "Lot 2c:
/// film metadata"): what was shot, on which film, with which camera. In a
/// metadata template, in the recipe, and in XMP: X1 Scan's own namespace
/// for every field, plus the standard property Lightroom shows when one
/// exists (camera, lens, ISO, capture date, job identifier, keyword).
public struct FilmFields: Sendable, Hashable, Codable {
    /// The film's brand and name ("KODAK", "Portra 400").
    public var brand = ""
    public var stock = ""
    /// The box speed (ISO) and the exposure index the film was shot at.
    public var boxSpeed: Int?
    public var exposureIndex: Int?
    /// The developer (chemistry) and the push (+) or pull (−), in stops.
    public var developer = ""
    public var pushPull: Int?
    /// The camera that took the picture, and its lens.
    public var cameraMake = ""
    public var cameraModel = ""
    public var lens = ""
    public var roll = ""
    public var frame = ""
    /// The day the picture was taken, "YYYY-MM-DD"; empty: not given.
    public var shotDate = ""

    public static let pushPullRange = -3...3
    public static let speedRange = 1...100_000

    public init() {}

    private enum CodingKeys: String, CodingKey {
        case brand, stock, boxSpeed, exposureIndex, developer, pushPull, cameraMake, cameraModel, lens, roll, frame, shotDate
    }

    /// Every key optional: a template or recipe saved by another version reads.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        brand = try c.decodeIfPresent(String.self, forKey: .brand) ?? ""
        stock = try c.decodeIfPresent(String.self, forKey: .stock) ?? ""
        boxSpeed = try c.decodeIfPresent(Int.self, forKey: .boxSpeed)
        exposureIndex = try c.decodeIfPresent(Int.self, forKey: .exposureIndex)
        developer = try c.decodeIfPresent(String.self, forKey: .developer) ?? ""
        pushPull = try c.decodeIfPresent(Int.self, forKey: .pushPull)
        cameraMake = try c.decodeIfPresent(String.self, forKey: .cameraMake) ?? ""
        cameraModel = try c.decodeIfPresent(String.self, forKey: .cameraModel) ?? ""
        lens = try c.decodeIfPresent(String.self, forKey: .lens) ?? ""
        roll = try c.decodeIfPresent(String.self, forKey: .roll) ?? ""
        frame = try c.decodeIfPresent(String.self, forKey: .frame) ?? ""
        shotDate = try c.decodeIfPresent(String.self, forKey: .shotDate) ?? ""
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        func put(_ value: String, _ key: CodingKeys) throws { if !value.trimmed.isEmpty { try c.encode(value, forKey: key) } }
        try put(brand, .brand)
        try put(stock, .stock)
        try c.encodeIfPresent(boxSpeed, forKey: .boxSpeed)
        try c.encodeIfPresent(exposureIndex, forKey: .exposureIndex)
        try put(developer, .developer)
        try c.encodeIfPresent(pushPull, forKey: .pushPull)
        try put(cameraMake, .cameraMake)
        try put(cameraModel, .cameraModel)
        try put(lens, .lens)
        try put(roll, .roll)
        try put(frame, .frame)
        try put(shotDate, .shotDate)
    }

    // MARK: Values

    private var texts: [String] { [brand, stock, developer, cameraMake, cameraModel, lens, roll, frame, validShotDate ?? ""] }

    /// Nothing to write.
    public var isEmpty: Bool {
        texts.allSatisfy { $0.trimmed.isEmpty } && validBoxSpeed == nil && validExposureIndex == nil && validPushPull == nil
    }

    /// The camera is given: it replaces the scanner as the file's make and model.
    public var hasCamera: Bool { !cameraMake.trimmed.isEmpty || !cameraModel.trimmed.isEmpty }
    /// The lens is given: it replaces the holder as the file's lens.
    public var hasLens: Bool { !lens.trimmed.isEmpty }
    /// The file's make when the camera is given: its make, nil when only the
    /// model is given (user's decision of 2026-12-09: either alone replaces
    /// the scanner).
    public var fileMake: String? {
        guard hasCamera else { return nil }
        let make = cameraMake.trimmed
        return make.isEmpty ? nil : make
    }

    /// The file's model when the camera is given: its model, or its make
    /// when only the make is given (applications name a camera by its model).
    public var fileModel: String? {
        guard hasCamera else { return nil }
        let model = cameraModel.trimmed
        return model.isEmpty ? cameraMake.trimmed : model
    }

    /// The film is named: it gets a hierarchical keyword.
    public var hasFilm: Bool { !brand.trimmed.isEmpty || !stock.trimmed.isEmpty }

    var validBoxSpeed: Int? { boxSpeed.flatMap { Self.speedRange.contains($0) ? $0 : nil } }
    var validExposureIndex: Int? { exposureIndex.flatMap { Self.speedRange.contains($0) ? $0 : nil } }
    var validPushPull: Int? { pushPull.flatMap { Self.pushPullRange.contains($0) ? $0 : nil } }

    /// The ISO written as EXIF's: the exposure index, or the box speed when
    /// the film was shot at its box speed (no exposure index given).
    public var isoSpeed: Int? { validExposureIndex ?? validBoxSpeed }

    /// "2026-12-09" when it is a real day; nil otherwise.
    public var validShotDate: String? { Self.day(from: shotDate).map { _ in shotDate.trimmed } }

    /// The day of a "YYYY-MM-DD" text, in UTC; nil when it is not one.
    public static func day(from text: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.isLenient = false
        let trimmed = text.trimmed
        guard trimmed.count == 10, let date = formatter.date(from: trimmed), formatter.string(from: date) == trimmed else { return nil }
        return date
    }

    /// "YYYY-MM-DD" of `date`, in UTC (as `day(from:)` reads it).
    public static func text(of date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    /// "+1", "0", "-2" as written in x1scan:PushPull (ASCII minus).
    static func signed(_ value: Int) -> String { value > 0 ? "+\(value)" : String(value) }

    /// `self` with the filled fields of `other` over it.
    public func merged(with other: FilmFields) -> FilmFields {
        var out = self
        if !other.brand.trimmed.isEmpty { out.brand = other.brand }
        if !other.stock.trimmed.isEmpty { out.stock = other.stock }
        if other.validBoxSpeed != nil { out.boxSpeed = other.boxSpeed }
        if other.validExposureIndex != nil { out.exposureIndex = other.exposureIndex }
        if !other.developer.trimmed.isEmpty { out.developer = other.developer }
        if other.validPushPull != nil { out.pushPull = other.pushPull }
        if !other.cameraMake.trimmed.isEmpty { out.cameraMake = other.cameraMake }
        if !other.cameraModel.trimmed.isEmpty { out.cameraModel = other.cameraModel }
        if !other.lens.trimmed.isEmpty { out.lens = other.lens }
        if !other.roll.trimmed.isEmpty { out.roll = other.roll }
        if !other.frame.trimmed.isEmpty { out.frame = other.frame }
        if other.validShotDate != nil { out.shotDate = other.shotDate }
        return out
    }

    /// The film of a FlexColor preset, when no film is given: its name, and
    /// its brand when known (lot 4's x1scan:FilmStock, completed).
    public func prefilled(stock presetStock: String?, brand presetBrand: String?) -> FilmFields {
        guard !hasFilm, let name = presetStock?.trimmed, !name.isEmpty else { return self }
        var out = self
        out.stock = name
        out.brand = presetBrand?.trimmed ?? FilmBrands.brand(of: name) ?? ""
        return out
    }

    // MARK: Keyword

    /// The root of the film keyword, in the interface's language
    /// ("Pellicule" in French, "Film" otherwise; user's decision of 2026-12-06).
    public static func keywordRoot(languages: [String] = Bundle.main.preferredLocalizations) -> String {
        languages.first?.hasPrefix("fr") == true ? "Pellicule" : "Film"
    }

    /// The roots X1 Scan writes, in every language: its keywords, replaced
    /// when the film changes; any other hierarchical keyword is kept.
    static let keywordRoots = ["Pellicule", "Film"]

    /// "Pellicule|KODAK|Portra 400" (Lightroom's separator); nil without a film.
    public func hierarchicalKeyword(root: String = FilmFields.keywordRoot()) -> String? {
        guard hasFilm else { return nil }
        return keywordLevels(root: root).joined(separator: "|")
    }

    /// The film keyword's levels, root first ("Pellicule", "KODAK", "Portra
    /// 400"); "|" inside a name becomes "/"; empty without a film.
    public func keywordLevels(root: String = FilmFields.keywordRoot()) -> [String] {
        guard hasFilm else { return [] }
        let levels: [String] = [brand.trimmed, stock.trimmed].filter { !$0.isEmpty }
            .map { $0.replacingOccurrences(of: "|", with: "/") }
        return [root] + levels
    }

    // MARK: XMP

    /// X1 Scan's own properties (prefix x1scan) and their values; empty ones left out.
    var ownProperties: [(name: String, value: String)] {
        var list: [(String, String)] = []
        func add(_ name: String, _ value: String?) {
            if let value = value?.trimmed, !value.isEmpty { list.append((name, value)) }
        }
        add("FilmBrand", brand)
        add("FilmStock", stock)
        add("FilmSpeed", validBoxSpeed.map(String.init))
        add("ExposureIndex", validExposureIndex.map(String.init))
        add("Developer", developer)
        add("PushPull", validPushPull.map(Self.signed))
        add("CameraMake", cameraMake)
        add("CameraModel", cameraModel)
        add("Lens", lens)
        add("RollNumber", roll)
        add("FrameNumber", frame)
        add("ShotDate", validShotDate)
        return list
    }

    /// The XMP elements of the fields given (X1 Scan's, then the standard
    /// ones); the hierarchical keyword is merged apart (`XMPMerge`).
    var xmpElements: [String] {
        let e = XMPPacket.escaped
        var lines: [String] = ownProperties.map { "   <x1scan:\($0.name)>\(e($0.value))</x1scan:\($0.name)>" }
        if let iso = isoSpeed {
            lines.append("   <exif:ISOSpeedRatings><rdf:Seq><rdf:li>\(iso)</rdf:li></rdf:Seq></exif:ISOSpeedRatings>")
        }
        if let day = validShotDate { lines.append("   <exif:DateTimeOriginal>\(day)</exif:DateTimeOriginal>") }
        if !roll.trimmed.isEmpty {
            lines.append("   <photoshop:TransmissionReference>\(e(roll.trimmed))</photoshop:TransmissionReference>")
        }
        if let make = fileMake { lines.append("   <tiff:Make>\(e(make))</tiff:Make>") }
        if let model = fileModel { lines.append("   <tiff:Model>\(e(model))</tiff:Model>") }
        if hasLens {
            lines.append("   <aux:Lens>\(e(lens.trimmed))</aux:Lens>")
            lines.append("   <exifEX:LensModel>\(e(lens.trimmed))</exifEX:LensModel>")
        }
        return lines
    }

    /// The properties the fields given write (those of an empty field are
    /// not listed: emptying one is found by comparing with the fields read
    /// before, `ImageMetadata.save`). The camera and lens only when given:
    /// otherwise they are the scanner's.
    var writtenProperties: [(prefix: String, name: String)] {
        var list: [(String, String)] = ownProperties.map { ("x1scan", $0.name) }
        if isoSpeed != nil { list.append(("exif", "ISOSpeedRatings")) }
        if validShotDate != nil { list.append(("exif", "DateTimeOriginal")) }
        if !roll.trimmed.isEmpty { list.append(("photoshop", "TransmissionReference")) }
        if hasCamera { list += [("tiff", "Make"), ("tiff", "Model")] }
        if hasLens { list += [("aux", "Lens"), ("exifEX", "LensModel")] }
        return list
    }

    /// The scanner's own values moved aside when the camera or lens replace
    /// them: (property replaced, X1 Scan's property that keeps it).
    static let setAside: [(standard: (prefix: String, name: String), own: String, camera: Bool)] = [
        (("tiff", "Make"), "ScannerMake", true),
        (("tiff", "Model"), "ScannerModel", true),
        (("aux", "Lens"), "Holder", false),
    ]

    /// The names of X1 Scan's film properties (`ownProperties`).
    static let ownNames: Set<String> = [
        "FilmBrand", "FilmStock", "FilmSpeed", "ExposureIndex", "Developer", "PushPull",
        "CameraMake", "CameraModel", "Lens", "RollNumber", "FrameNumber", "ShotDate",
    ]

    /// `self` with the fields of the properties `names` emptied.
    func clearing(_ names: Set<String>) -> FilmFields {
        guard !names.isEmpty else { return self }
        var out = self
        if names.contains("FilmBrand") { out.brand = "" }
        if names.contains("FilmStock") { out.stock = "" }
        if names.contains("FilmSpeed") { out.boxSpeed = nil }
        if names.contains("ExposureIndex") { out.exposureIndex = nil }
        if names.contains("Developer") { out.developer = "" }
        if names.contains("PushPull") { out.pushPull = nil }
        if names.contains("CameraMake") { out.cameraMake = "" }
        if names.contains("CameraModel") { out.cameraModel = "" }
        if names.contains("Lens") { out.lens = "" }
        if names.contains("RollNumber") { out.roll = "" }
        if names.contains("FrameNumber") { out.frame = "" }
        if names.contains("ShotDate") { out.shotDate = "" }
        return out
    }

    /// The fields read back from an XMP packet's X1 Scan properties (never
    /// from tiff:Make, which may be the scanner's).
    static func read(_ value: (String) -> String?) -> FilmFields {
        var out = FilmFields()
        out.brand = value("FilmBrand") ?? ""
        out.stock = value("FilmStock") ?? ""
        out.boxSpeed = value("FilmSpeed").flatMap { Int($0) }
        out.exposureIndex = value("ExposureIndex").flatMap { Int($0) }
        out.developer = value("Developer") ?? ""
        out.pushPull = value("PushPull").flatMap { Int($0.replacingOccurrences(of: "+", with: "")) }
        out.cameraMake = value("CameraMake") ?? ""
        out.cameraModel = value("CameraModel") ?? ""
        out.lens = value("Lens") ?? ""
        out.roll = value("RollNumber") ?? ""
        out.frame = value("FrameNumber") ?? ""
        out.shotDate = value("ShotDate") ?? ""
        return out
    }
}

extension MetadataTemplate {
    /// The template an export writes (lot 2c): `base` with the stored and the
    /// recipe's film fields over its own, and the FlexColor preset's film when no film is
    /// named; nil when there is nothing to write.
    /// `stored`: the film fields already in the image's file or sidecar
    /// (read again at export, so that a file reopened keeps them), under
    /// the recipe's.
    public static func withFilm(_ base: MetadataTemplate?, recipe: Recipe, stored: FilmFields = FilmFields(),
                                presetBrand: String? = nil) -> MetadataTemplate? {
        let own: FilmFields = base?.film ?? FilmFields()
        let film = own.merged(with: stored).merged(with: recipe.film ?? FilmFields())
            .prefilled(stock: recipe.flexColor?.filmStock, brand: presetBrand)
        guard !film.isEmpty else { return base }
        var template = base ?? MetadataTemplate(id: "film", name: "")
        template.film = film
        return template
    }
}
