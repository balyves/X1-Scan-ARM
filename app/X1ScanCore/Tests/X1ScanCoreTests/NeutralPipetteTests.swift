// SPDX-License-Identifier: MIT
import Foundation
import Testing
@testable import X1ScanCore
import X1Transport

/// Lot 3b, step D3: the neutral grey pipette's correction.
struct NeutralPipetteTests {
    static let negative = ConversionParameters(mode: .colorNegative, base: [0.8, 0.45, 0.25],
                                               low: [0.1, 0.15, 0.05], high: [1.6, 1.9, 1.7])

    /// After the correction, the area's output is grey (within the tenth of a point).
    @Test func theAreaBecomesGrey() throws {
        let t: (Double, Double, Double) = (0.2, 0.06, 0.02)
        var color = ColorSettings()
        color.shadows.magenta = 3  // kept
        color.saturation = 40      // kept
        let before: Double = NeutralPipette.cast(Self.negative.developed(ToneSettings(), color: color).apply(t))
        #expect(before > 0.02, "the test area has a cast")
        let points = try NeutralPipette.globalPoints(for: t, parameters: Self.negative, color: color).get()
        var corrected = color
        corrected.global = points
        let after: Double = NeutralPipette.cast(Self.negative.developed(ToneSettings(), color: corrected).apply(t))
        #expect(after < 0.003, "cast \(after) D left")
        #expect(corrected.shadows.magenta == 3 && corrected.saturation == 40)
        let sum: Double = points.cyan + points.magenta + points.yellow
        #expect(abs(sum) < 0.2, "centred: the lightness stays")
        let tenths: Double = points.cyan * 10
        #expect(abs(tenths - tenths.rounded()) < 1e-9, "to the tenth")
    }

    /// A clipped area, or one that needs more than ±20 points, is refused.
    @Test func clippedOrTooFarIsRefused() {
        let white = NeutralPipette.globalPoints(for: (0.79, 0.44, 0.24), parameters: Self.negative, color: ColorSettings())
        #expect(white == .failure(.clipped))
        let strong = NeutralPipette.globalPoints(for: (0.5, 0.01, 0.2), parameters: Self.negative, color: ColorSettings())
        #expect(strong == .failure(.outOfRange) || strong == .failure(.clipped))
    }
}

/// Step D3: the grey pipette in the model: a click neutralises, one Undo
/// step each; Esc puts the colour back; Return keeps it; it needs a conversion.
@MainActor
struct GreyPipetteModelTests {
    @Test func clickEscapeAndReturn() async throws {
        let suite = "X1ScanCoreTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = AppModel(virtualScanner: { try TestFixtures.scanner() },
                             inspector: ScannerInspector { FakeConnection(responses: [:], openError: TransportError.deviceBusy) },
                             defaults: defaults)
        let undo = UndoManager()
        undo.groupsByEvent = false
        model.undoManager = undo
        model.tools.selected = .greyPipette
        #expect(model.tools.selected == .hand, "no conversion: refused")
        model.startPreview()
        await model.session.waitUntilIdle()
        model.refreshImage()
        model.setFilmType(.colorNegative)
        _ = model.conversionParameters()
        var original = model.colorSettings
        original.saturation = 20
        undo.beginUndoGrouping()
        model.setColor(original)
        undo.endUndoGrouping()
        model.tools.selected = .zoom
        model.tools.selected = .greyPipette
        #expect(model.tools.selected == .greyPipette)
        // Find a pixel the pipette can neutralise.
        let image = try #require(model.currentImage)
        var measured = false
        for y in stride(from: image.height / 4, to: image.height * 3 / 4, by: max(image.height / 8, 1)) where !measured {
            for x in stride(from: image.width / 4, to: image.width * 3 / 4, by: max(image.width / 8, 1)) where !measured {
                undo.beginUndoGrouping()
                measured = model.measureNeutral(at: PixelCoordinate(x: x, y: y))
                undo.endUndoGrouping()
            }
        }
        try #require(measured, "some area of the virtual preview can be made grey")
        #expect(model.colorSettings.saturation == 20, "the saturation stays")
        #expect(model.greyPipetteFailure == nil)
        undo.beginUndoGrouping()
        model.escape()
        undo.endUndoGrouping()
        #expect(model.colorSettings == original && model.tools.selected == .zoom, "Esc: the colour as it was, the tool before")
        model.tools.selected = .greyPipette
        model.finishPipette()
        #expect(model.tools.selected == .zoom)
        // From the base pipette to the grey one: Return and Esc give back the tool before the first.
        model.tools.selected = .basePipette
        model.tools.selected = .greyPipette
        model.finishPipette()
        #expect(model.tools.selected == .zoom)
        model.tools.selected = .greyPipette
        model.tools.selected = .basePipette
        model.escape()
        #expect(model.tools.selected == .zoom)
        // Esc puts back only the Global points; a saturation set meanwhile stays.
        model.tools.selected = .greyPipette
        var meanwhile = model.colorSettings
        meanwhile.saturation = -30
        meanwhile.global.cyan = 5
        undo.beginUndoGrouping()
        model.setColor(meanwhile)
        undo.endUndoGrouping()
        undo.beginUndoGrouping()
        model.escape()
        undo.endUndoGrouping()
        #expect(model.colorSettings.saturation == -30 && model.colorSettings.global == original.global)
        model.tools.selected = .greyPipette
        model.setConversionEnabled(false)
        #expect(model.tools.selected == .zoom, "no conversion: the pipette goes")
    }
}
