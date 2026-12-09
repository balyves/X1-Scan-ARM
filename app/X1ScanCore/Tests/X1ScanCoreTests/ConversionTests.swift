// SPDX-License-Identifier: MIT
import CoreGraphics
import Foundation
import Testing
@testable import X1ScanCore
import X1Image

/// Lot 3a, step 3: densities, base, inversion, levels, analysis margin, recipe v3.
struct ConversionTests {
    static func sample(_ t: Double) -> UInt16 { UInt16((t * 65_535).rounded()) }

    /// A synthetic negative: a clear edge of `edge` columns at the base, light
    /// beside the film in column 0 (saturated), and an image of densities
    /// above the base growing left to right.
    static func negative(width: Int = 200, height: Int = 50, edge: Int = 10,
                         base: [Double] = [0.8, 0.45, 0.25]) -> RGB16Image {
        var samples: [UInt16] = []
        samples.reserveCapacity(width * height * 3)
        for _ in 0..<height {
            for x in 0..<width {
                for c in 0..<3 {
                    let t: Double
                    if x == 0 {
                        t = 1  // light beside the film
                    } else if x <= edge {
                        t = base[c]
                    } else {
                        let density = 0.1 + 1.9 * Double(x - edge) / Double(width - edge)
                        t = base[c] * pow(10, -density)
                    }
                    samples.append(sample(t))
                }
            }
        }
        return RGB16Image(width: width, height: height, samples: samples)
    }

    @Test func densities() {
        #expect(FilmMath.density(1) == 0)
        #expect(abs(FilmMath.density(0.1) - 1) < 1e-12)
        #expect(abs(FilmMath.density(0.01) - 2) < 1e-12)
        // No infinite density: one step of 16 bits at most.
        #expect(abs(FilmMath.density(0) - log10(65_535)) < 1e-9)
        let base = FilmBase(transmission: [0.8, 0.45, 0.25], origin: .measured)
        #expect(abs(base.densities[2] - (-log10(0.25))) < 1e-12)
    }

    @Test func srgbDecodeEnds() {
        #expect(FilmMath.srgbDecode(0) == 0)
        #expect(abs(FilmMath.srgbDecode(1) - 1) < 1e-12)
        #expect(abs(FilmMath.srgbDecode(0.5) - 0.214_041) < 1e-6)
    }

    /// The edge is found, light beside the film left out (user's decision of 2026-11-29).
    @Test func estimatedBaseIsTheClearEdgeNotTheLightBeside() throws {
        let base = try #require(ConversionAnalysis.estimateBase(Self.negative()))
        let expected: [Double] = [0.8, 0.45, 0.25]
        for c in 0..<3 { #expect(abs(base[c] - expected[c]) < 1e-4, "channel \(c): \(base[c])") }
    }

    @Test func noBaseWhenEverythingIsSaturated() {
        let image = RGB16Image(width: 4, height: 4, samples: [UInt16](repeating: 65_535, count: 48))
        #expect(ConversionAnalysis.estimateBase(image) == nil)
    }

    /// Density above the base, per channel, then inverted: the base becomes
    /// black, the densest part white, and the orange mask is gone (equal channels).
    @Test func colourNegativeInverts() {
        let parameters = ConversionParameters(mode: .colorNegative, base: [0.8, 0.45, 0.25],
                                              low: [0, 0, 0], high: [2, 2, 2])
        let atBase = parameters.apply((0.8, 0.45, 0.25))
        #expect(atBase.0 < 1e-9 && atBase.1 < 1e-9 && atBase.2 < 1e-9)
        let dense = parameters.apply((0.8 * 0.01, 0.45 * 0.01, 0.25 * 0.01))  // density 2 above the base
        #expect(abs(dense.0 - 1) < 1e-9 && abs(dense.1 - 1) < 1e-9 && abs(dense.2 - 1) < 1e-9)
        let middle = parameters.apply((0.8 * 0.1, 0.45 * 0.1, 0.25 * 0.1))   // density 1: half way
        #expect(abs(middle.0 - FilmMath.srgbDecode(0.5)) < 1e-9)
        #expect(abs(middle.0 - middle.1) < 1e-9 && abs(middle.1 - middle.2) < 1e-9, "no cast left")
    }

    /// Black and white: the three channels averaged in transmission, then one density.
    @Test func blackAndWhiteUsesTheMean() {
        let parameters = ConversionParameters(mode: .blackAndWhiteNegative, base: [0.6, 0.6, 0.6],
                                              low: [0, 0, 0], high: [1, 1, 1])
        let t = (0.03, 0.06, 0.09)  // mean 0.06: density 1 above the base
        #expect(abs(parameters.working(t, channel: 0) - 1) < 1e-12)
        let out = parameters.apply(t)
        #expect(abs(out.0 - 1) < 1e-9 && out.0 == out.1 && out.1 == out.2)
    }

    @Test func positiveStretchesLinearly() {
        let parameters = ConversionParameters(mode: .positive, low: [0.1, 0.2, 0.0], high: [0.9, 0.6, 1.0])
        let out = parameters.apply((0.5, 0.4, 0.25))
        #expect(abs(out.0 - 0.5) < 1e-12 && abs(out.1 - 0.5) < 1e-12 && abs(out.2 - 0.25) < 1e-12)
        #expect(ConversionParameters.off.apply((0.3, 0.2, 0.1)) == (0.3, 0.2, 0.1))
    }

    @Test func analysisRegionLeavesTheMargin() {
        let whole = ConversionAnalysis.analysisRegion(width: 1_000, height: 500, frame: nil, margin: 0.03)
        #expect(whole == PixelRect(x: 30, y: 15, width: 940, height: 470))
        let framed = ConversionAnalysis.analysisRegion(width: 1_000, height: 500,
                                                       frame: PixelRect(x: 100, y: 100, width: 200, height: 100), margin: 0.10)
        #expect(framed == PixelRect(x: 120, y: 110, width: 160, height: 80))
        #expect(ConversionAnalysis.analysisRegion(width: 10, height: 10, frame: nil, margin: 0) == PixelRect(x: 0, y: 0, width: 10, height: 10))
    }

    /// The levels come from the analysis area: with the edge inside it, the
    /// black level is at the base or below; with a margin past the edge, it is the image's.
    @Test func marginChangesTheLevels() {
        let image = Self.negative(width: 200, height: 50, edge: 10)
        var settings = ConversionSettings(filmType: .colorNegative)
        settings.base = FilmBase(transmission: [0.8, 0.45, 0.25], origin: .measured)
        settings.setMargin(0)
        let withEdge = ConversionAnalysis.parameters(for: image, settings: settings, frame: nil)
        settings.setMargin(0.10)  // 20 columns: past the edge
        let withoutEdge = ConversionAnalysis.parameters(for: image, settings: settings, frame: nil)
        // The edge (density 0) and the light beside the film (below 0) are in the area.
        #expect(withEdge.low[1] <= 0.01)
        #expect(withoutEdge.low[1] > 0.15)
        #expect(abs(withoutEdge.high[1] - 1.81) < 0.05, "\(withoutEdge.high[1])")
    }

    @Test func undoneConversionIsOff() {
        var settings = ConversionSettings(filmType: .colorNegative)
        settings.enabled = false
        #expect(ConversionAnalysis.parameters(for: Self.negative(), settings: settings, frame: nil) == .off)
    }

    @Test func cpuRenderOfANegativeGivesAPositiveRamp() {
        let image = Self.negative(width: 120, height: 4, edge: 10)
        var settings = ConversionSettings(filmType: .colorNegative)
        settings.setMargin(0.10)
        let parameters = ConversionAnalysis.parameters(for: image, settings: settings, frame: nil)
        let rendered = ConversionCPU.render(image, parameters: parameters)
        // Left to right the density grows: the positive gets brighter, channels equal.
        let row: [UInt16] = Array(rendered.samples[0..<(120 * 3)])
        let greens: [UInt16] = stride(from: 1, to: row.count, by: 3).map { row[$0] }
        #expect(greens[30] < greens[60] && greens[60] < greens[100])
        let r = Int(row[60 * 3]), g = Int(row[60 * 3 + 1]), b = Int(row[60 * 3 + 2])
        #expect(abs(r - g) < 700 && abs(g - b) < 700, "\(r) \(g) \(b)")
    }

    @Test func marginIsClamped() {
        var settings = ConversionSettings()
        settings.setMargin(0.5)
        #expect(settings.analysisMargin == 0.10)
        settings.setMargin(-1)
        #expect(settings.analysisMargin == 0)
    }
}

struct RecipeV3Tests {
    @Test func conversionRoundTrip() throws {
        var recipe = Recipe()
        var conversion = ConversionSettings(filmType: .colorNegative)
        conversion.base = FilmBase(transmission: [0.8, 0.45, 0.25], origin: .measured,
                                   point: CGPoint(x: 12, y: 340), size: 5, roll: "Lot-A")
        conversion.setMargin(0.05)
        recipe.conversion = conversion
        let data = try recipe.jsonData()
        #expect(try Recipe.decode(from: data) == recipe)
        let text = String(decoding: data, as: UTF8.self)
        #expect(text.contains(#""filmType" : "colorNegative""#) && text.contains(#""origin" : "measured""#))
    }

    @Test func version2IsStillRead() throws {
        let json = #"{"version":2,"orientation":{"quarterTurns":2,"mirrored":false},"master":{"file":"X1-001.dng","sha256":"00"}}"#
        let recipe = try Recipe.decode(from: Data(json.utf8))
        #expect(recipe.version == 6 && recipe.conversion == nil && recipe.master?.file == "X1-001.dng")
    }

    /// A base edited by hand (two values, or 0): the recipe is refused, never reaches the conversion.
    @Test func damagedBaseIsRefused() {
        let two = #"{"version":3,"conversion":{"base":{"transmission":[0.5,0.5],"origin":"measured"}}}"#
        let zero = #"{"version":3,"conversion":{"base":{"transmission":[0.5,0,0.2],"origin":"measured"}}}"#
        #expect(throws: (any Error).self) { try Recipe.decode(from: Data(two.utf8)) }
        #expect(throws: (any Error).self) { try Recipe.decode(from: Data(zero.utf8)) }
    }

    @Test func missingFieldsTakeTheirDefaults() throws {
        let json = #"{"version":3,"conversion":{"filmType":"blackAndWhiteNegative","analysisMargin":0.4}}"#
        let recipe = try Recipe.decode(from: Data(json.utf8))
        #expect(recipe.conversion?.filmType == .blackAndWhiteNegative)
        #expect(recipe.conversion?.enabled == true && recipe.conversion?.analysisMargin == 0.10)
        #expect(recipe.conversion?.profile == .neutral && recipe.conversion?.base == nil)
    }
}

/// User's tests of 2026-11-29: a band outside the film along an edge set the levels.
struct FilmAreaTests {
    /// 400 × 300: a dark neutral band (the holder, 5 %) in columns 0-29, a
    /// light band (light beside the film) in rows 0-14, film elsewhere.
    static func image(textureInBand: Bool = false) -> RGB16Image {
        var samples: [UInt16] = []
        samples.reserveCapacity(400 * 300 * 3)
        for y in 0..<300 {
            for x in 0..<400 {
                let film: [Double] = [0.55, 0.36, 0.27].map { (t: Double) -> Double in t * (0.6 + 0.4 * Double((x * 7 + y * 3) % 50) / 50) }
                var t: [Double] = film
                if x < 30 {
                    let texture: Double = textureInBand ? 1 + Double(x % 10) / 3 : 1  // varies across the band
                    t = [0.05, 0.05, 0.05].map { (v: Double) -> Double in v * texture }
                }
                if y < 15 { t = [0.93, 0.93, 0.93] }
                for c in 0..<3 { samples.append(UInt16((t[c] * 65_535).rounded())) }
            }
        }
        return RGB16Image(width: 400, height: 300, samples: samples)
    }

    @Test func bandsOutsideTheFilmAreLeftOut() {
        let area = ConversionAnalysis.filmArea(Self.image(), within: PixelRect(x: 0, y: 0, width: 400, height: 300))
        #expect(area.x >= 30 && area.x <= 34 && area.y >= 15 && area.y <= 19, "\(area)")
        #expect(area.x + area.width == 400 && area.y + area.height == 300)
    }

    @Test func noBandNoChange() {
        let samples: [UInt16] = (0..<(400 * 100 * 3)).map { (i: Int) -> UInt16 in
            let x: Int = (i / 3) % 400
            let t: Double = 0.4 * pow(10, -0.8 * Double(x) / 400)
            return UInt16((t * 65_535).rounded())
        }
        let image = RGB16Image(width: 400, height: 100, samples: samples)
        let frame = PixelRect(x: 0, y: 0, width: 400, height: 100)
        #expect(ConversionAnalysis.filmArea(image, within: frame) == frame)
    }

    /// At margin 0 the band no longer sets the white: the levels are the film's.
    @Test func marginZeroIsEnough() {
        var settings = ConversionSettings(filmType: .colorNegative)
        settings.base = FilmBase(transmission: [0.55, 0.36, 0.27], origin: .measured)
        settings.setMargin(0)
        let parameters = ConversionAnalysis.parameters(for: Self.image(), settings: settings, frame: nil)
        // The film's densest part is at most log10(1 / 0.6) ≈ 0.22 above the base; the band would be above 1.
        #expect(parameters.high.allSatisfy { $0 < 0.3 }, "\(parameters.high)")
    }

    /// Lot 3b, step B3 (user's question of 2026-11-30): the threshold of 0.4
    /// also serves masters, linear from the start. A simulated master, its
    /// pixels linear: the holder's edge along the right side at about 2.4 D,
    /// its columns spread as measured on the user's B&W 3F once linearised
    /// (up to ±0.15 in log, and a few columns 0.25 above: dust, a scratch).
    /// With lot 3a's 0.2 these columns made the band "not uniform" and it set
    /// the white; it is left out now, and so is the white it would have set.
    @Test func holderEdgeOnALinearMasterIsLeftOut() {
        let width = 600, height = 200, band = 60
        var samples: [UInt16] = []
        samples.reserveCapacity(width * height * 3)
        for y in 0..<height {
            for x in 0..<width {
                let t: Double
                if x >= width - band {
                    let column = x - (width - band)
                    // 2.4 D, column spread in log: ±0.15, and +0.25 every 13 columns.
                    let spread: Double = column % 13 == 0 ? 0.25 : 0.15 * sin(Double(column) * 0.7)
                    t = pow(10, -2.4 + spread)
                } else {
                    // The film: densities 0.2 to 1.3 above a neutral clear base of 0.8.
                    let density: Double = 0.2 + 1.1 * Double((x * 7 + y * 3) % 97) / 97
                    t = 0.8 * pow(10, -density)
                }
                let value = UInt16((t * 65_535).rounded())
                samples.append(value); samples.append(value); samples.append(value)
            }
        }
        let image = RGB16Image(width: width, height: height, samples: samples)
        let area = ConversionAnalysis.filmArea(image, within: PixelRect(x: 0, y: 0, width: width, height: height))
        #expect(area.x == 0 && area.x + area.width <= width - band && area.x + area.width >= width - band - 9, "\(area)")
        var settings = ConversionSettings(filmType: .blackAndWhiteNegative)
        settings.base = FilmBase(transmission: [0.8, 0.8, 0.8], origin: .measured)
        settings.setMargin(0)
        let parameters = ConversionAnalysis.parameters(for: image, settings: settings, frame: nil)
        // The film's densest part is 1.3 above the base; the band would be about 2.3.
        #expect(parameters.high.allSatisfy { $0 < 1.4 }, "\(parameters.high)")
    }

    /// A band that is not uniform (texture) is not taken for the holder: kept.
    @Test func texturedBandIsKept() {
        let area = ConversionAnalysis.filmArea(Self.image(textureInBand: true), within: PixelRect(x: 0, y: 0, width: 400, height: 300))
        #expect(area.x == 0, "\(area)")
    }

    /// Saturated and opaque pixels: left out of a negative's levels, kept in a slide's.
    @Test func saturatedAndOpaqueOnlyLeftOutOfANegative() {
        // A frame of film (0.2-0.6) with a few saturated and opaque pixels scattered (no band).
        let samples: [UInt16] = (0..<(200 * 100 * 3)).map { (i: Int) -> UInt16 in
            let pixel: Int = i / 3
            if pixel % 97 == 0 { return 65_535 }
            if pixel % 89 == 0 { return 0 }
            let t: Double = 0.2 + 0.4 * Double(pixel % 200) / 200
            return UInt16((t * 65_535).rounded())
        }
        let image = RGB16Image(width: 200, height: 100, samples: samples)
        var negative = ConversionSettings(filmType: .colorNegative)
        negative.base = FilmBase(transmission: [0.7, 0.7, 0.7], origin: .measured)
        negative.setMargin(0)
        let n = ConversionAnalysis.parameters(for: image, settings: negative, frame: nil)
        // Without the opaque pixels, the densest film is log10(0.7 / 0.2) ≈ 0.54 above the base.
        #expect(n.high.allSatisfy { $0 < 0.6 }, "\(n.high)")
        var slide = ConversionSettings(filmType: .positive)
        slide.setMargin(0)
        let p = ConversionAnalysis.parameters(for: image, settings: slide, frame: nil)
        #expect(p.high.allSatisfy { $0 > 0.99 } && p.low.allSatisfy { $0 < 0.01 }, "a slide keeps them: \(p.low) \(p.high)")
    }

    /// Nothing left to measure (all saturated): default levels, no crash.
    @Test func nothingToMeasure() {
        let image = RGB16Image(width: 30, height: 30, samples: [UInt16](repeating: 65_535, count: 30 * 30 * 3))
        var settings = ConversionSettings(filmType: .colorNegative)
        settings.base = FilmBase(transmission: [0.7, 0.7, 0.7], origin: .measured)
        let parameters = ConversionAnalysis.parameters(for: image, settings: settings, frame: nil)
        #expect(parameters.low == [0, 0, 0] && parameters.high == [2, 2, 2])
    }
}
