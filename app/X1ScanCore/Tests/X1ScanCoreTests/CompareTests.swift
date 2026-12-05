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
                             defaults: defaults)
        #expect(model.beforeSource == .original && model.compareMode == .simple)
        model.viewSizeChanged(CGSize(width: 800, height: 600))
        model.startPreview()
        await model.session.waitUntilIdle()
        model.refreshImage()
        await model.waitForRendering()
        #expect(!model.showsBefore && model.beforeImage == nil, "not made while not shown")
        #expect(model.beforeShown == .original)

        // Without a conversion the navigator shows the image shown, the image as scanned.
        #expect(model.displayImage != nil && model.navigatorThumbnail?.image === model.displayImage)

        model.setFilmType(.colorNegative)
        model.refreshImage()
        await model.waitForRendering()
        model.beforeSource = .baseConversion
        #expect(model.beforeShown == .baseConversion)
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
    }
}
