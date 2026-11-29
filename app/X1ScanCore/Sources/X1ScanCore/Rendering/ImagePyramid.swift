// SPDX-License-Identifier: MIT
import Foundation
import X1Image

/// Reduced copies of an image (lot 3a), each half the size of the one
/// before (2 × 2 box average, in linear values), down to `smallestSide`: the
/// screen converts the level that matches the zoom, so that a setting stays
/// fluid on a large scan. The export always converts the full resolution.
public struct ImagePyramid: Sendable {
    /// The long side under which no smaller level is made.
    public static let smallestSide = 1_024

    /// Level 0 is the image itself; then halves.
    public let levels: [RGB16Image]

    public init(_ image: RGB16Image) {
        var levels = [image]
        var current = image
        while max(current.width, current.height) > Self.smallestSide, current.width >= 2, current.height >= 2 {
            current = Self.half(current)
            levels.append(current)
        }
        self.levels = levels
    }

    /// The smallest level that keeps at least `scale` of the full
    /// resolution (screen pixels per image pixel); level 0 at 1 and above.
    public func levelIndex(forScale scale: Double) -> Int {
        guard scale.isFinite, scale > 0 else { return 0 }
        var index = 0
        while index + 1 < levels.count, Double(levels[index + 1].width) >= Double(levels[0].width) * scale {
            index += 1
        }
        return index
    }

    /// A 2 × 2 box average (the last odd row or column is dropped).
    static func half(_ image: RGB16Image) -> RGB16Image {
        let width = image.width / 2, height = image.height / 2
        var out = [UInt16](repeating: 0, count: width * height * 3)
        let stride = image.width * 3
        out.withUnsafeMutableBufferPointer { o in
            image.samples.withUnsafeBufferPointer { s in
                // `s` is only read, and each row writes its own part of `o`.
                nonisolated(unsafe) let o = o, s = s
                DispatchQueue.concurrentPerform(iterations: height) { y in
                    let row0 = 2 * y * stride, row1 = row0 + stride
                    for x in 0..<width {
                        for c in 0..<3 {
                            let a = row0 + 6 * x + c, b = row1 + 6 * x + c
                            let sum = UInt32(s[a]) + UInt32(s[a + 3]) + UInt32(s[b]) + UInt32(s[b + 3])
                            o[(y * width + x) * 3 + c] = UInt16((sum + 2) / 4)
                        }
                    }
                }
            }
        }
        return RGB16Image(width: width, height: height, samples: out)
    }
}
