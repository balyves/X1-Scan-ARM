// SPDX-License-Identifier: MIT
import CoreGraphics
import Foundation
import Testing
@testable import X1ScanCore
import X1Transport

/// Lot 3c, step D: before / after.
struct CompareTests {
    @Test func yCyclesTheModes() {
        #expect(CompareMode.simple.next == .sideBySide)
        #expect(CompareMode.sideBySide.next == .split)
        #expect(CompareMode.split.next == .simple)
    }

    @Test func separatorStaysReachable() {
        #expect(CompareSplit.clamped(0.3) == 0.3)
        #expect(CompareSplit.clamped(-1) == CompareSplit.edge)
        #expect(CompareSplit.clamped(2) == 1 - CompareSplit.edge)
        #expect(CompareSplit.clamped(.nan) == CompareSplit.initial)
    }

    /// Y and B are single keys the window handles wherever the focus is, and
    /// the status bar's menu names them.
    @Test func keysOfBeforeAndAfter() {
        #expect(AppShortcut.compareMode.shortcut?.display() == "Y")
        #expect(AppShortcut.showBefore.shortcut?.display() == "B")
        let window = AppShortcut.windowKeys(cropping: false)
        #expect(window.contains(.compareMode) && window.contains(.showBefore))
        let tip: String = ShortcutTooltip.compareMenu.text("Before and after mode: Simple (hold %@ to see the before)", names: .english)
        #expect(tip == "Before and after mode: Simple (hold B to see the before) (Y)")
        #expect(AppShortcut.compareMode.helpGroup == .view)
    }

    /// Space with ⌘ or ⌥ gives the Zoom; Z held or used gives the tool back
    /// (the user's request of 2026-12-05).
    @Test func temporaryZoom() {
        var tools = ToolState()
        tools.selected = .crop
        tools.spaceHeld = true
        #expect(tools.effective == .hand)
        tools.spaceZoom = true
        #expect(tools.effective == .zoom)
        #expect(AppShortcut.temporaryZoomIn.shortcut?.display() == "⌘Space")
        #expect(AppShortcut.temporaryZoomOut.shortcut?.display() == "⌥Space")
        #expect(AppShortcut.pointerKeys.contains(.temporaryZoomIn) && AppShortcut.pointerKeys.contains(.temporaryZoomOut))

        var z = ToolState()
        z.springZoom = ToolState.SpringZoom(previous: .straighten, pressedAt: 10)
        #expect(z.returnsAfterZoomKey(at: 10.1) == nil, "a short press keeps the Zoom")
        #expect(z.returnsAfterZoomKey(at: 10.5) == .straighten, "held: the tool before")
        z.springZoom?.used = true
        #expect(z.returnsAfterZoomKey(at: 10.1) == .straighten, "used: the tool before")
        z.springZoom = nil
        #expect(z.returnsAfterZoomKey(at: 20) == nil)
    }
}

/// The model: the before is made only when shown, from the image as scanned
/// or the base conversion; the navigator's thumbnail is never the rendering.
@MainActor
struct CompareModelTests {
    @Test func beforeImageAndNavigatorThumbnail() async throws {
        let suite = "X1ScanCoreTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = AppModel(virtualScanner: { try TestFixtures.scanner() },
                             inspector: ScannerInspector { FakeConnection(responses: [:], openError: TransportError.deviceBusy) },
                             defaults: defaults, renderEngine: nil)
        // A negative's before is its base conversion by default (user's tests of 2026-12-05).
        #expect(model.beforeSource == .baseConversion && model.compareMode == .simple)
        model.viewSizeChanged(CGSize(width: 800, height: 600))
        model.startPreview()
        await model.session.waitUntilIdle()
        model.refreshImage()
        await model.waitForRendering()
        #expect(!model.showsBefore && model.beforeImage == nil, "not made while not shown")
        #expect(model.beforeShown == .original, "no conversion: the image as scanned")

        // Without a conversion the navigator shows the image shown, the image as scanned.
        #expect(model.displayImage != nil && model.navigatorThumbnail?.image === model.displayImage)

        model.setFilmType(.colorNegative)
        model.refreshImage()
        await model.waitForRendering()
        #expect(model.beforeShown == .baseConversion && model.baseConversionAvailable)
        model.showingBefore = true
        #expect(model.showsBefore)
        try await waitUntil { model.beforeImage != nil }
        // The navigator: the negative, from the pyramid, never the rendering.
        try await waitUntil { model.navigatorThumbnail != nil && model.navigatorThumbnail?.image !== model.displayImage }
        let thumbnail = try #require(model.navigatorThumbnail)
        #expect(thumbnail.factor.x >= 1 && thumbnail.factor.y >= 1)

        model.showingBefore = false
        model.cycleCompareMode()
        #expect(model.compareMode == .sideBySide && model.showsBefore)
        model.beforeSource = .original
        #expect(defaults.string(forKey: "BeforeSource") == "original", "saved")
        #expect(model.beforeShown == .original, "the raw negative, chosen")
        // A positive's before is always its original.
        model.beforeSource = .baseConversion
        model.setFilmType(.positive)
        #expect(!model.baseConversionAvailable && model.beforeShown == .original)
    }
}

/// The app's model renders on the shared GPU by default; only the tests pass nil.
@MainActor
struct RenderEngineDefaultTests {
    @Test(.enabled(if: RenderEngine.shared != nil, "no Metal device"))
    func theAppRendersOnTheSharedEngine() throws {
        let suite = "X1ScanCoreTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = AppModel(virtualScanner: { try TestFixtures.scanner() },
                             inspector: ScannerInspector { FakeConnection(responses: [:], openError: TransportError.deviceBusy) },
                             defaults: defaults)
        #expect(model.renderEngine === RenderEngine.shared)
    }
}

