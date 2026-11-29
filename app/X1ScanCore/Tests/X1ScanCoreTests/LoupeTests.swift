// SPDX-License-Identifier: MIT
import Foundation
import Testing
@testable import X1ScanCore
import X1Image

/// Lot 3a, step 6: the pixel loupe and the base measured with the pipette.
struct LoupeTests {
    /// 40 × 30: a clear edge (base 0.8 0.45 0.25) in columns 0-9, image beyond, one hot pixel at (20, 10).
    static func samples(noisyEdge: Bool = false) -> [UInt16] {
        var out: [UInt16] = []
        for y in 0..<30 {
            for x in 0..<40 {
                let base: [Double] = [0.8, 0.45, 0.25]
                for c in 0..<3 {
                    var t = x < 10 ? base[c] : base[c] * 0.1
                    if noisyEdge, x < 10 { t *= (x + y).isMultiple(of: 2) ? 1.3 : 0.7 }
                    if x == 20 && y == 10 { t = 1 }
                    out.append(UInt16((min(t, 1) * 65_535).rounded()))
                }
            }
        }
        return out
    }

    @Test func areaMeanAndDensitiesOnTheEdge() throws {
        let reading = try #require(LoupeReading.read(Self.samples(), width: 40, height: 30, at: PixelCoordinate(x: 4, y: 15)))
        #expect(abs(reading.transmission[0] - 0.8) < 1e-4 && abs(reading.transmission[2] - 0.25) < 1e-4)
        #expect(abs(reading.densities[2] - (-log10(0.25))) < 1e-3)
        #expect(reading.isUniform && reading.spread < 1e-3)
        #expect(reading.grid.count == LoupeReading.gridSide * LoupeReading.gridSide)
        // The grid's first column is outside the image (x = 4 − 7 < 0).
        #expect(reading.grid[0] == nil && reading.grid[7 * 15 + 7] != nil)
    }

    @Test func nonUniformAreaIsFlagged() throws {
        let reading = try #require(LoupeReading.read(Self.samples(noisyEdge: true), width: 40, height: 30,
                                                    at: PixelCoordinate(x: 4, y: 15)))
        #expect(!reading.isUniform)
        // Across the edge of the film: not uniform either.
        let across = try #require(LoupeReading.read(Self.samples(), width: 40, height: 30, at: PixelCoordinate(x: 9, y: 15)))
        #expect(!across.isUniform)
    }

    @Test func noReadingTooCloseToTheBorder() {
        #expect(LoupeReading.read(Self.samples(), width: 40, height: 30, at: PixelCoordinate(x: 1, y: 15)) == nil)
        #expect(LoupeReading.read(Self.samples(), width: 40, height: 30, at: PixelCoordinate(x: 20, y: 28)) == nil)
    }
}

@MainActor
struct BasePipetteModelTests {
    @Test func pipetteMeasuresTheEdgeAndGivesTheToolBack() async throws {
        let model = OpenImageTests.model()
        _ = await model.openImage(at: try DisplayConversionTests.negativeFile(width: 300, height: 40))
        // A positive: no base to measure, the pipette is refused.
        model.setFilmType(.positive)
        model.tools.selected = .basePipette
        #expect(model.tools.selected == .hand)

        model.setFilmType(.colorNegative)
        model.tools.selected = .zoom
        model.tools.selected = .basePipette
        #expect(model.tools.selected == .basePipette)
        // Esc cancels: back to the tool before, nothing measured.
        model.escape()
        #expect(model.tools.selected == .zoom && model.recipe.conversion?.base == nil)

        model.tools.selected = .basePipette
        #expect(model.measureBase(at: PixelCoordinate(x: 15, y: 20)))  // in the clear edge (columns 1-30)
        let base = try #require(model.recipe.conversion?.base)
        #expect(base.origin == .measured && base.size == 5 && base.point == CGPoint(x: 15, y: 20))
        #expect(abs(base.transmission[0] - 0.8) < 1e-3 && abs(base.transmission[2] - 0.25) < 1e-3)
        // The pipette stays (user's decision of 2026-11-29): a second click replaces the measure.
        #expect(model.tools.selected == .basePipette && model.activeConversion != nil)
        #expect(model.measureBase(at: PixelCoordinate(x: 20, y: 25)))
        #expect(model.recipe.conversion?.base?.point == CGPoint(x: 20, y: 25))
        // Return keeps it, the tool before comes back.
        model.finishPipette()
        #expect(model.tools.selected == .zoom && model.recipe.conversion?.base?.point == CGPoint(x: 20, y: 25))
        // Esc after measures: they are undone.
        model.tools.selected = .basePipette
        #expect(model.measureBase(at: PixelCoordinate(x: 10, y: 10)))
        model.escape()
        #expect(model.tools.selected == .zoom && model.recipe.conversion?.base?.point == CGPoint(x: 20, y: 25))
        // Out of reach (too near the border): nothing measured.
        model.tools.selected = .basePipette
        #expect(!model.measureBase(at: PixelCoordinate(x: 0, y: 0)))
    }
}

@MainActor
struct BasePipetteToolTests {
    /// From Crop, a measure gives the hand back, not crop mode (which would open Prepare › Framing).
    @Test func fromCropTheHandComesBackAndTheTabStays() async throws {
        let model = OpenImageTests.model()
        _ = await model.openImage(at: try DisplayConversionTests.negativeFile(width: 300, height: 40))
        model.setFilmType(.colorNegative)
        model.tools.selected = .crop
        model.finishCrop()
        model.tools.selected = .crop
        model.panel.select(.develop)
        model.tools.selected = .basePipette
        #expect(model.measureBase(at: PixelCoordinate(x: 15, y: 20)))
        model.finishPipette()
        #expect(model.tools.selected == .hand && model.panel.layout.tab == .develop)
    }

    /// The pipette goes when it can no longer measure.
    @Test func leavesWhenTheFilmBecomesPositive() async throws {
        let model = OpenImageTests.model()
        _ = await model.openImage(at: try DisplayConversionTests.negativeFile(width: 300, height: 40))
        model.setFilmType(.colorNegative)
        model.tools.selected = .zoom
        model.tools.selected = .basePipette
        model.setFilmType(.positive)
        #expect(model.tools.selected == .zoom)
    }

    /// The loupe as the screen shows it: a quarter turn clockwise puts the grid's left column on top.
    @Test func orientedGrid() throws {
        let reading = try #require(LoupeReading.read(LoupeTests.samples(), width: 40, height: 30, at: PixelCoordinate(x: 14, y: 15)))
        let n = LoupeReading.gridSide
        let turned = reading.grid(oriented: Orientation(quarterTurns: 1))
        // Source (x 0, y n−1) — bottom left — goes to the top left after a clockwise turn.
        #expect(turned[0] == reading.grid[(n - 1) * n])
        let mirrored = reading.grid(oriented: Orientation(mirrored: true))
        #expect(mirrored[0] == reading.grid[n - 1])
    }

    /// Another image while the pipette is taken: it leaves, Esc cannot bring the previous image's base.
    @Test func anotherImageLeavesThePipette() async throws {
        let model = OpenImageTests.model()
        _ = await model.openImage(at: try DisplayConversionTests.negativeFile(width: 300, height: 40))
        model.setFilmType(.colorNegative)
        // A first measure kept (Return), then the pipette taken again: its entry holds that base.
        model.tools.selected = .basePipette
        #expect(model.measureBase(at: PixelCoordinate(x: 15, y: 20)))
        model.finishPipette()
        model.tools.selected = .basePipette
        #expect(model.measureBase(at: PixelCoordinate(x: 20, y: 25)))
        _ = await model.openImage(at: try DisplayConversionTests.negativeFile(width: 300, height: 40))
        #expect(model.tools.selected == .hand)
        model.setFilmType(.colorNegative)
        model.escape()
        #expect(model.recipe.conversion?.base == nil, "nothing of the previous image (neither measure)")
    }
}
