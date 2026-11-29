// SPDX-License-Identifier: MIT
//
// This product includes DNG technology under license by Adobe.
// (Notice required by Adobe's DNG Specification patent license, which covers
// any software that reads or writes DNG files: docs/decisions.md, "Master DNG".)
import Foundation

/// Reads the pixels of the linear DNGs X1 Scan writes (`DNGWriter`): IFD 0,
/// LinearRaw, RGB, 16 bits, tiles in lossless JPEG (compression 7). Not a
/// general DNG reader: mosaic (CFA) files, sub-IFD images, a linearisation
/// table and other compressions are refused with a clear error. File > Open
/// (lot 3a) reads a master read-only.
public enum DNGReader {
    public static func read(_ data: Data) throws(ImageReadError) -> DecodedImage {
        let file = try TIFFFile(data)
        guard file.entries[50_706] != nil else { throw .unsupported("not a DNG (no DNGVersion)") }
        let photometric = try file.integer(262)
        guard photometric == 34_892 else { throw .unsupported("DNG photometric interpretation \(photometric)") }
        guard try file.integer(277) == 3, try file.integers(258).allSatisfy({ $0 == 16 }) else {
            throw .unsupported("DNG samples other than RGB 16-bit")
        }
        let compression = try file.integer(259)
        let width = try file.integer(256), height = try file.integer(257)
        guard width > 0, height > 0 else { throw .unsupported("size \(width) × \(height)") }
        guard compression == 7 else { throw .unsupported("DNG compression \(compression)") }
        guard file.entries[50_712] == nil else { throw .unsupported("DNG linearization table") }
        var image = try tiles(of: file, width: width, height: height)
        try scaleToWhiteLevel(&image, file: file)
        return DecodedImage(image: image, sourceChannels: 3, sourceBits: 16, resolution: file.pixelsPerInch)
    }

    /// Lossless JPEG tiles, decoded in parallel.
    static func tiles(of file: TIFFFile, width: Int, height: Int) throws(ImageReadError) -> RGB16Image {
        let tileWidth = try file.integer(322), tileLength = try file.integer(323)
        let offsets = try file.integers(324), counts = try file.integers(325)
        guard tileWidth > 0, tileLength > 0 else { throw .unsupported("tile size") }
        let across = (width + tileWidth - 1) / tileWidth, down = (height + tileLength - 1) / tileLength
        guard offsets.count == across * down, counts.count == offsets.count else { throw .unsupported("tile layout") }
        var samples = [UInt16](repeating: 0, count: width * height * 3)
        let failure = FirstError()
        file.data.withUnsafeBytes { bytes in
        samples.withUnsafeMutableBufferPointer { out in
            // Read only, and each tile writes its own part of `out`.
            nonisolated(unsafe) let out = out, bytes = bytes
            DispatchQueue.concurrentPerform(iterations: offsets.count) { index in
                let start = offsets[index], end = start + counts[index]
                guard start >= 0, end <= bytes.count, start < end else { failure.set(.truncated); return }
                let tile: LosslessJPEG.Decoded
                do throws(ImageReadError) {
                    tile = try LosslessJPEG.decode(Array(bytes[start..<end])[...], expectedWidth: tileWidth,
                                                   expectedHeight: tileLength)
                } catch {
                    failure.set(error)
                    return
                }
                guard tile.width == tileWidth, tile.height == tileLength, tile.components == 3 else {
                    failure.set(.corrupt("tile \(index) is \(tile.width) × \(tile.height) × \(tile.components)"))
                    return
                }
                let x0 = (index % across) * tileWidth, y0 = (index / across) * tileLength
                let columns = min(tileWidth, width - x0)
                for y in 0..<min(tileLength, height - y0) {
                    let source = y * tileWidth * 3, target = ((y0 + y) * width + x0) * 3
                    for i in 0..<(columns * 3) { out[target + i] = tile.samples[source + i] }
                }
            }
        }
        }
        if let error = failure.value { throw error }
        return RGB16Image(width: width, height: height, samples: samples)
    }

    /// Black level 0 and white level 65 535 are what `DNGWriter` writes; any
    /// other levels are mapped linearly onto 0...65 535.
    static func scaleToWhiteLevel(_ image: inout RGB16Image, file: TIFFFile) throws(ImageReadError) {
        let white = try file.integer(50_717, default: 65_535)
        let black = file.entries[50_714].flatMap { $0.type == 3 || $0.type == 4 ? try? file.integer(50_714) : nil } ?? 0
        guard white != 65_535 || black != 0 else { return }
        guard white > black else { throw .unsupported("white level \(white) at or below black level \(black)") }
        let scale = 65_535.0 / Double(white - black)
        for index in image.samples.indices {
            let value = (Double(Int(image.samples[index]) - black) * scale).rounded()
            image.samples[index] = UInt16(min(max(value, 0), 65_535))
        }
    }
}

/// The first error raised by parallel workers.
private final class FirstError: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: ImageReadError?

    func set(_ error: ImageReadError) {
        lock.lock()
        if stored == nil { stored = error }
        lock.unlock()
    }

    var value: ImageReadError? {
        lock.lock()
        defer { lock.unlock() }
        return stored
    }
}

extension LosslessJPEG {
    struct Decoded {
        var width: Int
        var height: Int
        var components: Int
        var samples: [UInt16]
    }

    /// Decodes a lossless JPEG (SOF3) with predictor 1, as `encode` writes it
    /// and as cameras write DNG compression 7: Huffman tables by id, one scan,
    /// interleaved components, no restart intervals.
    static func decode(_ input: ArraySlice<UInt8>, expectedWidth: Int? = nil,
                       expectedHeight: Int? = nil) throws(ImageReadError) -> Decoded {
        let bytes = Array(input)
        guard bytes.count >= 4, bytes[0] == 0xFF, bytes[1] == 0xD8 else { throw .corrupt("no JPEG start") }
        var at = 2
        var tables: [Int: HuffmanDecoder] = [:]
        var width = 0, height = 0, components = 0, precision = 0
        var componentIDs: [Int] = []
        while at + 4 <= bytes.count {
            guard bytes[at] == 0xFF else { throw .corrupt("JPEG marker expected") }
            let marker = bytes[at + 1]
            if marker == 0xFF { at += 1; continue }
            let length = Int(bytes[at + 2]) << 8 | Int(bytes[at + 3])
            guard length >= 2, at + 2 + length <= bytes.count else { throw .corrupt("JPEG segment length") }
            let body = bytes[(at + 4)..<(at + 2 + length)]
            at += 2 + length
            switch marker {
            case 0xC4:  // DHT, possibly several tables
                var p = body.startIndex
                while p + 17 <= body.endIndex {
                    let id = Int(body[p] & 0x0F)
                    let counts = (1...16).map { Int(body[p + $0]) }
                    let total = counts.reduce(0, +)
                    guard p + 17 + total <= body.endIndex else { throw .corrupt("DHT length") }
                    tables[id] = HuffmanDecoder(counts: counts, symbols: Array(body[(p + 17)..<(p + 17 + total)]))
                    p += 17 + total
                }
            case 0xC3:  // SOF3
                guard body.count >= 6 else { throw .corrupt("SOF3 length") }
                let b = Array(body)
                precision = Int(b[0])
                height = Int(b[1]) << 8 | Int(b[2])
                width = Int(b[3]) << 8 | Int(b[4])
                components = Int(b[5])
                guard (1...4).contains(components), b.count >= 6 + 3 * components, (2...16).contains(precision) else {
                    throw .corrupt("SOF3 header")
                }
                componentIDs = (0..<components).map { Int(b[6 + 3 * $0]) }
                // Before anything is allocated: a damaged header must not ask for gigabytes.
                if let expectedWidth, let expectedHeight, width != expectedWidth || height != expectedHeight {
                    throw .corrupt("JPEG size \(width) × \(height), tile \(expectedWidth) × \(expectedHeight)")
                }
                guard width > 0, height > 0 else { throw .corrupt("JPEG size") }
            case 0xDA:  // SOS
                let b = Array(body)
                guard components > 0, b.count >= 1 + 2 * components + 3, Int(b[0]) == components else {
                    throw .corrupt("SOS header")
                }
                var decoders: [HuffmanDecoder] = []
                for c in 0..<components {
                    guard Int(b[1 + 2 * c]) == componentIDs[c] else { throw .unsupported("JPEG component order") }
                    guard let table = tables[Int(b[2 + 2 * c] >> 4)] else { throw .corrupt("missing Huffman table") }
                    decoders.append(table)
                }
                let predictor = Int(b[1 + 2 * components])
                let pointTransform = Int(b[3 + 2 * components] & 0x0F)
                guard predictor == 1 else { throw .unsupported("lossless JPEG predictor \(predictor)") }
                guard pointTransform == 0 else { throw .unsupported("lossless JPEG point transform") }
                let samples = try scan(bytes, from: at, decoders: decoders, width: width, height: height,
                                       components: components, precision: precision)
                return Decoded(width: width, height: height, components: components, samples: samples)
            case 0xC0...0xC2, 0xC5...0xC7, 0xC9...0xCB, 0xCD...0xCF:
                throw .unsupported("JPEG process other than lossless (SOF3)")
            default:
                break  // APPn, COM, DRI absent in our files: skipped
            }
        }
        throw .corrupt("no JPEG scan")
    }

    private static func scan(_ bytes: [UInt8], from start: Int, decoders: [HuffmanDecoder], width: Int, height: Int,
                             components: Int, precision: Int) throws(ImageReadError) -> [UInt16] {
        var reader = BitReader(bytes: bytes, position: start)
        let count = width * height * components
        var out = [UInt16](repeating: 0, count: count)
        let row = width * components
        let initial = 1 << (precision - 1)
        let mask = (1 << precision) - 1
        try out.withUnsafeMutableBufferPointer { (o: inout UnsafeMutableBufferPointer<UInt16>) throws(ImageReadError) in
            for y in 0..<height {
                for x in 0..<width {
                    for c in 0..<components {
                        let index = y * row + x * components + c
                        let size = try decoders[c].decode(&reader)
                        var difference = 0
                        if size == 16 {
                            difference = 32_768
                        } else if size > 0 {
                            difference = try reader.bits(size)
                            if difference < 1 << (size - 1) { difference -= (1 << size) - 1 }
                        }
                        let predicted = x > 0 ? Int(o[index - components]) : y > 0 ? Int(o[index - row]) : initial
                        o[index] = UInt16((predicted + difference) & mask)
                    }
                }
            }
        }
        return out
    }
}

/// Canonical Huffman decoding (ITU-T T.81, F.2.2.3) with a 9-bit lookup table
/// for the short codes.
struct HuffmanDecoder: Sendable {
    static let lookupBits = 9
    /// For each 9-bit prefix: (code length << 8) | symbol, or 0 when the code is longer.
    private var lookup = [UInt16](repeating: 0, count: 1 << HuffmanDecoder.lookupBits)
    private var maxCode = [Int](repeating: -1, count: 18)
    private var valueOffset = [Int](repeating: 0, count: 17)
    private let symbols: [UInt8]
    /// False when the table is not a valid canonical code (a damaged file):
    /// every decode then throws instead of reading outside the tables.
    private var valid = true

    init(counts: [Int], symbols: [UInt8]) {
        self.symbols = symbols
        // A lossless JPEG difference category is 0...16.
        if symbols.contains(where: { $0 > 16 }) { valid = false; return }
        var code = 0, k = 0
        for length in 1...16 {
            let n = counts[length - 1]
            valueOffset[length] = k - code
            if n > 0 {
                guard code + n <= 1 << length else { valid = false; return }  // more codes than the length allows
                for _ in 0..<n {
                    if length <= Self.lookupBits {
                        let shift = Self.lookupBits - length
                        for fill in 0..<(1 << shift) {
                            lookup[(code << shift) | fill] = UInt16(length << 8) | UInt16(symbols[k])
                        }
                    }
                    code += 1
                    k += 1
                }
                maxCode[length] = code - 1
            }
            code <<= 1
        }
        maxCode[17] = Int.max
    }

    func decode(_ reader: inout BitReader) throws(ImageReadError) -> Int {
        guard valid else { throw .corrupt("Huffman table") }
        let peek = reader.peek(Self.lookupBits)
        let entry = lookup[peek]
        if entry != 0 {
            reader.skip(Int(entry >> 8))
            return Int(entry & 0xFF)
        }
        var code = 0
        for length in 1...16 {
            code = code << 1 | (try reader.bits(1))
            if maxCode[length] >= code && code >= 0 && maxCode[length] >= 0 {
                let index = code + valueOffset[length]
                guard index >= 0, index < symbols.count else { throw .corrupt("Huffman code") }
                return Int(symbols[index])
            }
        }
        throw .corrupt("Huffman code longer than 16 bits")
    }
}

/// Most-significant-bit-first reader of JPEG entropy-coded data (0xFF 0x00
/// stuffing removed). Past the end, or at a marker, it reads zeros.
struct BitReader {
    let bytes: [UInt8]
    var position: Int
    private var buffer: UInt64 = 0
    private var count = 0
    private var ended = false

    init(bytes: [UInt8], position: Int) {
        self.bytes = bytes
        self.position = position
    }

    private mutating func fill() {
        while count <= 56 {
            var byte: UInt8 = 0
            if !ended && position < bytes.count {
                byte = bytes[position]
                if byte == 0xFF {
                    let next = position + 1 < bytes.count ? bytes[position + 1] : 0xD9
                    if next == 0x00 {
                        position += 2
                    } else {
                        ended = true  // a marker: the data is over
                        byte = 0
                    }
                } else {
                    position += 1
                }
            } else {
                ended = true
            }
            buffer |= UInt64(byte) << UInt64(56 - count)
            count += 8
        }
    }

    mutating func peek(_ n: Int) -> Int {
        if count < n { fill() }
        return Int(buffer >> UInt64(64 - n))
    }

    mutating func skip(_ n: Int) {
        buffer <<= UInt64(n)
        count -= n
    }

    mutating func bits(_ n: Int) throws(ImageReadError) -> Int {
        guard n > 0 else { return 0 }
        if count < n { fill() }
        if ended && count < n { throw .corrupt("end of JPEG data") }
        let value = Int(buffer >> UInt64(64 - n))
        skip(n)
        return value
    }
}
