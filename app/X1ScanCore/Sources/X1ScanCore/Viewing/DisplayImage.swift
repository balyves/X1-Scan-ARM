// SPDX-License-Identifier: MIT
import Foundation
import CoreGraphics
import X1Image

/// Builds the `CGImage` the canvas shows.
///
/// The samples are the corrected 16-bit values (the export), tagged with a
/// linear colour space so that ColorSync converts them for the display.
/// **[hypothesis]** The X1's primaries are not known: linear sRGB is a
/// provisional choice (decisions.md), to be replaced by a scanner profile.
public enum DisplayImage {
    public static var colorSpaceName: CFString { CGColorSpace.linearSRGB }

    public static func make(from image: PreviewImage) -> CGImage? {
        make(width: image.width, height: image.height, samples: image.corrected)
    }

    /// A converted image or a pyramid level (lot 3a): linear values, as the export writes them.
    public static func make(from image: RGB16Image) -> CGImage? {
        make(width: image.width, height: image.height, samples: image.samples)
    }

    static func make(width: Int, height: Int, samples: [UInt16]) -> CGImage? {
        guard height > 0, width > 0, let space = CGColorSpace(name: colorSpaceName) else { return nil }
        let bytesPerRow = width * 6
        let data = samples.withUnsafeBufferPointer { Data(buffer: $0) }  // host order: little-endian
        guard let provider = CGDataProvider(data: data as CFData) else { return nil }
        let info = CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue | CGImageByteOrderInfo.order16Little.rawValue)
        return CGImage(width: width, height: height, bitsPerComponent: 16, bitsPerPixel: 48,
                       bytesPerRow: bytesPerRow, space: space, bitmapInfo: info, provider: provider,
                       decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}
