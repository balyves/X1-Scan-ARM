// SPDX-License-Identifier: MIT
import Accelerate
import Foundation

/// What went wrong while reading an image file (lot 3a, File > Open).
public enum ImageReadError: Error, Equatable, CustomStringConvertible {
    /// Not a TIFF (nor a DNG or 3F, which are TIFF containers).
    case notTIFF
    /// The file ends before a structure it announces.
    case truncated
    /// A tag the image needs is missing.
    case missingTag(UInt16)
    /// A layout this reader does not handle (compression, bit depth…).
    case unsupported(String)
    /// The compressed data is damaged.
    case corrupt(String)

    public var description: String {
        switch self {
        case .notTIFF: "not a TIFF file"
        case .truncated: "the file is truncated"
        case .missingTag(let tag): "tag \(tag) is missing"
        case .unsupported(let what): "not supported: \(what)"
        case .corrupt(let what): "damaged data: \(what)"
        }
    }
}

/// A minimal TIFF container reader (TIFF 6.0, classic, little- or
/// big-endian): the first IFD's entries and their values. It reads only what
/// File > Open needs (lot 3a); private tags are listed but never decoded here.
public struct TIFFFile: Sendable {
    public struct Entry: Sendable, Hashable {
        public var type: UInt16
        public var count: Int
        /// Offset of the value in the file (inside the entry when it fits in 4 bytes).
        public var valueOffset: Int
    }

    /// The file as read (mapped when it comes from `Data(contentsOf:options:)`
    /// with mapping): never copied whole, so that a reduced read touches only
    /// the rows it keeps.
    public let data: Data
    /// Its length in bytes.
    public var count: Int { data.count }
    public let bigEndian: Bool
    /// The first IFD (IFD 0).
    public let entries: [UInt16: Entry]

    public init(_ data: Data) throws(ImageReadError) {
        self.data = data
        let bytes = data
        guard bytes.count >= 8 else { throw .notTIFF }
        switch (Self.byte(bytes, 0), Self.byte(bytes, 1)) {
        case (0x49, 0x49): bigEndian = false
        case (0x4D, 0x4D): bigEndian = true
        default: throw .notTIFF
        }
        let magic = Self.u16(bytes, 2, bigEndian)
        guard magic == 42 else { throw magic == 43 ? .unsupported("BigTIFF") : .notTIFF }
        let ifd = Int(Self.u32(bytes, 4, bigEndian))
        guard ifd >= 8, ifd + 2 <= bytes.count else { throw .truncated }
        let count = Int(Self.u16(bytes, ifd, bigEndian))
        guard ifd + 2 + 12 * count <= bytes.count else { throw .truncated }
        var entries: [UInt16: Entry] = [:]
        for index in 0..<count {
            let at = ifd + 2 + 12 * index
            let type = Self.u16(bytes, at + 2, bigEndian)
            let n = Int(Self.u32(bytes, at + 4, bigEndian))
            let size = Self.typeSize(type)
            let total = size * n
            let offset = total <= 4 ? at + 8 : Int(Self.u32(bytes, at + 8, bigEndian))
            // An entry pointing outside the file is skipped (a damaged private tag
            // must not stop the image); a needed tag then reads as missing.
            guard offset >= 0, offset + total <= bytes.count else { continue }
            entries[Self.u16(bytes, at, bigEndian)] = Entry(type: type, count: n, valueOffset: offset)
        }
        self.entries = entries
    }

    /// Unsigned integer values (BYTE, SHORT, LONG) of `tag`.
    public func integers(_ tag: UInt16) throws(ImageReadError) -> [Int] {
        guard let entry = entries[tag] else { throw .missingTag(tag) }
        var out: [Int] = []
        out.reserveCapacity(entry.count)
        for index in 0..<entry.count {
            switch entry.type {
            case 3: out.append(Int(Self.u16(data, entry.valueOffset + 2 * index, bigEndian)))
            case 4: out.append(Int(Self.u32(data, entry.valueOffset + 4 * index, bigEndian)))
            case 1, 7: out.append(Int(Self.byte(data, entry.valueOffset + index)))
            default: throw .unsupported("type \(entry.type) for tag \(tag)")
            }
        }
        return out
    }

    /// The first value of `tag`, or `defaultValue` when the tag is absent.
    public func integer(_ tag: UInt16, default defaultValue: Int? = nil) throws(ImageReadError) -> Int {
        if entries[tag] == nil, let defaultValue { return defaultValue }
        guard let first = try integers(tag).first else { throw .missingTag(tag) }
        return first
    }

    /// The first RATIONAL value of `tag`; nil when absent, of another type or with a zero denominator.
    public func rational(_ tag: UInt16) -> Double? {
        guard let entry = entries[tag], entry.type == 5, entry.count >= 1 else { return nil }
        let numerator = Self.u32(data, entry.valueOffset, bigEndian)
        let denominator = Self.u32(data, entry.valueOffset + 4, bigEndian)
        return denominator == 0 ? nil : Double(numerator) / Double(denominator)
    }

    /// Pixels per inch from XResolution and ResolutionUnit (inch or
    /// centimetre); nil when the file does not say.
    public var pixelsPerInch: Int? {
        guard let value = rational(282), value > 0 else { return nil }
        let unit = (try? integer(296, default: 2)) ?? 2
        switch unit {
        case 2: return Int(value.rounded())
        case 3: return Int((value * 2.54).rounded())
        default: return nil
        }
    }

    /// ASCII value of `tag`, up to its first NUL; nil when absent.
    public func ascii(_ tag: UInt16) -> String? {
        guard let entry = entries[tag], entry.type == 2 else { return nil }
        let slice = data[(data.startIndex + entry.valueOffset)..<(data.startIndex + entry.valueOffset + entry.count)]
        return String(decoding: slice.prefix { $0 != 0 }, as: UTF8.self)
    }

    static func typeSize(_ type: UInt16) -> Int {
        switch type {
        case 1, 2, 6, 7: 1
        case 3, 8: 2
        case 4, 9, 11: 4
        case 5, 10, 12: 8
        default: 1
        }
    }

    static func byte(_ d: Data, _ o: Int) -> UInt8 { d[d.startIndex + o] }

    static func u16(_ d: Data, _ o: Int, _ big: Bool) -> UInt16 {
        let a = UInt16(byte(d, o)), b = UInt16(byte(d, o + 1))
        return big ? a << 8 | b : b << 8 | a
    }

    static func u32(_ d: Data, _ o: Int, _ big: Bool) -> UInt32 {
        let a = UInt32(byte(d, o)), b = UInt32(byte(d, o + 1)), c = UInt32(byte(d, o + 2)), e = UInt32(byte(d, o + 3))
        return big ? a << 24 | b << 16 | c << 8 | e : e << 24 | c << 16 | b << 8 | a
    }
}

/// An image read from a file, as RGB 16-bit samples, with what the file said
/// about its own samples.
public struct DecodedImage: Sendable, Equatable {
    public var image: RGB16Image
    /// 1 for a grey file (its channel copied to R, G and B), 3 for RGB.
    public var sourceChannels: Int
    /// Bits per sample in the file (8 or 16); 8-bit values are scaled to 16 bits.
    public var sourceBits: Int
    /// Pixels per inch the file states; nil when it does not.
    public var resolution: Int?

    public init(image: RGB16Image, sourceChannels: Int, sourceBits: Int, resolution: Int? = nil) {
        self.image = image
        self.sourceChannels = sourceChannels
        self.sourceBits = sourceBits
        self.resolution = resolution
    }
}

/// Reads the pixels of IFD 0 of an uncompressed TIFF: strips, 8 or 16 bits,
/// 1 (grey) or 3 (RGB) samples, interleaved. This covers the 3F files of
/// FlexColor as `docs/format-3f.md` describes them (big-endian, RGB 16-bit,
/// one strip). Nothing else is read: no settings, no private tags, no serial
/// number (docs/decisions.md, "Existing 3F files").
public enum TIFFImageReader {
    public static func read(_ data: Data) throws(ImageReadError) -> DecodedImage {
        try read(TIFFFile(data))
    }

    public static func read(_ file: TIFFFile) throws(ImageReadError) -> DecodedImage {
        try read(file, step: 1)
    }

    /// The layout of IFD 0, checked.
    struct Layout {
        var width: Int, height: Int, channels: Int, bits: Int, photometric: Int
        var offsets: [Int], counts: [Int], rowsPerStrip: Int
        var rowBytes: Int { width * channels * bits / 8 }
    }

    static func layout(of file: TIFFFile) throws(ImageReadError) -> Layout {
        let width = try file.integer(256), height = try file.integer(257)
        guard width > 0, height > 0, width <= 65_535, height <= 65_535 else { throw .unsupported("size \(width) × \(height)") }
        let compression = try file.integer(259, default: 1)
        guard compression == 1 else { throw .unsupported("compression \(compression)") }
        let channels = try file.integer(277, default: 1)
        guard channels == 1 || channels == 3 else { throw .unsupported("\(channels) samples per pixel") }
        let bitsList = try file.integers(258)
        let bits = bitsList.first ?? 1
        guard bits == 8 || bits == 16, bitsList.allSatisfy({ $0 == bits }) else { throw .unsupported("\(bits) bits per sample") }
        let planar = try file.integer(284, default: 1)
        guard planar == 1 || channels == 1 else { throw .unsupported("planar configuration \(planar)") }
        let photometric = try file.integer(262, default: channels == 3 ? 2 : 1)
        guard (channels == 3 && photometric == 2) || (channels == 1 && (photometric == 0 || photometric == 1)) else {
            throw .unsupported("photometric interpretation \(photometric)")
        }
        let offsets = try file.integers(273), counts = try file.integers(279)
        let rowsPerStrip = try file.integer(278, default: height)
        guard offsets.count == counts.count, !offsets.isEmpty, rowsPerStrip > 0 else { throw .unsupported("strip layout") }
        let layout = Layout(width: width, height: height, channels: channels, bits: bits, photometric: photometric,
                            offsets: offsets, counts: counts, rowsPerStrip: min(rowsPerStrip, height))
        // Every row must be inside the file and its strip: checked once here, not per pixel.
        for y in 0..<height {
            let strip = y / layout.rowsPerStrip
            guard strip < offsets.count else { throw .truncated }
            let start = offsets[strip] + (y % layout.rowsPerStrip) * layout.rowBytes
            guard start >= 0, start + layout.rowBytes <= file.count,
                  (y % layout.rowsPerStrip + 1) * layout.rowBytes <= counts[strip] else { throw .truncated }
        }
        return layout
    }

    /// RGB 16-bit, the layout of a 3F: each row copied as it is, then the
    /// bytes swapped at once for a big-endian file (vectorised: fast even in
    /// a debug build, where a loop per sample took minutes on a large file).
    static func fastRGB16(_ file: TIFFFile, layout: Layout, rowStep: Int = 1) -> RGB16Image {
        let rowBytes = layout.rowBytes
        let height = (layout.height + rowStep - 1) / rowStep
        var samples = [UInt16](repeating: 0, count: layout.width * height * 3)
        file.data.withUnsafeBytes { bytes in
            samples.withUnsafeMutableBytes { out in
                for row in 0..<height {
                    let y = row * rowStep
                    let start = layout.offsets[y / layout.rowsPerStrip] + (y % layout.rowsPerStrip) * rowBytes
                    out.baseAddress!.advanced(by: row * rowBytes).copyMemory(from: bytes.baseAddress!.advanced(by: start),
                                                                            byteCount: rowBytes)
                }
            }
        }
        if file.bigEndian {
            samples.withUnsafeMutableBufferPointer { buffer in
                var image = vImage_Buffer(data: buffer.baseAddress, height: vImagePixelCount(height),
                                          width: vImagePixelCount(layout.width * 3), rowBytes: rowBytes)
                vImageByteSwap_Planar16U(&image, &image, vImage_Flags(kvImageNoFlags))
            }
        }
        return RGB16Image(width: layout.width, height: height, samples: samples)
    }

    /// Every `rowStep`-th row, whole: the quick copy shown while a large 3F
    /// is read (lot 3a). Only the rows kept are touched, which matters for a
    /// file on a network volume.
    public static func readRows(_ file: TIFFFile, rowStep: Int) throws(ImageReadError) -> DecodedImage {
        let layout = try layout(of: file)
        guard layout.bits == 16 && layout.channels == 3 else { return try read(file, step: rowStep) }
        return DecodedImage(image: fastRGB16(file, layout: layout, rowStep: max(rowStep, 1)), sourceChannels: 3,
                            sourceBits: 16, resolution: file.pixelsPerInch)
    }

    /// The image, or every `step`-th pixel of every `step`-th row (a quick
    /// reduced copy shown while the whole file is read, lot 3a). Rows are
    /// read in parallel.
    public static func read(_ file: TIFFFile, step: Int) throws(ImageReadError) -> DecodedImage {
        let layout = try layout(of: file)
        let step = max(step, 1)
        if step == 1 && layout.bits == 16 && layout.channels == 3 {
            return DecodedImage(image: fastRGB16(file, layout: layout), sourceChannels: 3, sourceBits: 16,
                                resolution: file.pixelsPerInch)
        }
        let width = (layout.width + step - 1) / step, height = (layout.height + step - 1) / step
        let bytesPerSample = layout.bits / 8
        let big = file.bigEndian
        var samples = [UInt16](repeating: 0, count: width * height * 3)
        file.data.withUnsafeBytes { bytes in
            samples.withUnsafeMutableBufferPointer { out in
                // Read only, and each row writes its own part of `out`.
                nonisolated(unsafe) let bytes = bytes, out = out
                DispatchQueue.concurrentPerform(iterations: height) { row in
                    let y = row * step
                    let start = layout.offsets[y / layout.rowsPerStrip] + (y % layout.rowsPerStrip) * layout.rowBytes
                    for column in 0..<width {
                        let pixel = start + column * step * layout.channels * bytesPerSample
                        for c in 0..<3 {
                            let source = pixel + (layout.channels == 3 ? c : 0) * bytesPerSample
                            var value: UInt16 = bytesPerSample == 2
                                ? (big ? UInt16(bytes[source]) << 8 | UInt16(bytes[source + 1])
                                       : UInt16(bytes[source + 1]) << 8 | UInt16(bytes[source]))
                                : UInt16(bytes[source]) * 257
                            if layout.channels == 1 && layout.photometric == 0 { value = 65_535 - value }  // WhiteIsZero
                            out[(row * width + column) * 3 + c] = value
                        }
                    }
                }
            }
        }
        return DecodedImage(image: RGB16Image(width: width, height: height, samples: samples),
                            sourceChannels: layout.channels, sourceBits: layout.bits, resolution: file.pixelsPerInch)
    }
}
