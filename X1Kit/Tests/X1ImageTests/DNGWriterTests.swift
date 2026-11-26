// SPDX-License-Identifier: MIT
import Foundation
import ImageIO
import Testing
import X1Image

/// A minimal reader of the DNGs `DNGWriter` writes (one IFD, lossless JPEG
/// tiles), to check them independently of ImageIO.
struct MiniDNG {
    struct Entry { var type: UInt16; var count: Int; var valueOffset: Int }
    let data: Data
    let entries: [UInt16: Entry]

    init(_ data: Data) throws {
        self.data = data
        guard data.count > 8, Array(data.prefix(4)) == [0x49, 0x49, 0x2A, 0x00] else { throw ReadError.header }
        let ifd = Int(Self.u32(data, 4))
        let count = Int(Self.u16(data, ifd))
        var entries: [UInt16: Entry] = [:]
        for i in 0..<count {
            let at = ifd + 2 + 12 * i
            let type = Self.u16(data, at + 2)
            let n = Int(Self.u32(data, at + 4))
            let size: Int = [1: 1, 2: 1, 3: 2, 4: 4, 5: 8, 7: 1, 10: 8][Int(type)] ?? 1
            let offset = size * n <= 4 ? at + 8 : Int(Self.u32(data, at + 8))
            entries[Self.u16(data, at)] = Entry(type: type, count: n, valueOffset: offset)
        }
        self.entries = entries
    }

    enum ReadError: Error { case header, missing(UInt16), jpeg(String) }

    func uints(_ tag: UInt16) throws -> [Int] {
        guard let e = entries[tag] else { throw ReadError.missing(tag) }
        return (0..<e.count).map { (i: Int) -> Int in
            switch e.type {
            case 3: Int(Self.u16(data, e.valueOffset + 2 * i))
            case 4: Int(Self.u32(data, e.valueOffset + 4 * i))
            default: Int(data[data.startIndex + e.valueOffset + i])
            }
        }
    }

    func ascii(_ tag: UInt16) throws -> String {
        guard let e = entries[tag] else { throw ReadError.missing(tag) }
        let bytes = data[(data.startIndex + e.valueOffset)..<(data.startIndex + e.valueOffset + e.count)]
        return String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
    }

    func bytes(_ tag: UInt16) throws -> Data {
        guard let e = entries[tag] else { throw ReadError.missing(tag) }
        return data.subdata(in: (data.startIndex + e.valueOffset)..<(data.startIndex + e.valueOffset + e.count))
    }

    /// The RGB samples, tiles decoded and cut to the image.
    func samples() throws -> [UInt16] {
        let width = try uints(256)[0], height = try uints(257)[0]
        let tileWidth = try uints(322)[0], tileLength = try uints(323)[0]
        let offsets = try uints(324), counts = try uints(325)
        let across = (width + tileWidth - 1) / tileWidth
        var out = [UInt16](repeating: 0, count: width * height * 3)
        for (index, (offset, count)) in zip(offsets, counts).enumerated() {
            let jpeg = [UInt8](data.subdata(in: (data.startIndex + offset)..<(data.startIndex + offset + count)))
            let tile = try MiniLosslessJPEG.decode(jpeg)
            guard tile.width == tileWidth, tile.height == tileLength, tile.components == 3 else {
                throw ReadError.jpeg("tile size")
            }
            let x0 = (index % across) * tileWidth, y0 = (index / across) * tileLength
            for y in 0..<tileLength where y0 + y < height {
                for x in 0..<tileWidth where x0 + x < width {
                    for c in 0..<3 {
                        out[((y0 + y) * width + x0 + x) * 3 + c] = tile.samples[(y * tileWidth + x) * 3 + c]
                    }
                }
            }
        }
        return out
    }

    static func u16(_ d: Data, _ o: Int) -> UInt16 { UInt16(d[d.startIndex + o]) | UInt16(d[d.startIndex + o + 1]) << 8 }
    static func u32(_ d: Data, _ o: Int) -> UInt32 {
        (0..<4).reduce(UInt32(0)) { $0 | UInt32(d[d.startIndex + o + $1]) << UInt32(8 * $1) }
    }
}

/// Decodes what `LosslessJPEG` writes: one DHT, SOF3, SOS with predictor 1.
enum MiniLosslessJPEG {
    static func decode(_ bytes: [UInt8]) throws -> (width: Int, height: Int, components: Int, samples: [UInt16]) {
        guard bytes.starts(with: [0xFF, 0xD8]) else { throw MiniDNG.ReadError.jpeg("SOI") }
        var at = 2
        var lookup: [Int: [Int: Int]] = [:]  // length -> code -> symbol
        var width = 0, height = 0, components = 0, precision = 0
        while at + 4 <= bytes.count {
            guard bytes[at] == 0xFF else { throw MiniDNG.ReadError.jpeg("marker") }
            let marker = bytes[at + 1]
            let length = Int(bytes[at + 2]) << 8 | Int(bytes[at + 3])
            let body = Array(bytes[(at + 4)..<(at + 2 + length)])
            at += 2 + length
            switch marker {
            case 0xC4:
                let counts = Array(body[1...16])
                var symbols = body[17...].makeIterator()
                var code = 0
                for (index, count) in counts.enumerated() {
                    for _ in 0..<Int(count) {
                        lookup[index + 1, default: [:]][code] = Int(symbols.next()!)
                        code += 1
                    }
                    code <<= 1
                }
            case 0xC3:
                precision = Int(body[0])
                height = Int(body[1]) << 8 | Int(body[2])
                width = Int(body[3]) << 8 | Int(body[4])
                components = Int(body[5])
            case 0xDA:
                guard body[1 + 2 * components] == 1 else { throw MiniDNG.ReadError.jpeg("predictor") }
                return (width, height, components,
                        try scan(Array(bytes[at...]), lookup: lookup, width: width, height: height,
                                 components: components, precision: precision))
            default:
                throw MiniDNG.ReadError.jpeg("unexpected marker")
            }
        }
        throw MiniDNG.ReadError.jpeg("no SOS")
    }

    private static func scan(_ bytes: [UInt8], lookup: [Int: [Int: Int]], width: Int, height: Int, components: Int,
                             precision: Int) throws -> [UInt16] {
        var position = 0, bitBuffer = 0, bitCount = 0
        func bit() throws -> Int {
            if bitCount == 0 {
                guard position < bytes.count else { throw MiniDNG.ReadError.jpeg("end of data") }
                let byte = bytes[position]
                position += 1
                if byte == 0xFF {
                    guard bytes[position] == 0 else { throw MiniDNG.ReadError.jpeg("marker in data") }
                    position += 1
                }
                bitBuffer = Int(byte)
                bitCount = 8
            }
            bitCount -= 1
            return bitBuffer >> bitCount & 1
        }
        var out = [UInt16](repeating: 0, count: width * height * components)
        let row = width * components
        for index in out.indices {
            var code = 0, length = 0, size = -1
            while size < 0 {
                code = code << 1 | (try bit())
                length += 1
                guard length <= 16 else { throw MiniDNG.ReadError.jpeg("bad code") }
                if let symbol = lookup[length]?[code] { size = symbol }
            }
            var difference = 0
            if size == 16 {
                difference = 32_768
            } else if size > 0 {
                for _ in 0..<size { difference = difference << 1 | (try bit()) }
                if difference < 1 << (size - 1) { difference -= (1 << size) - 1 }
            }
            let x = (index % row) / components, y = index / row
            let predicted = x > 0 ? Int(out[index - components]) : y > 0 ? Int(out[index - row]) : 1 << (precision - 1)
            out[index] = UInt16(truncatingIfNeeded: predicted + difference)
        }
        return out
    }
}

struct DNGWriterTests {
    /// 300 × 270: edge tiles on both sides.
    static let image: RGB16Image = {
        let width = 300, height = 270
        var samples = [UInt16](repeating: 0, count: width * height * 3)
        var state: UInt32 = 12_345
        for i in samples.indices {
            state = state &* 1_103_515_245 &+ 12_345
            samples[i] = UInt16(truncatingIfNeeded: state >> 8)
        }
        return RGB16Image(width: width, height: height, samples: samples)
    }()

    static let xmp = #"<x:xmpmeta xmlns:x="adobe:ns:meta/"><rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"/></x:xmpmeta>"#

    static let metadata = DNGMetadata(software: "X1 Scan test", date: Date(timeIntervalSince1970: 1_795_000_000),
                                      timeZone: TimeZone(identifier: "UTC")!, resolution: 2_000,
                                      xmp: Data(Self.xmp.utf8))

    @Test func pixelsReadBackExactly() throws {
        let file = try MiniDNG(DNGWriter.data(for: Self.image, metadata: Self.metadata))
        #expect(try file.uints(256) == [300])
        #expect(try file.uints(257) == [270])
        #expect(try file.uints(258) == [16, 16, 16])
        #expect(try file.uints(259) == [7])
        #expect(try file.uints(262) == [34_892])
        #expect(try file.uints(277) == [3])
        #expect(try file.uints(324).count == 4)
        #expect(try file.samples() == Self.image.samples)
    }

    @Test func dngTagsAndMetadata() throws {
        let file = try MiniDNG(DNGWriter.data(for: Self.image, metadata: Self.metadata))
        #expect(try file.uints(50_706) == [1, 4, 0, 0])
        #expect(try file.ascii(271) == "X1 Scan")
        #expect(try file.ascii(272) == "Flextight X1")
        #expect(try file.ascii(50_708) == "X1 Scan Flextight X1")
        #expect(try file.ascii(305) == "X1 Scan test")
        #expect(try file.ascii(306) == "2026:11:18 11:06:40")
        #expect(try file.uints(50_778) == [21])
        #expect(try file.entries[50_721]?.count == 9)
        #expect(try file.bytes(700) == Data(Self.xmp.utf8))
        // No serial number, ever: tag 50735 (CameraSerialNumber) is absent; no lens, no EXIF IFD.
        #expect(file.entries[50_735] == nil)
        #expect(file.entries[34_665] == nil)
    }

    /// The holder as EXIF LensModel, in an EXIF IFD holding nothing else
    /// (no BodySerialNumber), transliterated to ASCII; the pixels still read back.
    @Test func lensModelInAnExifIFD() throws {
        var metadata = Self.metadata
        metadata.lensModel = "Film holder 6×7 (50200401) é"
        let data = DNGWriter.data(for: Self.image, metadata: metadata)
        let file = try MiniDNG(data)
        let exif = try file.uints(34_665)[0]
        let count = Int(MiniDNG.u16(data, exif))
        #expect(count == 1)
        #expect(MiniDNG.u16(data, exif + 2) == 42_036 && MiniDNG.u16(data, exif + 4) == 2)
        let length = Int(MiniDNG.u32(data, exif + 6)), offset = Int(MiniDNG.u32(data, exif + 10))
        let text = String(decoding: data[offset..<(offset + length - 1)], as: UTF8.self)
        #expect(text == "Film holder 6x7 (50200401) e")
        #expect(try file.samples() == Self.image.samples)
        let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let exifProperties = properties?[kCGImagePropertyExifDictionary] as? [CFString: Any]
        #expect(exifProperties?[kCGImagePropertyExifLensModel] as? String == "Film holder 6x7 (50200401) e")
    }

    /// Extreme differences (0 next to 65 535, categories 15 and 16) and flat areas.
    @Test func extremeValuesReadBackExactly() throws {
        let width = 260, height = 3
        var samples: [UInt16] = []
        for y in 0..<height {
            for x in 0..<width {
                let value: UInt16 = y == 1 ? 40_000 : (x % 2 == 0 ? 0 : 65_535)
                samples += [value, 65_535 - value, x % 7 == 0 ? 32_768 : 1]
            }
        }
        let image = RGB16Image(width: width, height: height, samples: samples)
        let file = try MiniDNG(DNGWriter.data(for: image, metadata: Self.metadata))
        #expect(try file.samples() == samples)
    }

    @Test func reproducible() {
        #expect(DNGWriter.data(for: Self.image, metadata: Self.metadata)
                == DNGWriter.data(for: Self.image, metadata: Self.metadata))
    }

    /// ImageIO (Aperçu's engine) recognises the file as a raw image of the right size.
    @Test func imageIORecognisesTheDNG() throws {
        let data = DNGWriter.data(for: Self.image, metadata: Self.metadata)
        let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
        #expect(CGImageSourceGetType(source) as String? == "com.adobe.raw-image")
        let properties = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        #expect(properties[kCGImagePropertyPixelWidth] as? Int == 300)
        #expect(properties[kCGImagePropertyPixelHeight] as? Int == 270)
        let decoded = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
        #expect(decoded.width == 300 && decoded.height == 270)
    }
}
