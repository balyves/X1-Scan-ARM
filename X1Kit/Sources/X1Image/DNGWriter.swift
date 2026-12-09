// SPDX-License-Identifier: MIT
//
// This product includes DNG technology under license by Adobe.
// (Notice required by Adobe's DNG Specification patent license, which covers
// any software that reads or writes DNG files: docs/decisions.md, "Master DNG".)
import Foundation

/// What a DNG says about itself besides its pixels. No serial number field
/// exists on purpose: a master never carries one (CLAUDE.md, rule 2).
public struct DNGMetadata: Sendable, Hashable {
    /// TIFF Make: the software that made the file, not a camera maker.
    public static let make = "X1 Scan"
    /// TIFF Model: the scanner's model name, without maker logo or profile.
    public static let model = "Flextight X1"
    /// DNG UniqueCameraModel: names the provisional colour matrix below.
    public static let uniqueCameraModel = "X1 Scan Flextight X1"
    /// DNG ProfileName of the provisional matrix (shown as the embedded profile).
    public static let profileName = "X1 Scan provisional (linear sRGB primaries)"

    /// TIFF Software, e.g. "X1 Scan 0.2".
    public var software: String
    /// TIFF DateTime, written in `timeZone`.
    public var date: Date
    public var timeZone: TimeZone
    /// Pixels per inch (XResolution / YResolution).
    public var resolution: Int
    /// A complete XMP packet (UTF-8), written in tag 700; nil for none.
    public var xmp: Data?
    /// TIFF ImageDescription (ASCII), only when given (discovery mode's samples).
    public var description: String?
    /// EXIF LensModel (ASCII, in an EXIF IFD), only when given: the holder, so
    /// that raw developers show it in their Lens field (user's request of
    /// 2026-11-26). Characters outside ASCII are transliterated ("×" → "x").
    public var lensModel: String?
    /// EXIF CameraOwnerName (ASCII, in the EXIF IFD), only when given: the
    /// scanner's owner as set in Settings (user's request of 2026-11-26).
    public var ownerName: String?
    /// TIFF Make and Model of an export whose film fields name the camera
    /// (X1 Scan lot 2c): when either is set they replace the scanner's, an
    /// empty or missing one left out; UniqueCameraModel stays the scanner's.
    /// Nil for a master.
    public var cameraMake: String?
    public var cameraModel: String?
    /// TIFF Orientation, 1...8 (an export's instruction; the master's is 1).
    public var orientation: UInt16 = 1
    /// A linear ProfileToneCurve (lot 3a, user's decision of 2026-11-29): for a
    /// positive already rendered by X1 Scan, so that a raw developer does not
    /// add its default tone curve. Off for a master (a negative to develop).
    public var linearToneCurve = false

    /// `text` as written in a DNG's ASCII tags (accents removed, "×" as "x",
    /// anything else outside ASCII as "?"): the same names in a TIFF export.
    public static func asciiName(_ text: String) -> String { IFDBuilder.transliterated(text) }

    public init(software: String, date: Date, timeZone: TimeZone = .current, resolution: Int, xmp: Data? = nil,
                description: String? = nil, lensModel: String? = nil, ownerName: String? = nil) {
        self.software = software
        self.date = date
        self.timeZone = timeZone
        self.resolution = resolution
        self.xmp = xmp
        self.description = description
        self.lensModel = lensModel
        self.ownerName = ownerName
    }
}

/// Writes a linear DNG (DNG 1.4): one full-resolution image in IFD 0,
/// LinearRaw, RGB, 16 bits per sample, in 256 × 256 tiles compressed with
/// lossless JPEG (DNG compression 7, as cameras write it; ImageIO, hence
/// Preview, does not read Deflate in a DNG). The bytes depend only on the
/// inputs. Documented in docs/decisions.md ("Master DNG").
public enum DNGWriter {
    public static let tileSize = 256

    /// DNG ColorMatrix1: XYZ (D65) to linear sRGB (IEC 61966-2-1), so that the
    /// scanner's values are read as linear sRGB, with no white balance
    /// (AsShotNeutral 1 1 1). [hypothesis] Provisional: the X1's primaries are
    /// unknown; the input profile replaces it in lot 2b (docs/decisions.md).
    public static let colorMatrix1: [Double] = [
        3.240_454_2, -1.537_138_5, -0.498_531_4,
        -0.969_266_0, 1.876_010_8, 0.041_556_0,
        0.055_643_4, -0.204_025_9, 1.057_225_2,
    ]
    /// Denominator of the SRATIONAL values of `colorMatrix1`.
    static let matrixDenominator: Int32 = 10_000_000

    public static func data(for image: RGB16Image, metadata: DNGMetadata) -> Data {
        precondition(image.width > 0 && image.height > 0, "empty image")
        let tiles = compressedTiles(of: image)
        var ifd = IFDBuilder()
        ifd.long(254, 0)                                             // NewSubFileType: main image
        ifd.long(256, UInt32(image.width))                           // ImageWidth
        ifd.long(257, UInt32(image.height))                          // ImageLength
        ifd.shorts(258, [16, 16, 16])                                // BitsPerSample
        ifd.short(259, 7)                                            // Compression: lossless JPEG
        ifd.short(262, 34_892)                                       // PhotometricInterpretation: LinearRaw
        if let description = metadata.description { ifd.ascii(270, description) }  // ImageDescription
        if metadata.cameraMake != nil || metadata.cameraModel != nil {
            // The camera of the film fields; the colour matrix stays named after the scanner (50708).
            if let make = metadata.cameraMake, !make.isEmpty { ifd.ascii(271, IFDBuilder.transliterated(make)) }
            if let model = metadata.cameraModel, !model.isEmpty { ifd.ascii(272, IFDBuilder.transliterated(model)) }
        } else {
            ifd.ascii(271, DNGMetadata.make)                         // Make
            ifd.ascii(272, DNGMetadata.model)                        // Model
        }
        ifd.short(274, (1...8).contains(metadata.orientation) ? metadata.orientation : 1)  // Orientation
        ifd.short(277, 3)                                            // SamplesPerPixel
        let ppi = UInt32(max(metadata.resolution, 1))
        ifd.rationals(282, [(ppi, 1)])                               // XResolution
        ifd.rationals(283, [(ppi, 1)])                               // YResolution
        ifd.short(284, 1)                                            // PlanarConfiguration: interleaved
        ifd.short(296, 2)                                            // ResolutionUnit: inch
        ifd.ascii(305, metadata.software)                            // Software
        ifd.ascii(306, tiffDate(metadata.date, metadata.timeZone))   // DateTime
        ifd.long(322, UInt32(tileSize))                              // TileWidth
        ifd.long(323, UInt32(tileSize))                              // TileLength
        ifd.longs(324, [UInt32](repeating: 0, count: tiles.count))   // TileOffsets (set by the layout)
        ifd.longs(325, tiles.map { UInt32($0.count) })               // TileByteCounts
        if let xmp = metadata.xmp { ifd.bytes(700, xmp) }            // XMP
        var exif: IFDBuilder?
        let owner = metadata.ownerName.flatMap { $0.isEmpty ? nil : $0 }
        let lens = metadata.lensModel.flatMap { $0.isEmpty ? nil : $0 }
        if owner != nil || lens != nil {
            var sub = IFDBuilder()
            if let owner { sub.ascii(42_032, IFDBuilder.transliterated(owner)) }  // CameraOwnerName
            if let lens { sub.ascii(42_036, IFDBuilder.transliterated(lens)) }    // LensModel
            exif = sub
            ifd.long(34_665, 0)                                      // ExifIFD (set by the layout)
        }
        ifd.bytes(50_706, Data([1, 4, 0, 0]))                        // DNGVersion
        ifd.bytes(50_707, Data([1, 1, 0, 0]))                        // DNGBackwardVersion
        ifd.ascii(50_708, DNGMetadata.uniqueCameraModel)             // UniqueCameraModel
        ifd.shorts(50_717, [65_535, 65_535, 65_535])                 // WhiteLevel
        ifd.srationals(50_721, colorMatrix1.map { (Int32(($0 * Double(matrixDenominator)).rounded()), matrixDenominator) })
        ifd.rationals(50_728, [(1, 1), (1, 1), (1, 1)])              // AsShotNeutral: no white balance
        ifd.srationals(50_730, [(0, 1)])                             // BaselineExposure
        ifd.short(50_778, 21)                                        // CalibrationIlluminant1: D65
        ifd.ascii(50_936, DNGMetadata.profileName)                   // ProfileName
        if metadata.linearToneCurve { ifd.floats(50_940, [0, 0, 1, 1]) }  // ProfileToneCurve: identity
        return IFDBuilder.file(ifd: ifd, exif: exif, tiles: tiles)
    }

    /// Tiles in rows, left to right; edge tiles padded to the full size by
    /// repeating the last column and row (cheaper to compress than zeros).
    static func compressedTiles(of image: RGB16Image) -> [Data] {
        let across = (image.width + tileSize - 1) / tileSize
        let down = (image.height + tileSize - 1) / tileSize
        var tiles = [Data](repeating: Data(), count: across * down)
        tiles.withUnsafeMutableBufferPointer { buffer in
            nonisolated(unsafe) let output = buffer
            DispatchQueue.concurrentPerform(iterations: across * down) { index in
                output[index] = compressedTile(of: image, column: index % across, row: index / across)
            }
        }
        return tiles
    }

    private static func compressedTile(of image: RGB16Image, column: Int, row: Int) -> Data {
        let x0 = column * tileSize, y0 = row * tileSize
        let lastX = image.width - 1, lastY = image.height - 1
        var tile = [UInt16](repeating: 0, count: tileSize * tileSize * 3)
        image.samples.withUnsafeBufferPointer { samples in
            for y in 0..<tileSize {
                let sourceRow = min(y0 + y, lastY) * image.width
                for x in 0..<tileSize {
                    let source = (sourceRow + min(x0 + x, lastX)) * 3
                    let target = (y * tileSize + x) * 3
                    tile[target] = samples[source]
                    tile[target + 1] = samples[source + 1]
                    tile[target + 2] = samples[source + 2]
                }
            }
        }
        return LosslessJPEG.encode(tile, width: tileSize, height: tileSize, components: 3)
    }

    /// "YYYY:MM:DD HH:MM:SS".
    static func tiffDate(_ date: Date, _ timeZone: TimeZone) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let p = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        return String(format: "%04d:%02d:%02d %02d:%02d:%02d", p.year ?? 0, p.month ?? 0, p.day ?? 0,
                      p.hour ?? 0, p.minute ?? 0, p.second ?? 0)
    }
}

/// One IFD of a little-endian classic TIFF, with its out-of-line values.
/// Values of 4 bytes or less are stored in the entry.
struct IFDBuilder {
    private struct Entry {
        var tag: UInt16
        var type: UInt16
        var count: UInt32
        var data: Data
    }
    private var entries: [Entry] = []

    mutating func short(_ tag: UInt16, _ value: UInt16) { shorts(tag, [value]) }
    mutating func long(_ tag: UInt16, _ value: UInt32) { longs(tag, [value]) }
    mutating func shorts(_ tag: UInt16, _ values: [UInt16]) {
        entries.append(Entry(tag: tag, type: 3, count: UInt32(values.count), data: values.reduce(into: Data()) { $0 += le16($1) }))
    }
    mutating func longs(_ tag: UInt16, _ values: [UInt32]) {
        entries.append(Entry(tag: tag, type: 4, count: UInt32(values.count), data: values.reduce(into: Data()) { $0 += le32($1) }))
    }
    mutating func rationals(_ tag: UInt16, _ values: [(UInt32, UInt32)]) {
        let data = values.reduce(into: Data()) { $0 += le32($1.0) + le32($1.1) }
        entries.append(Entry(tag: tag, type: 5, count: UInt32(values.count), data: data))
    }
    mutating func srationals(_ tag: UInt16, _ values: [(Int32, Int32)]) {
        let data = values.reduce(into: Data()) { $0 += le32(UInt32(bitPattern: $1.0)) + le32(UInt32(bitPattern: $1.1)) }
        entries.append(Entry(tag: tag, type: 10, count: UInt32(values.count), data: data))
    }
    /// FLOAT (IEEE 754 single precision).
    mutating func floats(_ tag: UInt16, _ values: [Float]) {
        let data = values.reduce(into: Data()) { $0 += le32($1.bitPattern) }
        entries.append(Entry(tag: tag, type: 11, count: UInt32(values.count), data: data))
    }
    /// ASCII, NUL-terminated; characters outside ASCII become "?".
    mutating func ascii(_ tag: UInt16, _ text: String) {
        let data = Data(text.unicodeScalars.map { $0.isASCII ? UInt8($0.value) : UInt8(ascii: "?") }) + Data([0])
        entries.append(Entry(tag: tag, type: 2, count: UInt32(data.count), data: data))
    }
    /// BYTE.
    mutating func bytes(_ tag: UInt16, _ data: Data) {
        entries.append(Entry(tag: tag, type: 1, count: UInt32(data.count), data: data))
    }

    /// ASCII with accents removed and "×" as "x"; anything else outside ASCII becomes "?".
    static func transliterated(_ text: String) -> String {
        let latin = text.replacingOccurrences(of: "×", with: "x")
            .applyingTransform(.toLatin, reverse: false)?
            .applyingTransform(.stripDiacritics, reverse: false) ?? text
        return String(latin.unicodeScalars.map { $0.isASCII ? Character($0) : "?" })
    }

    /// Bytes of this IFD and its out-of-line values when placed at `offset`:
    /// entries, next IFD 0, values. Its size does not depend on `offset` or
    /// on `patches` (same-size replacements of entry values, e.g. offsets).
    func block(at offset: Int, patches: [UInt16: Data] = [:]) -> Data {
        let sorted = entries.sorted { $0.tag < $1.tag }
        let valuesOffset = offset + 2 + sorted.count * 12 + 4
        var out = Self.le16(UInt16(sorted.count))
        var values = Data()
        for var entry in sorted {
            if let patch = patches[entry.tag] {
                precondition(patch.count == entry.data.count, "a patch keeps the value's size")
                entry.data = patch
            }
            out += Self.le16(entry.tag) + Self.le16(entry.type) + Self.le32(entry.count)
            if entry.data.count <= 4 {
                out += entry.data + Data(count: 4 - entry.data.count)
            } else {
                out += Self.le32(UInt32(valuesOffset + values.count))
                values += entry.data
                if entry.data.count % 2 == 1 { values.append(0) }  // word alignment
            }
        }
        out += Self.le32(0)  // no next IFD
        return out + values
    }

    /// The file: header | IFD 0 and its values | EXIF IFD and its values |
    /// tiles. Tag 324 (TileOffsets) gets each tile's offset, tag 34665 the
    /// EXIF IFD's.
    static func file(ifd: IFDBuilder, exif: IFDBuilder?, tiles: [Data]) -> Data {
        let ifdOffset = 8
        let ifdSize = ifd.block(at: ifdOffset).count
        let exifOffset = ifdOffset + ifdSize
        let exifBlock = exif?.block(at: exifOffset) ?? Data()
        let tilesOffset = exifOffset + exifBlock.count
        var offsets: [UInt32] = []
        var position = tilesOffset
        for tile in tiles {
            offsets.append(UInt32(position))
            position += tile.count + tile.count % 2
        }
        precondition(position <= Int(UInt32.max), "image too large for a classic TIFF")
        var patches: [UInt16: Data] = [324: offsets.reduce(into: Data()) { $0 += le32($1) }]
        if exif != nil { patches[34_665] = le32(UInt32(exifOffset)) }

        var out = Data(capacity: position)
        out += Data([0x49, 0x49, 0x2A, 0x00]) + le32(UInt32(ifdOffset))
        out += ifd.block(at: ifdOffset, patches: patches)
        out += exifBlock
        for tile in tiles {
            out += tile
            if tile.count % 2 == 1 { out.append(0) }
        }
        return out
    }

    private func le16(_ v: UInt16) -> Data { Self.le16(v) }
    private func le32(_ v: UInt32) -> Data { Self.le32(v) }
    static func le16(_ v: UInt16) -> Data { Data([UInt8(v & 0xFF), UInt8(v >> 8)]) }
    static func le32(_ v: UInt32) -> Data { Data((0..<4).map { UInt8(truncatingIfNeeded: v >> UInt32(8 * $0)) }) }
}
