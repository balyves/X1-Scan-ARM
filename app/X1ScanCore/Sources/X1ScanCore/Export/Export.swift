// SPDX-License-Identifier: MIT
import CoreGraphics
import Foundation
import X1Image

/// A file name token. The template stores the English placeholder only;
/// the app shows translated button labels.
public enum ExportToken: String, Sendable, Hashable, CaseIterable {
    case roll
    case frame
    case date
    case time
    case counter = "n"
    /// The holder's format, e.g. "6×7" (lot 2); empty when not specified.
    case holder
    /// The resolution in ppi, e.g. "2000" (lot 2); empty for a preview.
    case ppi
    /// The batch sub-folder's name (lot 2); empty without a batch sub-folder.
    case batch

    /// `{roll}`, `{frame}`, `{date}`, `{time}`, `{n}`, `{holder}`, `{ppi}`, `{batch}`.
    public var placeholder: String { "{\(rawValue)}" }

    /// Characters that already separate two parts of a name.
    static let separators: Set<Character> = ["-", "_", " ", "."]

    /// `template` without this placeholder, for a token whose value is empty,
    /// so that "X1-{roll}-{frame}" gives "X1-07", not "X1--07":
    /// - glued to other text on either side ("Scan{roll}_{frame}",
    ///   "X1-{roll}{frame}"), only the placeholder goes: it brought no
    ///   separator of its own;
    /// - otherwise the run of separators before it goes with it
    ///   ("X1 - {roll} - {frame}" gives "X1 - {frame}"), or, at the start of
    ///   the name, the run after it ("{roll}-{frame}" gives "{frame}").
    public func removed(from template: String) -> String {
        var characters = Array(template)
        let token = Array(placeholder)
        let isSeparator = { (character: Character) in Self.separators.contains(character) }
        var index = 0
        while index + token.count <= characters.count {
            guard Array(characters[index..<(index + token.count)]) == token else { index += 1; continue }
            let start = index, end = index + token.count
            let gluedBefore = start > 0 && !isSeparator(characters[start - 1])
            let gluedAfter = end < characters.count && !isSeparator(characters[end])
            var range = start..<end
            if !gluedBefore && !gluedAfter {
                var before = start
                while before > 0, isSeparator(characters[before - 1]) { before -= 1 }
                if before < start {
                    range = before..<end
                } else {
                    var after = end
                    while after < characters.count, isSeparator(characters[after]) { after += 1 }
                    range = start..<after
                }
            }
            characters.removeSubrange(range)
            index = range.lowerBound
        }
        return String(characters)
    }

    /// Inserts the placeholder into `text` at the character offset `caret`
    /// (replacing `selectionLength` characters), adding a "-" before and after
    /// where the neighbour is not already a separator. A caret out of range
    /// (or nil) inserts at the end. Returns the text and the caret after it.
    public func insert(into text: String, at caret: Int?, selectionLength: Int = 0) -> (text: String, caret: Int) {
        let characters = Array(text)
        let start = min(max(caret ?? characters.count, 0), characters.count)
        let end = min(start + max(selectionLength, 0), characters.count)
        let before = characters[..<start], after = characters[end...]
        var inserted = placeholder
        if let last = before.last, !Self.separators.contains(last) { inserted = "-" + inserted }
        if let next = after.first, !Self.separators.contains(next) { inserted += "-" }
        let result = String(before) + inserted + String(after)
        return (result, start + inserted.count)
    }
}

/// What Export writes (lot 2, step D).
public enum ExportFileType: String, Sendable, Hashable, Codable, CaseIterable {
    /// The recipe rendered into the pixels (turned, straightened, cropped).
    case tiff
    /// The pixels not turned, with the recipe as instructions for a raw
    /// developer; from a saved scan or an opened file. A positive when the
    /// conversion is active, unless `DNGContent.negative` (lot 3a).
    case dng

    public var fileExtension: String { self == .tiff ? "tif" : "dng" }
}

/// What a DNG export holds when the conversion is active (lot 3a, user's
/// decision: both, the positive by default).
public enum DNGContent: String, Sendable, Hashable, Codable, CaseIterable {
    /// The converted pixels, a linear positive (the master is not changed).
    case positive
    /// The pixels as scanned: a negative stays a negative, for a raw developer.
    case negative
}

/// The application that opens a file just exported (lot 2, step D).
public enum OpenAfterExport: String, Sendable, Hashable, Codable, CaseIterable {
    case none, photoshop, lightroom
    /// The application chosen by the user (`ExportSettings.openApplication`).
    case other
}

/// Export settings, shared by the settings panel (Output) and Settings > Export,
/// saved between launches.
public struct ExportSettings: Sendable, Hashable, Codable {
    public static let defaultTemplate = "X1-preview-{date}-{n}"
    /// Templates offered in the panel's Name menu (the current one is always listed too).
    public static let presetTemplates = [defaultTemplate, "{roll}-{frame}", "{roll}_{frame}_{date}", "{date}-{time}-{n}"]
    public static let counterDigitsRange = 1...6
    public static let frameRange = 1...99_999
    public static let counterStartRange = 0...999_999

    /// Destination folder; nil until chosen.
    public var folder: URL?
    /// File name without extension. Tokens (`ExportToken`): `{roll}` (when
    /// the roll name is empty, removed with its separators, see
    /// `ExportToken.removed(from:)`), `{frame}` (two digits at least),
    /// `{date}` (yyyy-MM-dd), `{time}`
    /// (HH-mm-ss), `{n}` (the first number free in the folder from
    /// `counterStart`, `counterDigits` digits).
    public var nameTemplate: String = ExportSettings.defaultTemplate
    /// Roll name for `{roll}`, as typed (the preview follows it live).
    public var roll: String = ""
    /// The roll name last validated (Return or leaving the field, or an export).
    public private(set) var validatedRoll: String = ""
    /// Frame number for `{frame}`, 1 to 99 999.
    public var frame: Int = 1 {
        didSet { frame = Self.clamp(frame, Self.frameRange) }
    }
    /// Adds 1 to `frame` after each successful export.
    public var incrementsFrame = true
    /// First value tried for `{n}`, 0 to 999 999.
    public var counterStart: Int = 1 {
        didSet { counterStart = Self.clamp(counterStart, Self.counterStartRange) }
    }
    /// Pixel layout of the TIFF. Changing it selects that format's default
    /// compression (ZIP in 16 bits, LZW in 8 bits).
    public var format: TIFFFormat = .rgb16 {
        didSet { if format != oldValue { compression = Self.defaultCompression(for: format) } }
    }
    public var compression: TIFFCompression = .deflate
    /// After a scan, a raw TIFF (16 bits, linear, the master's pixels) beside
    /// the master DNG (Settings > Export). Off by default.
    public var savesRawTIFF = false
    /// The scanner's owner, written in each master (EXIF CameraOwnerName, XMP
    /// aux:OwnerName); empty by default: nothing written.
    public var scannerOwner = ""
    /// TIFF (default) or DNG.
    public var fileType: ExportFileType = .tiff
    /// Opened after each export; none by default.
    public var openAfterExport: OpenAfterExport = .none
    /// The application for `.other`, remembered.
    public var openApplication: URL?
    /// After each saved scan, the export too (as Export would write it). Off by default.
    public var exportsAfterScan = false
    /// What a DNG holds when the conversion is active; the positive by default.
    public var dngContent: DNGContent = .positive

    public static func defaultCompression(for format: TIFFFormat) -> TIFFCompression {
        format.bitsPerSample == 16 ? .deflate : .lzw
    }

    /// Digits of `{n}`, 1 to 6.
    public var counterDigits: Int = 3 {
        didSet { counterDigits = Self.clamp(counterDigits, Self.counterDigitsRange) }
    }

    /// How a batch sub-folder is named.
    public enum BatchNaming: String, Sendable, Hashable, Codable, CaseIterable {
        /// `batchName`, as typed (sanitised).
        case name
        /// The day of the file, yyyy-MM-dd.
        case date
    }
    /// Files go into a sub-folder of `folder`, one per batch (lot 2), created
    /// with the first file. Off by default.
    public var usesBatchFolder = false
    public var batchNaming: BatchNaming = .name
    /// The batch's name for `.name`; an empty name uses the date.
    public var batchName: String = ""

    /// The batch sub-folder's name at `date`, nil without one.
    public func batchFolderName(date: Date, calendar: Calendar = .current) -> String? {
        guard usesBatchFolder else { return nil }
        if batchNaming == .name, let name = ExportService.sanitizedFileName(batchName) { return name }
        return ExportService.day(date, calendar: calendar)
    }

    /// Where new files go at `date`: `folder`, or its batch sub-folder.
    public func destination(date: Date, calendar: Calendar = .current) -> URL? {
        guard let folder else { return nil }
        return batchFolderName(date: date, calendar: calendar).map { folder.appending(path: $0, directoryHint: .isDirectory) }
            ?? folder
    }

    /// Return pressed or the roll field left: passing to another roll puts
    /// the frame back to 1. Typing alone, or validating the same name, does not.
    public mutating func validateRoll() {
        guard needsRollValidation else { return }
        validatedRoll = roll
        frame = 1
    }

    /// The roll name was edited and not validated yet.
    public var needsRollValidation: Bool { roll != validatedRoll }

    /// The frame set by hand (stepper, field): a roll name typed before is
    /// validated first, so that the frame chosen for it is kept.
    public mutating func setFrame(_ value: Int) {
        validateRoll()
        frame = value
    }

    /// These settings as an export would use them (roll validated).
    public var validated: ExportSettings {
        var copy = self
        copy.validateRoll()
        return copy
    }

    static func clamp(_ value: Int, _ range: ClosedRange<Int>) -> Int {
        min(max(value, range.lowerBound), range.upperBound)
    }

    public init(folder: URL? = nil, nameTemplate: String = ExportSettings.defaultTemplate) {
        self.folder = folder
        self.nameTemplate = nameTemplate
    }

    private enum CodingKeys: String, CodingKey {
        case folder, nameTemplate, format, compression, roll, validatedRoll, frame, incrementsFrame, counterStart, counterDigits
        case savesRawTIFF, usesBatchFolder, batchNaming, batchName, scannerOwner
        case fileType, openAfterExport, openApplication, exportsAfterScan, dngContent
        case baseName  // step 2: `<baseName>-<date>-<nnn>.tif`
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        folder = try container.decodeIfPresent(URL.self, forKey: .folder)
        if let template = try container.decodeIfPresent(String.self, forKey: .nameTemplate) {
            // Step 2b also accepted the French token {heure}; the template now stores English tokens only.
            nameTemplate = template.replacingOccurrences(of: "{heure}", with: ExportToken.time.placeholder)
        } else if let base = try container.decodeIfPresent(String.self, forKey: .baseName),
                  let clean = ExportService.sanitizedFileName(base) {
            nameTemplate = clean + "-{date}-{n}"
        }  // an empty step 2 base meant the default name
        format = (try container.decodeIfPresent(String.self, forKey: .format)).flatMap(TIFFFormat.init(rawValue:)) ?? .rgb16
        compression = (try container.decodeIfPresent(String.self, forKey: .compression))
            .flatMap(TIFFCompression.init(rawValue:)) ?? Self.defaultCompression(for: format)
        roll = try container.decodeIfPresent(String.self, forKey: .roll) ?? ""
        validatedRoll = try container.decodeIfPresent(String.self, forKey: .validatedRoll) ?? roll
        frame = Self.clamp(try container.decodeIfPresent(Int.self, forKey: .frame) ?? 1, Self.frameRange)
        incrementsFrame = try container.decodeIfPresent(Bool.self, forKey: .incrementsFrame) ?? true
        counterStart = Self.clamp(try container.decodeIfPresent(Int.self, forKey: .counterStart) ?? 1,
                                  Self.counterStartRange)
        counterDigits = Self.clamp(try container.decodeIfPresent(Int.self, forKey: .counterDigits) ?? 3,
                                   Self.counterDigitsRange)
        savesRawTIFF = try container.decodeIfPresent(Bool.self, forKey: .savesRawTIFF) ?? false
        usesBatchFolder = try container.decodeIfPresent(Bool.self, forKey: .usesBatchFolder) ?? false
        batchNaming = (try container.decodeIfPresent(String.self, forKey: .batchNaming)).flatMap(BatchNaming.init(rawValue:)) ?? .name
        batchName = try container.decodeIfPresent(String.self, forKey: .batchName) ?? ""
        scannerOwner = try container.decodeIfPresent(String.self, forKey: .scannerOwner) ?? ""
        fileType = (try container.decodeIfPresent(String.self, forKey: .fileType)).flatMap(ExportFileType.init(rawValue:)) ?? .tiff
        openAfterExport = (try container.decodeIfPresent(String.self, forKey: .openAfterExport))
            .flatMap(OpenAfterExport.init(rawValue:)) ?? .none
        openApplication = try container.decodeIfPresent(URL.self, forKey: .openApplication)
        exportsAfterScan = try container.decodeIfPresent(Bool.self, forKey: .exportsAfterScan) ?? false
        dngContent = (try container.decodeIfPresent(String.self, forKey: .dngContent)).flatMap(DNGContent.init(rawValue:)) ?? .positive
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(folder, forKey: .folder)
        try container.encode(nameTemplate, forKey: .nameTemplate)
        try container.encode(format.rawValue, forKey: .format)
        try container.encode(compression.rawValue, forKey: .compression)
        try container.encode(roll, forKey: .roll)
        try container.encode(validatedRoll, forKey: .validatedRoll)
        try container.encode(frame, forKey: .frame)
        try container.encode(incrementsFrame, forKey: .incrementsFrame)
        try container.encode(counterStart, forKey: .counterStart)
        try container.encode(counterDigits, forKey: .counterDigits)
        try container.encode(savesRawTIFF, forKey: .savesRawTIFF)
        try container.encode(usesBatchFolder, forKey: .usesBatchFolder)
        try container.encode(batchNaming.rawValue, forKey: .batchNaming)
        try container.encode(batchName, forKey: .batchName)
        try container.encode(scannerOwner, forKey: .scannerOwner)
        try container.encode(fileType.rawValue, forKey: .fileType)
        try container.encode(openAfterExport.rawValue, forKey: .openAfterExport)
        try container.encodeIfPresent(openApplication, forKey: .openApplication)
        try container.encode(exportsAfterScan, forKey: .exportsAfterScan)
        try container.encode(dngContent.rawValue, forKey: .dngContent)
    }
}

/// What a file name is made of besides the settings (lot 2).
public struct NameContext: Sendable, Hashable {
    /// `{holder}`: the holder's format, e.g. "6×7"; empty when not specified.
    public var holder: String
    /// `{ppi}`: the resolution; nil for a preview.
    public var ppi: Int?

    public init(holder: String = "", ppi: Int? = nil) {
        self.holder = holder
        self.ppi = ppi
    }
}

public enum ExportError: Error, Hashable, CustomStringConvertible {
    case noFolder
    case noImage
    case folderMissing(String)
    case write(String)
    /// Not enough space on the disk (lot 2, step C).
    case diskFull(String)
    /// The folder cannot be written to: permissions, a read-only volume, or
    /// a network volume that is not reachable (lot 2, step C).
    case folderUnwritable(String)

    /// An error of the file system while writing: a full disk and a folder
    /// that cannot be written to (or a network volume gone) get their own
    /// cases, anything else is `.write`.
    public init(writing error: any Error) {
        let detail = error.localizedDescription
        let ns = error as NSError
        var codes: [Int32] = []
        if ns.domain == NSPOSIXErrorDomain { codes.append(Int32(ns.code)) }
        if let underlying = ns.userInfo[NSUnderlyingErrorKey] as? NSError, underlying.domain == NSPOSIXErrorDomain {
            codes.append(Int32(underlying.code))
        }
        if ns.domain == NSCocoaErrorDomain {
            switch ns.code {
            case NSFileWriteOutOfSpaceError: self = .diskFull(detail); return
            case NSFileWriteNoPermissionError, NSFileWriteVolumeReadOnlyError: self = .folderUnwritable(detail); return
            default: break
            }
        }
        self = codes.lazy.compactMap { Self(code: $0, detail: detail) }.first ?? .write(detail)
    }

    /// A POSIX error (`errno`) while writing.
    public init(errno code: Int32) {
        let detail = String(cString: strerror(code))
        self = Self(code: code, detail: detail) ?? .write(detail)
    }

    private init?(code: Int32, detail: String) {
        switch code {
        case ENOSPC, EDQUOT: self = .diskFull(detail)
        case EACCES, EPERM, EROFS, ENOTCONN, EHOSTDOWN, EHOSTUNREACH, ENETDOWN, ENETUNREACH, ETIMEDOUT, ESTALE, ENXIO,
             ENOTSUP, EOPNOTSUPP:
            self = .folderUnwritable(detail)
        default: return nil
        }
    }

    public var description: String {
        switch self {
        case .noFolder: "no export folder"
        case .noImage: "no image to export"
        case .folderMissing(let path): "folder not found: \(path)"
        case .write(let detail): "could not write the file: \(detail)"
        case .diskFull(let detail): "the disk is full: \(detail)"
        case .folderUnwritable(let detail): "the folder cannot be written to: \(detail)"
        }
    }
}

/// The mark of a file written in discovery mode (lot A, step C): a suffix in
/// its name, a TIFF description and `"sample": true` in its recipe, so that a
/// sample is never taken for a scan. No personal data.
public struct SampleMark: Sendable, Hashable {
    /// Before the extension: "X1-preview-2026-11-20-001_sample.tif".
    public var suffix: String
    public static let defaultSuffix = "_sample"
    /// The TIFF ImageDescription of a sample (metadata, in English in every language).
    public static let description = "X1 Scan discovery mode sample: synthetic image, not a scan."

    public init(suffix: String) {
        let cleaned = ExportService.sanitizedFileName(suffix) ?? Self.defaultSuffix
        self.suffix = cleaned
    }
}

/// Writes the corrected preview as a 16-bit RGB TIFF: linear, no profile,
/// no curve (decisions.md, version 1). Never overwrites a file.
public enum ExportService {
    /// `name` with characters that cannot appear in a file name replaced and
    /// surrounding spaces and dots removed; nil when nothing is left.
    public static func sanitizedFileName(_ name: String) -> String? {
        let forbidden = CharacterSet(charactersIn: "/:\\").union(.controlCharacters)
        let cleaned = String(name.unicodeScalars.map { forbidden.contains($0) ? "-" : Character($0) })
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "."))
        return cleaned.isEmpty ? nil : cleaned
    }

    /// The file name for `settings` at `date`, with the first counter whose
    /// file does not exist (from `counterStart`, or `minimumCounter` if
    /// higher: the counter remembered for the folder). Without `{n}`, the
    /// plain name is used if free, then `-2`, `-3`… (with `counterDigits`
    /// digits) are added. A token whose value is empty (`{roll}`, `{holder}`,
    /// `{ppi}`, `{batch}`) is removed with its separators first; an empty
    /// result uses the default template.
    /// `fileExtension`: "tif" for an export, "dng" for a master.
    public static func fileName(settings: ExportSettings, date: Date, calendar: Calendar = .current,
                                context: NameContext = NameContext(), minimumCounter: Int? = nil,
                                suffix: String = "", fileExtension: String = "tif",
                                exists: (String) -> Bool) -> String {
        fileNameChoice(settings: settings, date: date, calendar: calendar, context: context,
                       minimumCounter: minimumCounter, suffix: suffix, fileExtension: fileExtension, exists: exists).name
    }

    /// `fileName`, and the value `{n}` took (nil without `{n}`).
    public static func fileNameChoice(settings: ExportSettings, date: Date, calendar: Calendar = .current,
                                      context: NameContext = NameContext(), minimumCounter: Int? = nil,
                                      suffix: String = "", fileExtension: String = "tif",
                                      exists: (String) -> Bool) -> (name: String, counter: Int?) {
        let parts = calendar.dateComponents([.hour, .minute, .second], from: date)
        let time = String(format: "%02d-%02d-%02d", parts.hour ?? 0, parts.minute ?? 0, parts.second ?? 0)
        let frame = padded(settings.frame, 2)
        // Free text last: a roll, holder or batch name that contains a token is kept as typed.
        let free: [(ExportToken, String)] = [
            (.roll, settings.roll), (.holder, context.holder), (.batch, settings.batchFolderName(date: date, calendar: calendar) ?? ""),
        ]
        let ppi = context.ppi.map(String.init) ?? ""
        // An empty value takes its separator with it ("X1--07" would look like a gap).
        func name(_ template: String) -> String? {
            var template = template
            for (token, value) in free + [(.ppi, ppi)] where value.allSatisfy(\.isWhitespace) {
                template = token.removed(from: template)
            }
            var text = template
                .replacingOccurrences(of: ExportToken.frame.placeholder, with: frame)
                .replacingOccurrences(of: ExportToken.date.placeholder, with: day(date, calendar: calendar))
                .replacingOccurrences(of: ExportToken.time.placeholder, with: time)
                .replacingOccurrences(of: ExportToken.ppi.placeholder, with: ppi)
            for (token, value) in free {
                text = text.replacingOccurrences(of: token.placeholder, with: value)
            }
            return sanitizedFileName(text)
        }
        let counter = ExportToken.counter.placeholder
        // Checked with a sample number, so that a template made of {n} alone still counts as a name.
        let template = name(settings.nameTemplate.replacingOccurrences(of: counter, with: "1")) != nil
            ? settings.nameTemplate : ExportSettings.defaultTemplate
        let hasCounter = template.contains(counter)
        let digits = settings.counterDigits
        var number = hasCounter ? max(settings.counterStart, minimumCounter ?? 0) : 1
        while true {
            let formatted = padded(number, digits)
            let candidate: String
            if hasCounter {
                candidate = name(template.replacingOccurrences(of: counter, with: formatted))! + suffix + "." + fileExtension
            } else {
                candidate = name(template)! + (number == 1 ? "" : "-" + formatted) + suffix + "." + fileExtension
            }
            if !exists(candidate) { return (candidate, hasCounter ? number : nil) }
            number += 1
        }
    }

    /// "yyyy-MM-dd".
    static func day(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// Creates the batch sub-folder of `destination` if needed (its parent,
    /// the export folder, must exist: a missing folder is never recreated).
    static func prepare(_ destination: URL, settings: ExportSettings, fileManager: FileManager) throws(ExportError) {
        var isDirectory: ObjCBool = false
        if fileManager.fileExists(atPath: destination.path, isDirectory: &isDirectory), isDirectory.boolValue { return }
        guard let folder = settings.folder, destination.standardizedFileURL != folder.standardizedFileURL,
              fileManager.fileExists(atPath: folder.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            throw .folderMissing(destination.path)
        }
        do {
            try fileManager.createDirectory(at: destination, withIntermediateDirectories: false)
        } catch {
            throw ExportError(writing: error)
        }
    }

    /// The TIFF bytes for `image` with the format and compression of
    /// `settings`: 16 bits raw and linear without profile; 8 bits with the
    /// sRGB curve and an sRGB profile (grey: the grey profile with the sRGB
    /// curve). Provisional until the IT8 input profile (docs/decisions.md).
    public static func tiffData(for image: PreviewImage, settings: ExportSettings, resolution: Int = 72) -> Data {
        tiffData(for: image.exportImage, settings: settings, resolution: resolution)
    }

    /// The TIFF bytes for any RGB image (the preview or scan with its recipe applied).
    /// `writesDevice`: TIFF Make and Model as in the master (`DNGMetadata`),
    /// or those of `camera`'s film fields when they name the camera (lot 2c).
    /// `converted` (lot 3a, user's decision of 2026-11-29): a converted image's
    /// 16-bit linear formats carry ColorSync's linear profile (sRGB linear,
    /// linear grey), so that an image editor shows them as X1 Scan does; the
    /// scanner's raw values (not converted) stay without a profile (lot 2).
    public static func tiffData(for image: RGB16Image, settings: ExportSettings, resolution: Int = 72,
                                description: String? = nil, xmp: Data? = nil, writesDevice: Bool = false,
                                camera: FilmFields? = nil, converted: Bool = false) -> Data {
        let profile: Data? = switch settings.format {
        case .rgb8: ExportService.srgbProfile
        case .gray8: ICCProfiles.graySRGB
        case .rgb16: converted ? ExportService.linearSRGBProfile : nil
        case .gray16: converted ? ExportService.linearGrayProfile : nil
        }
        return TIFFWriter.data(for: image, format: settings.format, compression: settings.compression,
                               iccProfile: profile, resolution: resolution, description: description, xmp: xmp,
                               make: writesDevice ? deviceNames(camera).make : nil,
                               model: writesDevice ? deviceNames(camera).model : nil)
    }

    /// The TIFF Make and Model of an export: the camera of the film fields
    /// when given (either alone replaces the scanner), otherwise the scanner's.
    static func deviceNames(_ camera: FilmFields?) -> (make: String?, model: String?) {
        guard let camera, camera.hasCamera else { return (DNGMetadata.make, DNGMetadata.model) }
        // Transliterated as in a DNG export, so that both formats name the camera alike.
        return (camera.fileMake.map(DNGMetadata.asciiName), camera.fileModel.map(DNGMetadata.asciiName))
    }

    /// ColorSync's linear sRGB profile (the screen's colour space, `DisplayImage`).
    static let linearSRGBProfile: Data? = CGColorSpace(name: CGColorSpace.linearSRGB)?.copyICCData() as Data?
    /// ColorSync's linear grey profile.
    static let linearGrayProfile: Data? = CGColorSpace(name: CGColorSpace.linearGray)?.copyICCData() as Data?

    /// ColorSync's sRGB profile. 8 bits is never written without it: if it were
    /// missing, that would be a broken system, not a choice.
    static let srgbProfile: Data = {
        guard let data = CGColorSpace(name: CGColorSpace.sRGB)?.copyICCData() as Data? else {
            preconditionFailure("ColorSync has no sRGB profile")
        }
        return data
    }()

    /// `value` in decimal, with leading zeros up to `digits` digits.
    static func padded(_ value: Int, _ digits: Int) -> String {
        let text = String(value)
        return String(repeating: "0", count: max(digits - text.count, 0)) + text
    }

    /// The name the next export would get, for the settings panel.
    /// Same rules as `export`: a version of `master` if given, and a name
    /// counts as taken when the image or (`withRecipe`) its recipe exists,
    /// in the batch sub-folder when there is one.
    public static func nextFileName(settings: ExportSettings, date: Date = Date(), versionOf master: URL? = nil,
                                    withRecipe: Bool = false, sample: SampleMark? = nil,
                                    context: NameContext = NameContext(), minimumCounter: Int? = nil,
                                    fileExtension: String = "tif", fileManager: FileManager = .default) -> String {
        let folder = master?.deletingLastPathComponent() ?? settings.destination(date: date)
        let taken = isTaken(in: folder, withRecipe: withRecipe, fileManager: fileManager)
        return master.map { versionFileName(of: $0, fileExtension: fileExtension, exists: taken) }
            ?? fileName(settings: settings, date: date, context: context, minimumCounter: minimumCounter,
                        suffix: sample?.suffix ?? "", fileExtension: fileExtension, exists: taken)
    }

    /// A file name is taken in `folder` when the image exists, or its recipe (`withRecipe`).
    static func isTaken(in folder: URL?, withRecipe: Bool, fileManager: FileManager) -> (String) -> Bool {
        { name in
            guard let folder else { return false }
            let url = folder.appending(path: name)
            return fileManager.fileExists(atPath: url.path)
                || (withRecipe && fileManager.fileExists(atPath: Recipe.fileURL(forImage: url).path))
        }
    }

    /// `exportFile`, returning the URL only.
    public static func export(_ image: PreviewImage?, settings: ExportSettings, date: Date = Date(),
                              resolution: Int = 72, recipe: Recipe? = nil, applyRecipe: Bool = false,
                              pixelAspectRatio: Double = 1, versionOf master: URL? = nil, sample: SampleMark? = nil,
                              context: NameContext = NameContext(), minimumCounter: Int? = nil,
                              fileManager: FileManager = .default) throws(ExportError) -> URL {
        try exportFile(image, settings: settings, date: date, resolution: resolution, recipe: recipe,
                       applyRecipe: applyRecipe, pixelAspectRatio: pixelAspectRatio, versionOf: master, sample: sample,
                       context: context, minimumCounter: minimumCounter, fileManager: fileManager).url
    }

    /// Writes `image` into the settings' folder (its batch sub-folder when
    /// there is one, created with the first file) and returns the file's URL
    /// and the value `{n}` took. `resolution`: pixels per inch written in the
    /// file (72 for a preview, the scan's resolution for a scan). With a
    /// `recipe`, its JSON file is written next to the image
    /// (`<name>.x1recipe.json`); `applyRecipe` renders the recipe into the
    /// pixels (Export). `versionOf`: the master this export is made from;
    /// the file is then `<master>_v1.tif`, `_v2`… next to it, and never
    /// replaces the master or another version. `writesDevice`: TIFF Make and
    /// Model as in the master (an export from the app's scanner, user's tests
    /// of 2026-11-28). `conversion` (lot 3a): applied after the geometry, as
    /// the screen shows it (docs/decisions.md, "Order of operations").
    public static func exportFile(_ image: PreviewImage?, settings: ExportSettings, date: Date = Date(),
                                  resolution: Int = 72, recipe: Recipe? = nil, applyRecipe: Bool = false,
                                  pixelAspectRatio: Double = 1, versionOf master: URL? = nil, sample: SampleMark? = nil,
                                  context: NameContext = NameContext(), minimumCounter: Int? = nil, xmp: Data? = nil,
                                  writesDevice: Bool = false, camera: FilmFields? = nil, conversion: ConversionParameters = .off,
                                  progress: (@Sendable (Double) -> Void)? = nil,
                                  fileManager: FileManager = .default) throws(ExportError) -> (url: URL, counter: Int?) {
        guard let folder = master?.deletingLastPathComponent() ?? settings.destination(date: date) else { throw .noFolder }
        // An incomplete image is never exported (user's decision of 2026-11-25; Export is disabled then).
        guard let image, image.height > 0, image.isComplete else { throw .noImage }
        if master == nil {
            try prepare(folder, settings: settings, fileManager: fileManager)
        } else {
            var isDirectory: ObjCBool = false
            guard fileManager.fileExists(atPath: folder.path, isDirectory: &isDirectory), isDirectory.boolValue else {
                throw .folderMissing(folder.path)
            }
        }
        let taken = isTaken(in: folder, withRecipe: recipe != nil, fileManager: fileManager)
        // A version of a sample's master keeps the master's name, suffix included.
        let choice: (name: String, counter: Int?) = master.map { (versionFileName(of: $0, exists: taken), nil) }
            ?? fileNameChoice(settings: settings, date: date, context: context, minimumCounter: minimumCounter,
                              suffix: sample?.suffix ?? "", exists: taken)
        let url = folder.appending(path: choice.name)
        let geometry = if let recipe, applyRecipe {
            RecipeRenderer.render(image.exportImage, pixelAspectRatio: pixelAspectRatio, recipe: recipe)
        } else {
            image.exportImage
        }
        progress?(0.4)
        let pixels = Conversion.render(geometry, parameters: conversion)
        progress?(0.6)
        // The recipe first: an image is never left on disk without its recipe.
        // If a file appeared in between, fail rather than replace it (cannot be combined with .atomic).
        let recipeURL = recipe.map { _ in Recipe.fileURL(forImage: url) }
        do {
            if var recipe, let recipeURL {
                recipe.sample = sample != nil
                try recipe.jsonData().write(to: recipeURL, options: .withoutOverwriting)
            }
        } catch {
            throw ExportError(writing: error)
        }
        do {
            let data = tiffData(for: pixels, settings: settings, resolution: resolution,
                                description: sample.map { _ in SampleMark.description }, xmp: xmp, writesDevice: writesDevice, camera: camera,
                                converted: conversion.mode != .off)
            progress?(0.8)
            try data.write(to: url, options: .withoutOverwriting)
        } catch {
            if let recipeURL { try? fileManager.removeItem(at: recipeURL) }
            removePartial(url, after: error, fileManager: fileManager)
            throw ExportError(writing: error)
        }
        return (url, choice.counter)
    }

    /// A file left half written by a failed write is removed, unless the
    /// failure was that the file existed already (then it is not ours).
    static func removePartial(_ url: URL, after error: any Error, fileManager: FileManager) {
        if (error as? CocoaError)?.code == .fileWriteFileExists { return }
        try? fileManager.removeItem(at: url)
    }

    /// `<master>_v1.tif`, `_v2.dng`…: the first version number free for
    /// every type (a TIFF and a DNG version never share a number: they would
    /// share a recipe).
    public static func versionFileName(of master: URL, fileExtension: String = "tif",
                                       exists: (String) -> Bool) -> String {
        let stem = master.deletingPathExtension().lastPathComponent
        var number = 1
        while ExportFileType.allCases.contains(where: { exists("\(stem)_v\(number).\($0.fileExtension)") }) { number += 1 }
        return "\(stem)_v\(number).\(fileExtension)"
    }

    /// Writes a DNG version of `master` next to it: the scan's pixels as in
    /// the master (not turned), its metadata, the recipe as instructions for
    /// a raw developer (`DevelopInstructions`), and its recipe file. The
    /// master is never touched; nothing is overwritten.
    public static func exportDNG(_ image: RGB16Image, info: MasterInfo, recipe: Recipe, versionOf master: URL,
                                 sample: SampleMark? = nil, template: MetadataTemplate? = nil, timeZone: TimeZone = .current,
                                 conversion: ConversionParameters = .off, progress: (@Sendable (Double) -> Void)? = nil,
                                 fileManager: FileManager = .default) throws(ExportError) -> URL {
        let folder = master.deletingLastPathComponent()
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(atPath: folder.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            throw .folderMissing(folder.path)
        }
        let taken = isTaken(in: folder, withRecipe: true, fileManager: fileManager)
        let url = folder.appending(path: versionFileName(of: master, fileExtension: "dng", exists: taken))
        try writeDNG(image, to: url, info: info, recipe: recipe, sample: sample, template: template, timeZone: timeZone,
                     conversion: conversion, progress: progress, fileManager: fileManager)
        return url
    }

    /// Writes a DNG in the export folder, named by the name template (lot
    /// 3a: an opened file is only read, its export goes to the export folder).
    public static func exportDNG(_ image: RGB16Image, info: MasterInfo, recipe: Recipe, settings: ExportSettings,
                                 date: Date, context: NameContext = NameContext(), minimumCounter: Int? = nil,
                                 sample: SampleMark? = nil, template: MetadataTemplate? = nil, timeZone: TimeZone = .current,
                                 conversion: ConversionParameters = .off, progress: (@Sendable (Double) -> Void)? = nil,
                                 fileManager: FileManager = .default) throws(ExportError) -> (url: URL, counter: Int?) {
        guard let folder = settings.destination(date: date) else { throw .noFolder }
        try prepare(folder, settings: settings, fileManager: fileManager)
        let taken = isTaken(in: folder, withRecipe: true, fileManager: fileManager)
        let choice = fileNameChoice(settings: settings, date: date, context: context, minimumCounter: minimumCounter,
                                    suffix: sample?.suffix ?? "", fileExtension: "dng", exists: taken)
        let url = folder.appending(path: choice.name)
        try writeDNG(image, to: url, info: info, recipe: recipe, sample: sample, template: template, timeZone: timeZone,
                     conversion: conversion, progress: progress, fileManager: fileManager)
        return (url, choice.counter)
    }

    /// EXIF's lens model of a DNG export: the camera's lens from the film
    /// fields (lot 2c), otherwise the holder.
    static func lensModel(_ info: MasterInfo, _ template: MetadataTemplate?) -> String? {
        if let film = template?.film, film.hasLens { return film.lens.trimmed }
        return info.lens
    }

    /// The DNG and its recipe. `conversion` off: the pixels as scanned (a
    /// negative stays a negative, for a raw developer). Otherwise (lot 3a):
    /// the pixels converted to a linear positive; the geometry stays an
    /// instruction in both cases.
    static func writeDNG(_ image: RGB16Image, to url: URL, info: MasterInfo, recipe: Recipe, sample: SampleMark?,
                         template: MetadataTemplate?, timeZone: TimeZone, conversion: ConversionParameters,
                         progress: (@Sendable (Double) -> Void)? = nil, fileManager: FileManager) throws(ExportError) {
        let pixels = Conversion.render(image, parameters: conversion)
        progress?(0.4)
        let develop = DevelopInstructions(recipe: recipe, width: pixels.width, height: pixels.height)
        var metadata = DNGMetadata(software: info.software, date: info.date, timeZone: timeZone,
                                   resolution: info.resolution, xmp: XMPPacket.master(info, develop: develop, template: template, timeZone: timeZone),
                                   description: sample.map { _ in SampleMark.description }, lensModel: Self.lensModel(info, template),
                                   ownerName: info.owner?.trimmingCharacters(in: .whitespacesAndNewlines))
        metadata.orientation = UInt16(develop.orientation)
        if let film = template?.film, film.hasCamera {
            // The camera of the film fields as the DNG's make and model (lot 2c); its colour matrix stays the scanner's.
            metadata.cameraMake = film.fileMake ?? ""
            metadata.cameraModel = film.fileModel ?? ""
        }
        // A positive rendered by X1 Scan: no tone curve added on top by a raw developer.
        metadata.linearToneCurve = conversion.mode != .off
        let dng = DNGWriter.data(for: pixels, metadata: metadata)
        progress?(0.8)
        // The recipe first: a file is never left on disk without its recipe.
        var recipe = recipe
        recipe.sample = sample != nil
        // A positive DNG holds the conversion already: its recipe says a positive,
        // not converted again, so that opening it shows what was exported.
        if conversion.mode != .off { recipe.conversion = ConversionSettings(filmType: .positive, enabled: false) }
        let recipeURL = Recipe.fileURL(forImage: url)
        do {
            try recipe.jsonData().write(to: recipeURL, options: .withoutOverwriting)
        } catch {
            throw ExportError(writing: error)
        }
        do {
            try dng.write(to: url, options: .withoutOverwriting)
        } catch {
            try? fileManager.removeItem(at: recipeURL)
            removePartial(url, after: error, fileManager: fileManager)
            throw ExportError(writing: error)
        }
    }
}
