// SPDX-License-Identifier: MIT
import Foundation

/// Lossless JPEG encoder (ITU-T T.81, process 14, SOF3): 16-bit samples,
/// interleaved components, predictor 1 (the sample on the left; above it for
/// the first column; 2^15 for the first sample), one Huffman table per image
/// built from its own statistics (Annex K.2 and K.3). This is the compression
/// of DNG files from cameras (DNG compression 7).
enum LosslessJPEG {
    static let precision = 16

    /// `samples`: width × height × components values, interleaved.
    static func encode(_ samples: [UInt16], width: Int, height: Int, components: Int) -> Data {
        precondition(samples.count == width * height * components && width > 0 && height > 0)
        precondition((1...4).contains(components) && width <= 65_535 && height <= 65_535)
        // Differences, as 16-bit values modulo 2^16 read as signed.
        var differences = [Int32](repeating: 0, count: samples.count)
        var frequencies = [Int](repeating: 0, count: 17)
        samples.withUnsafeBufferPointer { s in
            let row = width * components
            for y in 0..<height {
                for x in 0..<width {
                    for c in 0..<components {
                        let at = y * row + x * components + c
                        let predicted: Int32 = if x > 0 {
                            Int32(s[at - components])
                        } else if y > 0 {
                            Int32(s[at - row])
                        } else {
                            Int32(1 << (precision - 1))
                        }
                        var difference = (Int32(s[at]) - predicted) & 0xFFFF
                        if difference >= 32_768 { difference -= 65_536 }
                        differences[at] = difference
                        frequencies[category(difference)] += 1
                    }
                }
            }
        }
        let table = HuffmanTable(frequencies: frequencies)

        var out = Data([0xFF, 0xD8])                                       // SOI
        var dht = Data([0x00])                                             // DC table 0
        dht += Data(table.counts.map(UInt8.init))
        dht += Data(table.symbols.map(UInt8.init))
        segment(0xC4, dht, into: &out)                                     // DHT
        var sof = Data([UInt8(precision)])
        sof += be16(height) + be16(width) + Data([UInt8(components)])
        for c in 0..<components { sof += Data([UInt8(c + 1), 0x11, 0]) }
        segment(0xC3, sof, into: &out)                                     // SOF3
        var sos = Data([UInt8(components)])
        for c in 0..<components { sos += Data([UInt8(c + 1), 0x00]) }
        sos += Data([1, 0, 0])                                             // predictor 1, Se 0, Ah/Al 0
        segment(0xDA, sos, into: &out)                                     // SOS

        var bits = BitWriter()
        bits.reserve(samples.count)
        for difference in differences {
            let size = category(difference)
            let code = table.codes[size]
            bits.put(UInt32(code.code), count: code.length)
            if size > 0 && size < 16 {
                let extra = difference > 0 ? difference : difference + (1 << size) - 1
                bits.put(UInt32(extra), count: size)
            }
        }
        out += bits.finish()
        out += Data([0xFF, 0xD9])                                          // EOI
        return out
    }

    /// SSSS: the number of bits of |difference| (0 to 16).
    static func category(_ difference: Int32) -> Int {
        let magnitude = UInt32(abs(difference))
        return magnitude == 0 ? 0 : 32 - magnitude.leadingZeroBitCount
    }

    private static func segment(_ marker: UInt8, _ body: Data, into out: inout Data) {
        out += Data([0xFF, marker]) + be16(body.count + 2) + body
    }

    private static func be16(_ value: Int) -> Data { Data([UInt8(value >> 8 & 0xFF), UInt8(value & 0xFF)]) }

    /// A JPEG Huffman table for the categories 0 to 16, no code longer than
    /// 16 bits and no code made of ones only.
    struct HuffmanTable {
        /// Number of codes of each length 1 to 16.
        var counts: [Int]
        /// The symbols in code order.
        var symbols: [Int]
        /// Code and length of each category.
        var codes: [(code: Int, length: Int)]

        init(frequencies: [Int]) {
            // Annex K.2: code sizes, with a reserved symbol (index 17) of frequency 1
            // so that no code is all ones.
            var frequency = frequencies + [1]
            let n = frequency.count
            var size = [Int](repeating: 0, count: n)
            var other = [Int](repeating: -1, count: n)
            while true {
                // The two least frequent symbols; on a tie, the largest index.
                var v1 = -1, v2 = -1
                for i in 0..<n where frequency[i] > 0 {
                    if v1 < 0 || frequency[i] <= frequency[v1] { v1 = i }
                }
                for i in 0..<n where frequency[i] > 0 && i != v1 {
                    if v2 < 0 || frequency[i] <= frequency[v2] { v2 = i }
                }
                if v2 < 0 { break }
                frequency[v1] += frequency[v2]
                frequency[v2] = 0
                size[v1] += 1
                while other[v1] >= 0 { v1 = other[v1]; size[v1] += 1 }
                other[v1] = v2
                size[v2] += 1
                while other[v2] >= 0 { v2 = other[v2]; size[v2] += 1 }
            }
            var bits = [Int](repeating: 0, count: 64)
            for i in 0..<n where size[i] > 0 { bits[size[i]] += 1 }
            // Annex K.3: no code longer than 16 bits.
            for i in stride(from: 63, through: 17, by: -1) {
                while bits[i] > 0 {
                    var j = i - 2
                    while bits[j] == 0 { j -= 1 }
                    bits[i] -= 2
                    bits[i - 1] += 1
                    bits[j + 1] += 2
                    bits[j] -= 1
                }
            }
            var longest = 16
            while bits[longest] == 0 { longest -= 1 }
            bits[longest] -= 1  // the reserved symbol
            counts = Array(bits[1...16])
            symbols = (0..<17).filter { size[$0] > 0 }.sorted { (size[$0], $0) < (size[$1], $1) }
            codes = [(code: Int, length: Int)](repeating: (0, 0), count: 17)
            var code = 0, k = 0
            for length in 1...16 {
                for _ in 0..<counts[length - 1] {
                    codes[symbols[k]] = (code, length)
                    code += 1
                    k += 1
                }
                code <<= 1
            }
        }
    }

    /// Most significant bit first, 0xFF followed by a stuffed 0x00, padded with ones.
    struct BitWriter {
        private var data = Data()
        private var accumulator: UInt64 = 0
        private var count = 0

        mutating func reserve(_ samples: Int) { data.reserveCapacity(samples) }

        mutating func put(_ value: UInt32, count bits: Int) {
            guard bits > 0 else { return }
            accumulator = accumulator << UInt64(bits) | UInt64(value & UInt32((1 << bits) - 1))
            count += bits
            while count >= 8 {
                count -= 8
                let byte = UInt8(truncatingIfNeeded: accumulator >> UInt64(count))
                data.append(byte)
                if byte == 0xFF { data.append(0) }
            }
            accumulator &= (1 << UInt64(count)) - 1
        }

        mutating func finish() -> Data {
            if count > 0 { put(UInt32((1 << (8 - count)) - 1), count: 8 - count) }
            return data
        }
    }
}
