// SPDX-License-Identifier: MIT
import Foundation

/// What the densitometer reads at a point of the image (lot 3c, step B):
/// the values the export writes there and the film's densities. The area is
/// the grey pipette's (`LoupeReading`, 5 × 5 cells sized to the zoom, so that
/// the grain averages out): its mean transmissions, then the rendering
/// (`ConversionParameters.apply`: the conversion, the tones, the colour).
/// Rendering the mean, not averaging the rendered pixels: the values of a
/// uniform area are those of each of its pixels, as `ConversionCPU.render`
/// gives them (tested), and the grey pipette measures the same thing.
public struct RenderedReading: Sendable, Hashable {
    /// The pixel read, the centre of the area.
    public var center: PixelCoordinate
    /// Side of the area, in source pixels (1 near the image's edges: the pixel alone).
    public var side: Int
    /// The values as exported, linear 16-bit, R G B: the rendering of the
    /// area's mean; without a conversion, the mean itself (the corrected values).
    public var rendered: [UInt16]
    /// The film's densities of the area's mean (corrected values), R G B.
    public var densities: [Double]

    public init(center: PixelCoordinate, side: Int, rendered: [UInt16], densities: [Double]) {
        self.center = center
        self.side = side
        self.rendered = rendered
        self.densities = densities
    }

    /// The reading at `center` of `samples` (corrected RGB 16-bit, `width` ×
    /// `height`), cells of `cell` source pixels; `parameters` nil (or off):
    /// no conversion. Near the edges, where the area does not fit, the pixel
    /// alone. Nil outside the image or the rows received.
    public static func read(_ samples: [UInt16], width: Int, height: Int, at center: PixelCoordinate,
                            cell: Int, parameters: ConversionParameters?) -> RenderedReading? {
        let cell = max(cell, 1)
        let area: (reading: LoupeReading, side: Int)
        if let reading = LoupeReading.read(samples, width: width, height: height, at: center, cell: cell) {
            area = (reading, LoupeReading.areaSide * cell)
        } else if let reading = LoupeReading.read(samples, width: width, height: height, at: center, areaSide: 1) {
            area = (reading, 1)
        } else {
            return nil
        }
        let t = area.reading.transmission
        let light: [Double]
        if let parameters, parameters.mode != .off {
            let v = parameters.apply((t[0], t[1], t[2]))
            light = [v.0, v.1, v.2]
        } else {
            light = t
        }
        let rendered = light.map { (value: Double) -> UInt16 in UInt16((min(max(value, 0), 1) * 65_535).rounded()) }
        return RenderedReading(center: center, side: area.side, rendered: rendered, densities: area.reading.densities)
    }
}

/// A point frozen on the image (lot 3c, step B): its values stay in
/// Information › Measures while the settings move. Numbered 1 to
/// `maximumCount`; the cell is the one of the zoom it was frozen at, so that
/// zooming afterwards does not change what it measures. Not in the recipe.
public struct MeasurePoint: Sendable, Hashable, Identifiable {
    public static let maximumCount = 4
    public var number: Int
    public var pixel: PixelCoordinate
    public var cell: Int
    public var id: Int { number }

    public init(number: Int, pixel: PixelCoordinate, cell: Int) {
        self.number = number
        self.pixel = pixel
        self.cell = cell
    }

    /// The points after a ⌥-click at `pixel`: the point within `reach`
    /// removed (the nearest), otherwise a new point with the smallest free
    /// number; nil when all the numbers are taken (nothing changes). `reach`
    /// in source pixels across; a pixel is `aspect` times taller than wide.
    public static func toggled(_ points: [MeasurePoint], at pixel: PixelCoordinate, reach: Double,
                               aspect: Double = 1, cell: Int) -> [MeasurePoint]? {
        func distance(_ point: MeasurePoint) -> Double {
            hypot(Double(point.pixel.x - pixel.x), Double(point.pixel.y - pixel.y) * aspect)
        }
        if let nearest = points.min(by: { distance($0) < distance($1) }), distance(nearest) <= reach {
            return points.filter { $0.number != nearest.number }
        }
        guard let number = (1...maximumCount).first(where: { n in !points.contains { $0.number == n } }) else { return nil }
        return (points + [MeasurePoint(number: number, pixel: pixel, cell: max(cell, 1))]).sorted { $0.number < $1.number }
    }
}
