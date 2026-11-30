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
        return (AppModel(virtualScanner: { try TestFixtures.scanner() }, inspector: inspector, defaults: defaults),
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
