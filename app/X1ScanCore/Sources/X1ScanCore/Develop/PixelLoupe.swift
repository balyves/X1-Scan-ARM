// SPDX-License-Identifier: MIT
import Foundation

/// What the pixel loupe shows around the pointer (lot 3a, base pipette; the
/// neutral grey pipette of lot 3b uses the same reading): an enlarged grid of
/// pixels, the measured area in its centre, its mean, densities and spread.
public struct LoupeReading: Sendable, Equatable {
    /// Side of the enlarged grid, in source pixels (odd: the pointer in the middle).
    public static let gridSide = 15
    /// Side of the measured area, in source pixels (5 × 5 by default).
    public static let areaSide = 5
    /// Above this standard deviation of the densities (any channel) the area
    /// is not uniform: a warning, the measure is still possible.
    public static let uniformityLimit = 0.03

    /// The pixel under the pointer, the centre of the area.
    public var center: PixelCoordinate
    /// `gridSide` × `gridSide` pixels, row by row, linear transmissions R G B
    /// (0...1); nil outside the image.
    public var grid: [[Double]?]
    /// Mean transmissions of the area, R G B.
    public var transmission: [Double]
    /// Densities of the mean, R G B.
    public var densities: [Double] { transmission.map(FilmMath.density) }
    /// The largest standard deviation of the pixels' densities in the area, among R G B.
    public var spread: Double
    public var isUniform: Bool { spread <= Self.uniformityLimit }

    /// The grid as the screen shows the image (lot 3a): mirrored, then turned
    /// by quarter turns clockwise, like `Orientation`, so that moving the
    /// pointer to the right moves the loupe's content to the right too.
    public func grid(oriented orientation: Orientation) -> [[Double]?] {
        let n = Self.gridSide
        var out = [[Double]?](repeating: nil, count: n * n)
        for y in 0..<n {
            for x in 0..<n {
                var (dx, dy) = (orientation.mirrored ? n - 1 - x : x, y)
                for _ in 0..<orientation.quarterTurns { (dx, dy) = (n - 1 - dy, dx) }
                out[dy * n + dx] = grid[y * n + x]
            }
        }
        return out
    }

    /// The reading at `center` in RGB 16-bit `samples`; nil when the area is
    /// not entirely inside the rows received.
    ///
    /// `cell`: the side of a loupe cell in source pixels, each cell the mean
    /// of its pixels (lot 3b, user's tests of 2026-12-04: the grey pipette
    /// measures an area sized to the screen, so that the film's grain
    /// averages out). The measured area is `areaSide` × `areaSide` cells;
    /// `spread` is taken between its cells, so that it tells texture and
    /// edges, not grain. With `cell` 1, the base pipette's single pixels.
    public static func read(_ samples: [UInt16], width: Int, height: Int, at center: PixelCoordinate,
                            areaSide: Int = LoupeReading.areaSide, cell: Int = 1) -> LoupeReading? {
        let cell = max(cell, 1)
        let span = areaSide * cell
        let low = span / 2
        guard width > 0, height > 0, samples.count >= width * height * 3,
              center.x - low >= 0, center.y - low >= 0, center.x - low + span <= width,
              center.y - low + span <= height else { return nil }
        /// The mean transmissions of the cell whose top left pixel is (x0, y0); nil outside.
        func cellMean(_ x0: Int, _ y0: Int) -> [Double]? {
            guard x0 >= 0, y0 >= 0, x0 + cell <= width, y0 + cell <= height else { return nil }
            var sums = [0.0, 0.0, 0.0]
            for y in y0..<(y0 + cell) {
                for x in x0..<(x0 + cell) {
                    let i = (y * width + x) * 3
                    sums[0] += Double(samples[i])
                    sums[1] += Double(samples[i + 1])
                    sums[2] += Double(samples[i + 2])
                }
            }
            let n = Double(cell * cell) * 65_535
            return sums.map { $0 / n }
        }
        // Cells laid so that the area's cells sit in the middle of the grid.
        let origin = (x: center.x - low, y: center.y - low)
        let margin = (gridSide - areaSide) / 2
        var grid: [[Double]?] = []
        grid.reserveCapacity(gridSide * gridSide)
        var area: [[Double]] = []
        for row in 0..<gridSide {
            for column in 0..<gridSide {
                let mean = cellMean(origin.x + (column - margin) * cell, origin.y + (row - margin) * cell)
                grid.append(mean)
                if (margin..<(margin + areaSide)).contains(row), (margin..<(margin + areaSide)).contains(column), let mean {
                    area.append(mean)
                }
            }
        }
        let count = Double(area.count)
        var transmission = [0.0, 0.0, 0.0]
        for value in area { for c in 0..<3 { transmission[c] += value[c] / count } }
        let spread = (0..<3).map { (c: Int) -> Double in
            let densities = area.map { FilmMath.density($0[c]) }
            let mean = densities.reduce(0, +) / count
            return (densities.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / count).squareRoot()
        }.max() ?? 0
        return LoupeReading(center: center, grid: grid, transmission: transmission.map(FilmMath.clampTransmission),
                            spread: spread)
    }
}
