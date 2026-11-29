// SPDX-License-Identifier: MIT
import Foundation
import Testing
@testable import X1Image

/// Builds a synthetic 3F-like file (lot 3a): a big-endian TIFF with the
/// layout of docs/format-3f.md (IFD 0 RGB 16-bit, uncompressed, one strip)
/// and dummy private tags. No real 3F is ever used as a fixture
/// (docs/decisions.md, "Existing 3F files").
enum Synthetic3F {
    struct Tag { var tag: UInt16; var type: UInt16; var count: UInt32; var payload: [UInt8] }

    static func data(width: Int, height: Int, channels: Int = 3, bits: Int = 16, samples: [UInt16],
                     rowsPerStrip: Int? = nil, compression: UInt16 = 1, extra: [Tag] = []) -> Data {
        func be16(_ v: UInt16) -> [UInt8] { [UInt8(v >> 8), UInt8(v & 0xFF)] }
        func be32(_ v: UInt32) -> [UInt8] { [UInt8(v >> 24), UInt8(v >> 16 & 0xFF), UInt8(v >> 8 & 0xFF), UInt8(v & 0xFF)] }
        var pixels: [UInt8] = []
        for value in samples { pixels += bits == 16 ? be16(value) : [UInt8(value >> 8)] }
        let rows = rowsPerStrip ?? height
        let rowBytes = width * channels * bits / 8
        let strips = (height + rows - 1) / rows
        var tags: [Tag] = [
            Tag(tag: 256, type: 4, count: 1, payload: be32(UInt32(width))),
            Tag(tag: 257, type: 4, count: 1, payload: be32(UInt32(height))),
            Tag(tag: 258, type: 3, count: UInt32(channels), payload: (0..<channels).flatMap { _ in be16(UInt16(bits)) }),
            Tag(tag: 259, type: 3, count: 1, payload: be16(compression)),
            Tag(tag: 262, type: 3, count: 1, payload: be16(channels == 3 ? 2 : 1)),
            Tag(tag: 273, type: 4, count: UInt32(strips), payload: []),  // offsets, patched below
            Tag(tag: 277, type: 3, count: 1, payload: be16(UInt16(channels))),
            Tag(tag: 278, type: 4, count: 1, payload: be32(UInt32(rows))),
            Tag(tag: 279, type: 4, count: UInt32(strips),
                payload: (0..<strips).flatMap { s in be32(UInt32(min(rows, height - s * rows) * rowBytes)) }),
        ] + extra
        tags.sort { $0.tag < $1.tag }
        let ifdSize = 2 + 12 * tags.count + 4
        var extras: [UInt8] = []
        let extrasStart = 8 + ifdSize
        // Strip offsets need the pixel position: extras first, then pixels.
        var payloadOffsets: [UInt16: Int] = [:]
        for tag in tags where tag.tag != 273 && tag.payload.count > 4 {
            payloadOffsets[tag.tag] = extrasStart + extras.count
            extras += tag.payload
            if extras.count % 2 == 1 { extras.append(0) }
        }
        let offsetsAt = extrasStart + extras.count
        let pixelStart = offsetsAt + (strips > 1 ? 4 * strips : 0)
        let offsetsPayload: [UInt8] = (0..<strips).flatMap { s in be32(UInt32(pixelStart + s * rows * rowBytes)) }
        if strips > 1 { extras += offsetsPayload }
        var out: [UInt8] = [0x4D, 0x4D, 0x00, 0x2A] + be32(8) + be16(UInt16(tags.count))
        for tag in tags {
            out += be16(tag.tag) + be16(tag.type) + be32(tag.count)
            if tag.tag == 273 {
                out += strips > 1 ? be32(UInt32(offsetsAt)) : offsetsPayload
            } else if let at = payloadOffsets[tag.tag] {
                out += be32(UInt32(at))
            } else {
                out += tag.payload + [UInt8](repeating: 0, count: 4 - tag.payload.count)
            }
        }
        out += be32(0) + extras + pixels
        return Data(out)
    }

    static func ramp(width: Int, height: Int, channels: Int = 3) -> [UInt16] {
        (0..<(width * height * channels)).map { (i: Int) -> UInt16 in UInt16(truncatingIfNeeded: i &* 2_654_435_761 >> 7) }
    }
}

struct TIFFImageReaderTests {
    @Test func reads3FLayoutBigEndianRGB16() throws {
        let width = 7, height = 5
        let samples = Synthetic3F.ramp(width: width, height: height)
        // Dummy private tags of a 3F: the reader must ignore them.
        let serial = Synthetic3F.Tag(tag: 46_279, type: 2, count: 11, payload: Array("FX1xxxxxxx\0".utf8))
        let plist = Synthetic3F.Tag(tag: 50_457, type: 7, count: 8, payload: [0, 0, 0, 4, 0x3C, 0x3F, 0x78, 0x6D])
        let data = Synthetic3F.data(width: width, height: height, samples: samples, extra: [serial, plist])
        let decoded = try TIFFImageReader.read(data)
        #expect(decoded.image.width == width && decoded.image.height == height)
        #expect(decoded.image.samples == samples)
        #expect(decoded.sourceChannels == 3 && decoded.sourceBits == 16)
    }

    /// The quick reduced copy: every step-th pixel of every step-th row.
    @Test func reducedReadTakesEveryStepthPixel() throws {
        let width = 7, height = 5
        let samples = Synthetic3F.ramp(width: width, height: height)
        let file = try TIFFFile(Synthetic3F.data(width: width, height: height, samples: samples, rowsPerStrip: 2))
        let reduced = try TIFFImageReader.read(file, step: 3)
        #expect(reduced.image.width == 3 && reduced.image.height == 2)
        for (row, y) in [0, 3].enumerated() {
            for (column, x) in [0, 3, 6].enumerated() {
                for c in 0..<3 {
                    #expect(reduced.image.samples[(row * 3 + column) * 3 + c] == samples[(y * width + x) * 3 + c])
                }
            }
        }
    }

    @Test func readRowsKeepsWholeRows() throws {
        let width = 4, height = 9
        let samples = Synthetic3F.ramp(width: width, height: height)
        let file = try TIFFFile(Synthetic3F.data(width: width, height: height, samples: samples, rowsPerStrip: 2))
        let rows = try TIFFImageReader.readRows(file, rowStep: 4)
        #expect(rows.image.width == 4 && rows.image.height == 3)
        let expected: [UInt16] = [0, 4, 8].flatMap { (y: Int) -> [UInt16] in Array(samples[(y * width * 3)..<((y + 1) * width * 3)]) }
        #expect(rows.image.samples == expected)
    }

    @Test func readsSeveralStrips() throws {
        let width = 4, height = 9
        let samples = Synthetic3F.ramp(width: width, height: height)
        let data = Synthetic3F.data(width: width, height: height, samples: samples, rowsPerStrip: 2)
        #expect(try TIFFImageReader.read(data).image.samples == samples)
    }

    @Test func greyIsCopiedToThreeChannelsAnd8BitIsScaled() throws {
        let grey: [UInt16] = [0, 0x8000, 0xFF00, 0x1200]
        let data = Synthetic3F.data(width: 2, height: 2, channels: 1, bits: 8, samples: grey)
        let decoded = try TIFFImageReader.read(data)
        #expect(decoded.sourceChannels == 1 && decoded.sourceBits == 8)
        let expected: [UInt16] = grey.flatMap { (v: UInt16) -> [UInt16] in
            let scaled: UInt16 = UInt16(v >> 8) * 257
            return [scaled, scaled, scaled]
        }
        #expect(decoded.image.samples == expected)
    }

    @Test func readsOwnLittleEndianExport() throws {
        let image = RGB16Image(width: 3, height: 2, samples: Synthetic3F.ramp(width: 3, height: 2))
        let decoded = try TIFFImageReader.read(TIFFWriter.data(for: image))
        #expect(decoded.image == image)
    }

    @Test func refusesCompressedAndNonTIFF() {
        let image = RGB16Image(width: 3, height: 2, samples: Synthetic3F.ramp(width: 3, height: 2))
        let lzw = TIFFWriter.data(for: image, format: .rgb16, compression: .lzw, iccProfile: nil)
        #expect(throws: ImageReadError.unsupported("compression 5")) { try TIFFImageReader.read(lzw) }
        #expect(throws: ImageReadError.notTIFF) { try TIFFImageReader.read(Data("hello, world".utf8)) }
    }

    @Test func truncatedPixelsAreReported() {
        let samples = Synthetic3F.ramp(width: 4, height: 4)
        let data = Synthetic3F.data(width: 4, height: 4, samples: samples)
        #expect(throws: ImageReadError.truncated) { try TIFFImageReader.read(data.prefix(data.count - 10)) }
    }
}

struct DNGReaderTests {
    @Test func readsBackWhatDNGWriterWrites() throws {
        // 300 × 270: edge tiles on both sides.
        let data = DNGWriter.data(for: DNGWriterTests.image, metadata: DNGWriterTests.metadata)
        let decoded = try DNGReader.read(data)
        #expect(decoded.image == DNGWriterTests.image)
    }

    @Test func readsSmoothAndFlatImages() throws {
        let width = 513, height = 257
        let smooth: [UInt16] = (0..<(width * height * 3)).map { (i: Int) -> UInt16 in
            let x: Int = (i / 3) % width
            let y: Int = (i / 3) / width
            return UInt16((x * 97 + y * 31 + (i % 3) * 5_000) % 65_536)
        }
        for samples in [smooth, [UInt16](repeating: 65_535, count: width * height * 3), [UInt16](repeating: 0, count: width * height * 3)] {
            let image = RGB16Image(width: width, height: height, samples: samples)
            let decoded = try DNGReader.read(DNGWriter.data(for: image, metadata: DNGWriterTests.metadata))
            #expect(decoded.image == image)
        }
    }

    @Test func refusesATIFFWithoutDNGVersion() {
        let image = RGB16Image(width: 3, height: 2, samples: Synthetic3F.ramp(width: 3, height: 2))
        #expect(throws: ImageReadError.unsupported("not a DNG (no DNGVersion)")) {
            try DNGReader.read(TIFFWriter.data(for: image))
        }
    }

    /// A Huffman table with more codes than its lengths allow: an error, not a crash.
    @Test func invalidHuffmanTableIsAnError() throws {
        var bytes = [UInt8](DNGWriter.data(for: DNGWriterTests.image, metadata: DNGWriterTests.metadata))
        let file = try TIFFFile(Data(bytes))
        let offsets = try file.integers(324)
        let dht = try #require((offsets[0]..<(offsets[0] + 200)).first { bytes[$0] == 0xFF && bytes[$0 + 1] == 0xC4 })
        bytes[dht + 5] = 3  // three codes of one bit
        #expect(throws: ImageReadError.self) { try DNGReader.read(Data(bytes)) }
        // A difference category above 16.
        var symbols = [UInt8](DNGWriter.data(for: DNGWriterTests.image, metadata: DNGWriterTests.metadata))
        symbols[dht + 21] = 200
        #expect(throws: ImageReadError.self) { try DNGReader.read(Data(symbols)) }
    }

    @Test func damagedTileIsAnError() throws {
        var bytes = [UInt8](DNGWriter.data(for: DNGWriterTests.image, metadata: DNGWriterTests.metadata))
        let file = try TIFFFile(Data(bytes))
        let offsets = try file.integers(324)
        // Break the first tile's SOF3 marker.
        if let sof = (offsets[0]..<(offsets[0] + 200)).first(where: { bytes[$0] == 0xFF && bytes[$0 + 1] == 0xC3 }) {
            bytes[sof + 1] = 0xC0
        }
        #expect(throws: ImageReadError.self) { try DNGReader.read(Data(bytes)) }
    }

    /// A master never carries the linear tone curve: only when asked (a positive export).
    @Test func linearToneCurveOnlyWhenAsked() throws {
        let master = try TIFFFile(DNGWriter.data(for: DNGWriterTests.image, metadata: DNGWriterTests.metadata))
        #expect(master.entries[50_940] == nil)
        var metadata = DNGWriterTests.metadata
        metadata.linearToneCurve = true
        let positive = try TIFFFile(DNGWriter.data(for: DNGWriterTests.image, metadata: metadata))
        #expect(positive.entries[50_940]?.count == 4)
    }
}
