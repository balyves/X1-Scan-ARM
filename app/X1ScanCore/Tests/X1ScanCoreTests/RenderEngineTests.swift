// SPDX-License-Identifier: MIT
import Foundation
import Testing
@testable import X1ScanCore
import X1Image

/// Lot 3a, step 4: the GPU kernel against its CPU reference, the pyramid,
/// and the screen against the export. One test at a time: on the CI's
/// virtual GPU, conversions in parallel only queue on the engine's lock (2026-12-06).
@Suite(.serialized)
struct RenderEngineTests {
    static func noise(width: Int, height: Int, seed: UInt32 = 7) -> RGB16Image {
        var state = seed
        let samples: [UInt16] = (0..<(width * height * 3)).map { (_: Int) -> UInt16 in
            state = state &* 1_664_525 &+ 1_013_904_223
            return UInt16(truncatingIfNeeded: state >> 16)
        }
        return RGB16Image(width: width, height: height, samples: samples)
    }

    static let modes: [ConversionParameters] = [
        ConversionParameters(mode: .positive, low: [0.05, 0.1, 0.0], high: [0.9, 0.8, 1.0]),
        ConversionParameters(mode: .colorNegative, base: [0.8, 0.45, 0.25], low: [0.1, 0.15, 0.05], high: [2.0, 2.2, 1.9]),
        ConversionParameters(mode: .blackAndWhiteNegative, base: [0.7, 0.7, 0.7], low: [0.05, 0.05, 0.05], high: [1.8, 1.8, 1.8]),
    ]

    /// The GPU and the CPU reference agree within 2 steps of 16 bits (plan of lot 3a).
    @Test(.enabled(if: RenderEngine.shared != nil, "no Metal device"))
    func gpuMatchesTheCPUReference() throws {
        let engine = try #require(RenderEngine.shared)
        let image = Self.noise(width: 257, height: 131)
        for parameters in Self.modes {
            let gpu = try #require(engine.convert(image.samples, parameters: parameters))
            let cpu = ConversionCPU.render(image, parameters: parameters).samples
            var worst = 0
            for (a, b) in zip(gpu, cpu) { worst = max(worst, abs(Int(a) - Int(b))) }
            #expect(worst <= 2, "\(parameters.mode): \(worst) steps")
        }
    }

    @Test func offLeavesThePixels() {
        let image = Self.noise(width: 8, height: 8)
        #expect(Conversion.render(image, parameters: .off) == image)
    }

    @Test func pyramidHalvesDownToTheSmallestSide() {
        let image = Self.noise(width: 4_100, height: 1_500)
        let pyramid = ImagePyramid(image)
        let sizes: [Int] = pyramid.levels.map(\.width)
        #expect(sizes == [4_100, 2_050, 1_025, 512])
        #expect(pyramid.levels[1].height == 750)
        #expect(pyramid.levelIndex(forScale: 1) == 0)
        #expect(pyramid.levelIndex(forScale: 0.5) == 1)
        #expect(pyramid.levelIndex(forScale: 0.3) == 1)
        #expect(pyramid.levelIndex(forScale: 0.01) == 3)
    }

    @Test func boxAverage() {
        let image = RGB16Image(width: 2, height: 2, samples: [0, 0, 0, 4, 8, 12, 8, 4, 0, 12, 12, 12])
        #expect(ImagePyramid.half(image).samples == [6, 6, 6])
    }

    /// The screen converts a reduced level, the export the full image, with
    /// the same parameters: on a smooth image they differ by 1 % at most.
    @Test func screenMatchesExportOnASmoothImage() {
        let width = 512, height = 256
        let base: [Double] = [0.8, 0.45, 0.25]
        let samples: [UInt16] = (0..<(width * height * 3)).map { (i: Int) -> UInt16 in
            let x: Int = (i / 3) % width
            let y: Int = (i / 3) / width
            let density: Double = 0.1 + 1.6 * Double(x) / Double(width) + 0.3 * Double(y) / Double(height)
            let transmission: Double = base[i % 3] * pow(10.0, -density)
            let value: Double = (transmission * 65_535).rounded()
            return UInt16(value)
        }
        let image = RGB16Image(width: width, height: height, samples: samples)
        var settings = ConversionSettings(filmType: .colorNegative)
        settings.base = FilmBase(transmission: base, origin: .measured)
        let parameters = ConversionAnalysis.parameters(for: image, settings: settings, frame: nil)
        let export = ImagePyramid.half(Conversion.render(image, parameters: parameters))
        let screen = Conversion.render(ImagePyramid.half(image), parameters: parameters)
        var worst = 0
        for (a, b) in zip(export.samples, screen.samples) { worst = max(worst, abs(Int(a) - Int(b))) }
        #expect(Double(worst) <= 0.01 * 65_535, "\(worst) steps")
    }
}
