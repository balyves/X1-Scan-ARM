// SPDX-License-Identifier: MIT
import Foundation
import Testing
@testable import X1ScanCore
import X1Transport

/// Lot 3b, step A: the tone and colour settings, recipe version 4, Undo.
struct DevelopSettingsTests {
    @Test func defaultsAreNeutral() {
        #expect(ToneSettings().isNeutral && ColorSettings().isNeutral)
        #expect(ToneSettings().rendering == .linear, "lot 3a's rendering (user's decision of 2026-11-30)")
        #expect(Recipe().appliedTones == .neutral && Recipe().appliedColor == .neutral)
    }

    @Test func renderingsGoRound() {
        #expect(ToneRendering.allCases == [.linear, .standard, .contrasted, .soft])
        #expect(ToneRendering.linear.next == .standard && ToneRendering.soft.next == .linear)
        #expect(ToneRendering.linear.previous == .soft && ToneRendering.standard.previous == .linear)
    }

    @Test func recipeVersion4RoundTrip() throws {
        var recipe = Recipe()
        var tones = ToneSettings()
        tones.exposure = 0.35
        tones.rendering = .contrasted
        tones.contrast = 20
        tones.midtones = -15
        tones.window = DensityWindow(low: 0.05, high: 1.85)
        tones.softHighlights = true
        recipe.tones = tones
        var color = ColorSettings()
        color.global = PrinterPoints(cyan: 2, magenta: -1.5, yellow: 0)
        color.shadows.yellow = 3
        color.saturation = 12
        recipe.color = color
        let data = try recipe.jsonData()
        #expect(try Recipe.decode(from: data) == recipe)
        let text = String(decoding: data, as: UTF8.self)
        #expect(text.contains(#""version" : 4"#) && text.contains(#""rendering" : "contrasted""#))
    }

    /// A lot 3a recipe has no tones nor colour: it renders as lot 3a did.
    @Test func readsVersion3() throws {
        let json = #"{"version":3,"conversion":{"filmType":"colorNegative"}}"#
        let recipe = try Recipe.decode(from: Data(json.utf8))
        #expect(recipe.version == 4 && recipe.tones == nil && recipe.color == nil)
        #expect(recipe.conversion?.filmType == .colorNegative)
    }

    /// Values edited by hand are brought inside their ranges; missing keys take their default.
    @Test func valuesOutOfRangeAreClamped() throws {
        let json = #"""
        {"version":4,"tones":{"exposure":5,"density":-3,"contrast":250,"midtones":-1000,"window":{"low":2,"high":1}},
         "color":{"global":{"cyan":40.04,"magenta":-0.06},"saturation":-400}}
        """#
        let recipe = try Recipe.decode(from: Data(json.utf8))
        let tones = try #require(recipe.tones)
        #expect(tones.exposure == 2 && tones.density == -0.5 && tones.contrast == 100 && tones.midtones == -100)
        #expect(tones.highlights == 0 && tones.rendering == .linear && !tones.softShadows)
        let window = try #require(tones.window)
        #expect(window.low == 2 && window.high >= window.low + DensityWindow.minimumWidth)
        let color = try #require(recipe.color)
        #expect(color.global == PrinterPoints(cyan: 20, magenta: -0.1, yellow: 0))
        #expect(color.saturation == -100 && color.shadows.isZero)
    }

    /// A rendering this version does not know: the recipe is reported unreadable.
    @Test func unknownRenderingIsRefused() {
        let json = #"{"version":4,"tones":{"rendering":"velvet"}}"#
        #expect(throws: (any Error).self) { try Recipe.decode(from: Data(json.utf8)) }
    }
}

/// Lot 3b, step A: every tone and colour change is undone by ⌘Z, one step
/// per change or per slider drag; only the tones and the colour come back.
@MainActor
struct DevelopUndoTests {
    private func model() throws -> (AppModel, UserDefaults, String) {
        let suite = "X1ScanCoreTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        let inspector = ScannerInspector { FakeConnection(responses: [:], openError: TransportError.deviceBusy) }
        return (AppModel(virtualScanner: { try TestFixtures.scanner() }, inspector: inspector, defaults: defaults, renderEngine: nil),
                defaults, suite)
    }

    private func undoManager(_ model: AppModel) -> UndoManager {
        let undo = UndoManager()
        undo.groupsByEvent = false
        model.undoManager = undo
        return undo
    }

    /// Each call in its own group, as each user action is in the app (one event).
    private func step(_ undo: UndoManager, _ body: () -> Void) {
        undo.beginUndoGrouping()
        body()
        undo.endUndoGrouping()
    }

    @Test func eachChangeIsOneStep() throws {
        let (model, defaults, suite) = try model()
        defer { defaults.removePersistentDomain(forName: suite) }
        let undo = undoManager(model)
        var tones = model.toneSettings
        tones.exposure = 0.5
        step(undo) { model.setTones(tones, actionName: "Exposure") }
        tones.contrast = 30
        step(undo) { model.setTones(tones, actionName: "Contrast") }
        var color = model.colorSettings
        color.saturation = 10
        step(undo) { model.setColor(color, actionName: "Saturation") }
        #expect(undo.undoActionName == "Saturation")
        undo.undo()
        #expect(model.recipe.color == nil && model.toneSettings.contrast == 30)
        undo.undo()
        #expect(model.toneSettings.contrast == 0 && model.toneSettings.exposure == 0.5)
        undo.undo()
        #expect(model.recipe.tones == nil, "back to no tones at all: the recipe as lot 3a wrote it")
        #expect(!undo.canUndo)
        undo.redo()
        undo.redo()
        #expect(model.toneSettings.contrast == 30 && model.toneSettings.exposure == 0.5)
    }

    /// A slider drag sends many values: one Undo step for the whole drag.
    @Test func aDragIsOneStep() throws {
        let (model, defaults, suite) = try model()
        defer { defaults.removePersistentDomain(forName: suite) }
        let undo = undoManager(model)
        step(undo) {
            model.beginDevelopGesture()
            var tones = model.toneSettings
            for value in stride(from: 1.0, through: 40, by: 3) {
                tones.shadows = value
                model.setTones(tones, actionName: "Shadows")
            }
            model.endDevelopGesture(actionName: "Shadows")
        }
        #expect(model.toneSettings.shadows == 40)
        undo.undo()
        #expect(model.recipe.tones == nil && !undo.canUndo)
        undo.redo()
        #expect(model.toneSettings.shadows == 40)
        // A drag that comes back where it began registers nothing.
        let before = undo.canUndo
        model.beginDevelopGesture()
        var tones = model.toneSettings
        tones.shadows = 10
        model.setTones(tones)
        tones.shadows = 40
        model.setTones(tones)
        model.endDevelopGesture()
        #expect(undo.canUndo == before && undo.undoActionName == "Shadows")
    }

    /// Auto (user's request of 2026-11-30): one click, one Undo step that
    /// puts back Whites, Blacks, the density window and Auto's percentiles.
    @Test func autoIsOneStep() async throws {
        let (model, defaults, suite) = try model()
        defer { defaults.removePersistentDomain(forName: suite) }
        let undo = undoManager(model)
        model.startPreview()
        await model.session.waitUntilIdle()
        model.refreshImage()
        model.setFilmType(.colorNegative)
        #expect(model.activeConversion != nil)
        var tones = model.toneSettings
        tones.whites = 30
        tones.blacks = -20
        tones.contrast = 15
        tones.window = DensityWindow(low: 0.1, high: 1.2)
        step(undo) { model.setTones(tones, actionName: "Whites") }
        model.settings.autoBlackPercentile = 0.005
        model.settings.autoWhitePercentile = 0.995
        let before = model.recipe
        step(undo) { model.autoTones(actionName: "Auto Tones") }
        #expect(model.toneSettings.whites == 0 && model.toneSettings.blacks == 0 && model.toneSettings.window == nil)
        #expect(model.toneSettings.contrast == 15, "Auto leaves the other settings")
        #expect(model.recipe.conversion?.blackPercentile == 0.005 && model.recipe.conversion?.whitePercentile == 0.995)
        #expect(undo.undoActionName == "Auto Tones")
        undo.undo()
        #expect(model.recipe == before, "one step back: whites, blacks, window and percentiles")
        undo.redo()
        #expect(model.toneSettings.whites == 0 && model.recipe.conversion?.blackPercentile == 0.005)
    }

    /// Auto always does something visible (user's tests of 2026-12-02): a
    /// conversion is measured with Auto's points from the start, so Auto
    /// puts back every setting that moves them (Exposure, Density, Whites,
    /// Blacks) and says so in the status bar, also when nothing changed.
    @Test func autoAlwaysReports() async throws {
        let (model, defaults, suite) = try model()
        defer { defaults.removePersistentDomain(forName: suite) }
        let undo = undoManager(model)
        model.startPreview()
        await model.session.waitUntilIdle()
        model.refreshImage()
        model.setFilmType(.colorNegative)
        let measured: ConversionParameters = model.conversionParameters()
        // Right after the conversion: already Auto's points, nothing to undo, but a report.
        let fresh = model.recipe
        model.autoTones(actionName: "Auto Tones")
        #expect(model.recipe == fresh && !undo.canUndo)
        #expect(model.autoReport?.outcome == .alreadyApplied)
        #expect(model.autoReport?.black == ConversionSettings.defaultBlackPercentile)
        // Exposure, Density, Whites and Blacks moved: Auto puts them back, the shape stays.
        var tones = model.toneSettings
        tones.exposure = 1
        tones.density = 0.2
        tones.whites = 25
        tones.blacks = -10
        tones.shadows = 30
        tones.rendering = .standard
        step(undo) { model.setTones(tones, actionName: "Exposure") }
        #expect(model.conversionParameters() != measured)
        let serial: Int = model.autoReport?.serial ?? 0
        step(undo) { model.autoTones(actionName: "Auto Tones") }
        let after = model.toneSettings
        #expect(after.exposure == 0 && after.density == 0 && after.whites == 0 && after.blacks == 0)
        #expect(after.shadows == 30 && after.rendering == .standard, "Auto keeps the curve's shape")
        #expect(model.autoReport?.outcome == .applied && model.autoReport?.serial == serial + 1)
        var shape = ToneSettings()
        shape.shadows = 30
        shape.rendering = .standard
        let expected: ConversionParameters = ConversionAnalysis.parameters(for: model.currentImage!.exportImage,
                                                 settings: model.recipe.conversion!, frame: model.analysisFrame)
            .developed(shape)
        #expect(model.conversionParameters() == expected, "Auto's points, with the shape kept")
    }

    /// A change of percentile in Settings › Develop measures the image shown
    /// again at once (user's tests of 2026-12-02), its other tones kept; one
    /// Undo step. Without a converted image only the setting changes.
    @Test func percentileChangeMeasuresAgain() async throws {
        let (model, defaults, suite) = try model()
        defer { defaults.removePersistentDomain(forName: suite) }
        let undo = undoManager(model)
        model.setAutoPercentiles(black: 0.003, white: 0.997)
        #expect(model.settings.autoBlackPercentile == 0.003 && model.recipe.conversion == nil && !undo.canUndo)
        model.setAutoPercentiles(black: ConversionSettings.defaultBlackPercentile,
                                 white: ConversionSettings.defaultWhitePercentile)
        model.startPreview()
        await model.session.waitUntilIdle()
        model.refreshImage()
        model.setFilmType(.colorNegative)
        var tones = model.toneSettings
        tones.whites = 20
        step(undo) { model.setTones(tones, actionName: "Whites") }
        let before = model.recipe
        let levels: ConversionParameters = model.conversionParameters()
        step(undo) { model.setAutoPercentiles(black: 0.02, white: 0.98, actionName: "Auto Percentiles") }
        #expect(model.recipe.conversion?.blackPercentile == 0.02 && model.recipe.conversion?.whitePercentile == 0.98)
        #expect(model.toneSettings.whites == 20, "the other tones stay")
        let measuredAgain: ConversionParameters = model.conversionParameters()
        #expect(measuredAgain.low != levels.low && measuredAgain.high != levels.high, "the image is measured again")
        #expect(model.autoReport?.outcome == .measuredAgain && undo.undoActionName == "Auto Percentiles")
        undo.undo()
        #expect(model.recipe == before)
        #expect(model.settings.autoBlackPercentile == 0.02, "Undo puts back the image, not the setting")
        // The same values again (a field left without typing): nothing, though the image has others.
        let undone = model.recipe
        step(undo) { model.setAutoPercentiles(black: 0.02, white: 0.98, actionName: "Auto Percentiles") }
        #expect(model.recipe == undone && undo.undoActionName != "Auto Percentiles")
    }

    /// Step C: the two-handle slider sets the window shown (Density
    /// included); the recipe keeps it without; the clipped shares follow;
    /// one Undo step; Auto puts Auto's window back.
    @Test func densityWindowIsShownSetAndUndone() async throws {
        let (model, defaults, suite) = try model()
        defer { defaults.removePersistentDomain(forName: suite) }
        let undo = undoManager(model)
        #expect(model.densityWindowShown == nil, "no conversion")
        model.startPreview()
        await model.session.waitUntilIdle()
        model.refreshImage()
        model.setFilmType(.colorNegative)
        _ = model.conversionParameters()  // measured, as the display's task does
        let auto = try #require(model.densityWindowShown)
        try await settleRenderMeasures(model)
        let autoClip = try #require(model.densityClipping)
        let bounds = try #require(model.densityRangeBounds)
        let margin: Double = max(auto.width, 0.5)
        let limits = DensityWindow.limits
        let lowest: Double = max(auto.low - margin, limits.lowerBound)
        let highest: Double = min(auto.high + margin, limits.upperBound)
        #expect(bounds.lowerBound <= lowest + 1e-9 && bounds.upperBound >= highest - 1e-9, "\(bounds) \(auto)")
        let tenthLow: Double = bounds.lowerBound * 10, tenthHigh: Double = bounds.upperBound * 10
        #expect(abs(tenthLow - tenthLow.rounded()) < 1e-9 && abs(tenthHigh - tenthHigh.rounded()) < 1e-9, "to the tenth")
        var tones = model.toneSettings
        tones.density = 0.1
        step(undo) { model.setTones(tones, actionName: "Density") }
        let moved = try #require(model.densityWindowShown)
        let lowMove: Double = moved.low - auto.low, highMove: Double = moved.high - auto.high
        #expect(abs(lowMove - 0.1) < 1e-9, "Density moves both handles")
        #expect(abs(highMove - 0.1) < 1e-9)
        let wider = DensityWindow(low: moved.low - 0.3, high: moved.high + 0.3)
        step(undo) { model.setDensityWindow(shown: wider, actionName: "Range") }
        let shown = try #require(model.densityWindowShown)
        #expect(abs(shown.low - wider.low) < 1e-9 && abs(shown.high - wider.high) < 1e-9)
        let reach = try #require(model.densityRangeBounds)
        #expect(reach.lowerBound <= shown.low && reach.upperBound >= shown.high, "the bounds hold the window shown")
        let stored = try #require(model.toneSettings.window)
        #expect(abs(stored.low - (auto.low - 0.3)) < 1e-9, "kept without Density")
        try await settleRenderMeasures(model)
        let clip = try #require(model.densityClipping)
        #expect(clip.black <= autoClip.black && clip.white <= autoClip.white, "a wider window clips less")
        #expect(undo.undoActionName == "Range")
        undo.undo()
        #expect(model.toneSettings.window == nil && model.toneSettings.density == 0.1)
        undo.redo()
        step(undo) { model.autoTones(actionName: "Auto Tones") }
        let back = try #require(model.densityWindowShown)
        #expect(abs(back.low - auto.low) < 1e-9 && model.toneSettings.window == nil && model.toneSettings.density == 0)
    }

    /// Lot 3c, step A: the rendered histogram follows the tones; the
    /// histogram's clipped shares and Tones › Range's are the same values.
    @Test func renderedHistogramAndSharedClipping() async throws {
        let (model, defaults, suite) = try model()
        defer { defaults.removePersistentDomain(forName: suite) }
        model.startPreview()
        await model.session.waitUntilIdle()
        model.refreshImage()
        try await settleRenderMeasures(model)
        #expect(model.renderedHistogram.pixelCount > 0 && model.renderClipping == nil, "no conversion: the image as it is")
        #expect(model.renderingCurve == nil)
        model.setFilmType(.colorNegative)
        _ = model.conversionParameters()
        try await settleRenderMeasures(model)
        let plain = model.renderedHistogram
        let shares = try #require(model.renderClipping)
        let range = try #require(model.densityClipping)
        #expect(range.black == shares.black && range.white == shares.white, "one source")
        #expect(plain.luminance != nil && model.renderingCurve?.count == 256)
        var tones = model.toneSettings
        tones.whites = 90
        model.setTones(tones, actionName: "Whites")
        try await settleRenderMeasures(model)
        let pushed = try #require(model.renderClipping)
        #expect(pushed.white > shares.white, "Whites clip: the shares follow")
        #expect(model.renderedHistogram != plain, "the histogram follows the tones")
        #expect(model.densityClipping?.white == pushed.white)
    }

    /// Step D: the colour reaches the parameters the screen and the export share.
    @Test func colourReachesTheParameters() async throws {
        let (model, defaults, suite) = try model()
        defer { defaults.removePersistentDomain(forName: suite) }
        model.startPreview()
        await model.session.waitUntilIdle()
        model.refreshImage()
        model.setFilmType(.colorNegative)
        #expect(model.conversionParameters().color.isIdentity)
        var color = model.colorSettings
        color.global.cyan = 4
        color.saturation = -50
        model.setColor(color, actionName: "Cyan")
        let parameters: ConversionParameters = model.conversionParameters()
        #expect(parameters.color == ColorParameters(color) && parameters.color.global[0] == 4)
    }

    /// Without a converted image, Auto does nothing (its button is disabled).
    @Test func autoNeedsAConversion() throws {
        let (model, defaults, suite) = try model()
        defer { defaults.removePersistentDomain(forName: suite) }
        let undo = undoManager(model)
        var tones = model.toneSettings
        tones.whites = 30
        step(undo) { model.setTones(tones) }
        let before = model.recipe
        step(undo) { model.autoTones() }
        #expect(model.recipe == before && undo.canUndo)
    }

    /// A first conversion takes Auto's percentiles from Settings › Develop.
    @Test func firstConversionTakesTheSettingsPercentiles() throws {
        let (model, defaults, suite) = try model()
        defer { defaults.removePersistentDomain(forName: suite) }
        model.settings.autoBlackPercentile = 0.002
        model.settings.autoWhitePercentile = 0.997
        model.setFilmType(.positive)
        #expect(model.recipe.conversion?.blackPercentile == 0.002 && model.recipe.conversion?.whitePercentile == 0.997)
        // Kept, clamped and remembered between launches.
        model.settings.autoWhitePercentile = 0.5
        #expect(model.settings.autoWhitePercentile == 0.98)
        model.settings.autoBlackPercentile = .nan
        #expect(model.settings.autoBlackPercentile == ConversionSettings.defaultBlackPercentile)
        let again = AppSettings(defaults: defaults)
        #expect(again.autoWhitePercentile == 0.98 && again.autoBlackPercentile == ConversionSettings.defaultBlackPercentile)
    }

    /// Undo puts back only the tones and the colour; a change of the framing
    /// or of the conversion removes the steps (the rule of lot 1b).
    @Test func otherChangesRemoveTheSteps() throws {
        let (model, defaults, suite) = try model()
        defer { defaults.removePersistentDomain(forName: suite) }
        let undo = undoManager(model)
        var tones = model.toneSettings
        tones.blacks = -20
        step(undo) { model.setTones(tones, actionName: "Blacks") }
        #expect(undo.canUndo)
        model.setFilmType(.colorNegative)
        #expect(!undo.canUndo, "the conversion is not undoable: ⌘Z never brings back a state left in between")
        #expect(model.toneSettings.blacks == -20 && model.filmType == .colorNegative)
        step(undo) { model.setTones(.neutral, actionName: "Reset Tones") }
        #expect(model.recipe.tones == nil)
        undo.undo()
        #expect(model.toneSettings.blacks == -20 && model.filmType == .colorNegative)
    }
}
