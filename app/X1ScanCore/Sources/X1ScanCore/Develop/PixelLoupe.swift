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
    public static func read(_ samples: [UInt16], width: Int, height: Int, at center: PixelCoordinate,
                            areaSide: Int = LoupeReading.areaSide) -> LoupeReading? {
        let half = areaSide / 2
        guard width > 0, height > 0, samples.count >= width * height * 3,
              center.x - half >= 0, center.y - half >= 0, center.x + half < width, center.y + half < height else { return nil }
        let gridHalf = gridSide / 2
        var grid: [[Double]?] = []
        grid.reserveCapacity(gridSide * gridSide)
        for dy in -gridHalf...gridHalf {
            for dx in -gridHalf...gridHalf {
                let x = center.x + dx, y = center.y + dy
                guard x >= 0, y >= 0, x < width, y < height else { grid.append(nil); continue }
                let i = (y * width + x) * 3
                grid.append([Double(samples[i]) / 65_535, Double(samples[i + 1]) / 65_535, Double(samples[i + 2]) / 65_535])
            }
        }
        var sums = [0.0, 0.0, 0.0]
        var densities: [[Double]] = [[], [], []]
        for y in (center.y - half)...(center.y + half) {
            for x in (center.x - half)...(center.x + half) {
                let i = (y * width + x) * 3
                for c in 0..<3 {
                    let t = Double(samples[i + c]) / 65_535
                    sums[c] += t
                    densities[c].append(FilmMath.density(t))
                }
            }
        }
        let count = Double(areaSide * areaSide)
        let spread = densities.map { values -> Double in
            let mean = values.reduce(0, +) / count
            return (values.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / count).squareRoot()
        }.max() ?? 0
        return LoupeReading(center: center, grid: grid, transmission: sums.map { FilmMath.clampTransmission($0 / count) },
                            spread: spread)
    }
}
