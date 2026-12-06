// SPDX-License-Identifier: MIT
import Foundation
import Testing
@testable import X1ScanCore
import X1Image
import X1Transport

/// Lot 3c, step B: the values under the pointer and at the frozen points,
/// against the CPU reference of the rendering.
struct DensitometerTests {
    static func uniform(_ value: [UInt16], width: Int = 40, height: Int = 30) -> RGB16Image {
        var samples: [UInt16] = []
        samples.reserveCapacity(width * height * 3)
        for _ in 0..<(width * height) { samples.append(contentsOf: value) }
        return RGB16Image(width: width, height: height, samples: samples)
    }

    static func developed() -> ConversionParameters {
        var tones = ToneSettings()
        tones.rendering = .contrasted
        tones.exposure = 0.2
        tones.whites = 20
        var color = ColorSettings()
        color.global = PrinterPoints(cyan: 3, magenta: -2, yellow: 1)
        color.saturation = 15
        return RenderMeasuresTests.negativeParameters().developed(tones, color: color)
    }

    /// A uniform area reads what the export writes at each of its pixels.
    @Test func uniformAreaReadsTheRendering() throws {
        let parameters = Self.developed()
        let image = Self.uniform([21_000, 9_000, 4_200])
        let center = PixelCoordinate(x: 20, y: 15)
        for cell in [1, 2, 4] {
            let reading = try #require(RenderedReading.read(image.samples, width: 40, height: 30, at: center,
                                                            cell: cell, parameters: parameters))
            let exported = ConversionCPU.render(image, parameters: parameters).samples
            let i = (15 * 40 + 20) * 3
            #expect(reading.rendered == Array(exported[i..<i + 3]), "cell \(cell)")
            #expect(reading.side == 5 * cell)
            if let engine = RenderEngine.shared, let gpu = engine.convert(Array(image.samples.prefix(3)), parameters: parameters) {
                for c in 0..<3 { #expect(abs(Int(gpu[c]) - Int(reading.rendered[c])) <= 2, "GPU channel \(c)") }
            }
        }
    }

    /// The mean transmissions of the area, then the rendering; densities of that mean.
    @Test func areaMeanThenRendering() throws {
        let parameters = Self.developed()
        // Left half one value, right half another: a 5 × 5 area at the border mixes them.
        let width = 20, height = 10
        var samples: [UInt16] = []
        for _ in 0..<height {
            for x in 0..<width { samples.append(contentsOf: x < 10 ? [30_000, 12_000, 6_000] : [10_000, 4_000, 2_000]) }
        }
        let center = PixelCoordinate(x: 10, y: 5)  // columns 8...12: two of the first value, three of the second
        let reading = try #require(RenderedReading.read(samples, width: width, height: height, at: center,
                                                        cell: 1, parameters: parameters))
        let mean: [Double] = [0, 1, 2].map { (c: Int) -> Double in
            let first: Double = [30_000.0, 12_000, 6_000][c] * 2
            let second: Double = [10_000.0, 4_000, 2_000][c] * 3
            return (first + second) / 5 / 65_535
        }
        let light = parameters.apply((mean[0], mean[1], mean[2]))
        let expected: [UInt16] = [light.0, light.1, light.2].map { (v: Double) -> UInt16 in
            UInt16((min(max(v, 0), 1) * 65_535).rounded())
        }
        #expect(reading.rendered == expected)
        for c in 0..<3 { #expect(abs(reading.densities[c] - FilmMath.density(mean[c])) < 1e-9) }
    }

    @Test func withoutConversionTheCorrectedValues() throws {
        let image = Self.uniform([1_000, 20_000, 65_535])
        let reading = try #require(RenderedReading.read(image.samples, width: 40, height: 30,
                                                        at: PixelCoordinate(x: 5, y: 5), cell: 1, parameters: nil))
        #expect(reading.rendered == [1_000, 20_000, 65_535])
        #expect(abs(reading.densities[1] - FilmMath.density(20_000.0 / 65_535)) < 1e-9)
        let off = try #require(RenderedReading.read(image.samples, width: 40, height: 30,
                                                    at: PixelCoordinate(x: 5, y: 5), cell: 1, parameters: .off))
        #expect(off.rendered == reading.rendered)
    }

    /// Near the edges the pixel alone; outside, nothing.
    @Test func edgesAndOutside() throws {
        var image = Self.uniform([5_000, 5_000, 5_000])
        image.samples[0] = 40_000
        let corner = try #require(RenderedReading.read(image.samples, width: 40, height: 30,
                                                       at: PixelCoordinate(x: 0, y: 0), cell: 3, parameters: nil))
        #expect(corner.side == 1 && corner.rendered == [40_000, 5_000, 5_000])
        #expect(RenderedReading.read(image.samples, width: 40, height: 30, at: PixelCoordinate(x: 40, y: 0),
                                     cell: 1, parameters: nil) == nil)
        #expect(RenderedReading.read(image.samples, width: 40, height: 30, at: PixelCoordinate(x: -1, y: 3),
                                     cell: 1, parameters: nil) == nil)
    }

    @Test func frozenPointsToggle() throws {
        var points: [MeasurePoint] = []
        for i in 0..<4 {
            points = try #require(MeasurePoint.toggled(points, at: PixelCoordinate(x: i * 100, y: 0), reach: 5, cell: 2))
        }
        #expect(points.map(\.number) == [1, 2, 3, 4])
        #expect(points[0].cell == 2)
        #expect(MeasurePoint.toggled(points, at: PixelCoordinate(x: 50, y: 50), reach: 5, cell: 1) == nil, "at most 4")
        // A click near point 2 removes it; the next point takes number 2 again.
        points = try #require(MeasurePoint.toggled(points, at: PixelCoordinate(x: 103, y: 2), reach: 5, cell: 1))
        #expect(points.map(\.number) == [1, 3, 4])
        points = try #require(MeasurePoint.toggled(points, at: PixelCoordinate(x: 500, y: 0), reach: 5, cell: 1))
        #expect(points.map(\.number) == [1, 2, 3, 4] && points[1].pixel == PixelCoordinate(x: 500, y: 0))
        // Pixels 3 times taller than wide: 2 rows away is 6 across, out of reach.
        let tall = try #require(MeasurePoint.toggled([MeasurePoint(number: 1, pixel: PixelCoordinate(x: 0, y: 0), cell: 1)],
                                                     at: PixelCoordinate(x: 0, y: 2), reach: 5, aspect: 3, cell: 1))
        #expect(tall.count == 2)
    }
}

/// Step B in the model: the reading follows the settings, the points stay
/// on their image, Esc clears them last.
@MainActor
struct DensitometerModelTests {
    @Test func pointsAndReadings() async throws {
        let suite = "X1ScanCoreTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = AppModel(virtualScanner: { try TestFixtures.scanner() },
                             inspector: ScannerInspector { FakeConnection(responses: [:], openError: TransportError.deviceBusy) },
                             defaults: defaults, renderEngine: nil)
        #expect(!model.toggleMeasurePoint(at: PixelCoordinate(x: 1, y: 1)), "no image")
        model.startPreview()
        await model.session.waitUntilIdle()
        model.refreshImage()
        let image = try #require(model.currentImage)
        let pixel = PixelCoordinate(x: image.width / 2, y: image.height / 2)
        let raw = try #require(model.renderedReading(at: pixel))
        #expect(raw.rendered.count == 3 && raw.densities.count == 3)

        model.setFilmType(.colorNegative)
        #expect(model.renderedReading(at: pixel) == nil, "not measured yet: no value rather than a wrong one")
        let parameters = model.conversionParameters()
        let converted = try #require(model.renderedReading(at: pixel))
        let expected = try #require(RenderedReading.read(image.corrected, width: image.width, height: image.height,
                                                         at: pixel, cell: model.greyPipetteCell, parameters: parameters))
        #expect(converted == expected)
        #expect(converted.densities == raw.densities, "the film's densities do not depend on the settings")

        #expect(model.toggleMeasurePoint(at: pixel))
        #expect(model.toggleMeasurePoint(at: PixelCoordinate(x: 10, y: 10)))
        #expect(model.measurePoints.map(\.number) == [1, 2])
        let point = model.measurePoints[0]
        #expect(model.reading(of: point) == converted)
        var tones = model.toneSettings
        tones.exposure = 0.5
        model.setTones(tones)
        #expect(model.reading(of: point) != converted, "a frozen point follows the settings")

        // Esc: a pipette first, the points last.
        model.tools.selected = .greyPipette
        model.escape()
        #expect(model.measurePoints.count == 2 && model.tools.selected != .greyPipette)
        model.escape()
        #expect(model.measurePoints.isEmpty)

        // Another image: the points go.
        model.toggleMeasurePoint(at: pixel)
        model.startPreview()
        #expect(model.measurePoints.isEmpty)
        await model.session.waitUntilIdle()
    }
}
