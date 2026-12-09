// SPDX-License-Identifier: MIT
import CoreGraphics
import Foundation
import Observation
import X1Image
import X1Preview
import X1Transport

/// State of the read-only access to the real X1.
public enum RealScannerStatus: Sendable, Hashable {
    case notRead
    case reading
    case read(ScannerInfo)
    case failed(ScannerInspector.Failure)
}

/// The bottom bar's reminder of the source and its state ("Virtual X1 · Ready").
public struct ScannerStatusLine: Sendable, Hashable {
    public enum Detail: Sendable, Hashable {
        /// Virtual X1: the preview session's status.
        case session
        /// Virtual X1: the fixtures could not be loaded.
        case unavailable
        case notRead
        case reading
        case read
        case failed
    }

    public var source: ScannerSourceKind
    public var detail: Detail

    public init(source: ScannerSourceKind, detail: Detail) {
        self.source = source
        self.detail = detail
    }
}

/// The checks the user confirms before every scan on the real X1.
public struct RealScanConfirmation: Sendable, Hashable {
    /// Same holder as the capture (6x7, 50200403), film in place, nothing moved since the preview.
    public var sameHolderNothingMoved = false
    /// The capture's frame and resolution are used, not the panel's.
    public var captureFrameUnderstood = false

    public init(sameHolderNothingMoved: Bool = false, captureFrameUnderstood: Bool = false) {
        self.sameHolderNothingMoved = sameHolderNothingMoved
        self.captureFrameUnderstood = captureFrameUnderstood
    }

    public var isComplete: Bool { sameHolderNothingMoved && captureFrameUnderstood }
}

/// The checks the user confirms before every preview on the real X1.
public struct RealPreviewConfirmation: Sendable, Hashable {
    public var scannerOn = false
    public var holderInPlace = false
    public var flexColorClosed = false
    /// The X1 was switched off and on since the last real preview, asked only
    /// after a real preview that did not complete: a cold run stopped during
    /// calibration still shows the power-on values on page 0x20, so the
    /// automatic choice would start the cold sequence again on a scanner left
    /// half calibrated, which no capture shows (docs/decisions.md).
    public var powerCycledSinceLastRealPreview = false

    public init(scannerOn: Bool = false, holderInPlace: Bool = false, flexColorClosed: Bool = false,
                powerCycledSinceLastRealPreview: Bool = false) {
        self.scannerOn = scannerOn
        self.holderInPlace = holderInPlace
        self.flexColorClosed = flexColorClosed
        self.powerCycledSinceLastRealPreview = powerCycledSinceLastRealPreview
    }

    /// Every box asked is ticked; the fourth only when `powerCycleRequired`.
    public func isComplete(powerCycleRequired: Bool) -> Bool {
        scannerOn && holderInPlace && flexColorClosed && (!powerCycleRequired || powerCycledSinceLastRealPreview)
    }
}

public enum RealPreviewError: Error, Hashable, CustomStringConvertible {
    /// Hidden setting off, wrong source, busy, or confirmation incomplete.
    case notAllowed
    /// The capture (fixtures) needed for the guard is missing or unreadable.
    case noCapturedSequence(String)
    /// The log files could not be created; nothing was sent.
    case log(String)

    public var description: String {
        switch self {
        case .notAllowed: "preview on the real X1 not allowed now"
        case .noCapturedSequence(let detail): "captured sequence unavailable: \(detail)"
        case .log(let detail): "the log could not be created: \(detail)"
        }
    }
}

/// Everything the main window shows and does, without any view.
@MainActor
@Observable
public final class AppModel {
    // MARK: Scanner

    public var source: ScannerSourceKind {
        didSet {
            // Discovery mode (lot A): the virtual X1 only, whatever is chosen meanwhile.
            if discoveryMode && source != .virtual { source = .virtual }
            guard source != oldValue else { return }
            // Entering or leaving discovery mode never changes the saved "last chosen" source.
            if !discoveryMode && !restoringSource { defaults.set(source.rawValue, forKey: Keys.source) }
            session.stop()  // a preview never goes on with another source
            realPreviewActive = false
        }
    }

    // MARK: Discovery mode (lot A, step C)

    /// The application runs on the virtual X1 without a scanner: a banner says
    /// so, exports are marked as samples, and no transport to a real X1 is
    /// opened, not even the presence check (docs/decisions.md, "Discovery
    /// mode"). Not saved: every launch starts outside it.
    public private(set) var discoveryMode = false
    /// The source before discovery mode, put back when leaving it.
    private var sourceBeforeDiscovery: ScannerSourceKind?
    /// Set while leaving discovery mode puts the source back (not a choice of the user).
    private var restoringSource = false
    /// Suffix of the files written in discovery mode ("_sample"), given by the
    /// application in its language.
    private var sampleSuffix = SampleMark.defaultSuffix

    /// Whether the real X1 is visible, as the presence check found it.
    public enum Detection: Sendable, Hashable {
        case notChecked
        case checking
        case found
        case notFound
    }
    public private(set) var detection: Detection = .notChecked
    /// The presence check: the I/O Registry only, nothing opened or sent
    /// (`ScannerPresence`); replaced in tests.
    private let presence: @Sendable () -> Bool
    /// The installation check's registry snapshot (read only), at launch
    /// when no X1 is found; replaced in tests.
    private let installation: @Sendable () -> InstallationSnapshot
    /// What the launch shows when no X1 is found (user's decisions of
    /// 2026-11-25): the installation check when the adapter or the driver is
    /// missing, otherwise the "No X1 found" message; never both. Set with
    /// `detection`.
    public private(set) var launchPresentation: InstallationCheck.LaunchPresentation = .nothing

    /// File > Try Without a Scanner, or the "No X1 found" message.
    public func enterDiscovery(sampleSuffix: String) {
        guard !discoveryMode, !isBusy else { return }
        sourceBeforeDiscovery = source
        self.sampleSuffix = sampleSuffix
        discoveryMode = true
        source = .virtual
        detection = .notChecked
    }

    /// The banner's Leave Discovery Mode: the source of before, and the real
    /// X1 looked for again.
    public func leaveDiscovery() {
        guard discoveryMode, !isBusy else { return }
        discoveryMode = false
        restoringSource = true
        source = sourceBeforeDiscovery ?? .virtual
        restoringSource = false
        sourceBeforeDiscovery = nil
        Task { await detectScanner() }
    }

    /// Tests only (`@testable`): discovery mode on or off while the source
    /// stays as it is, so that each `!discoveryMode` guard can be tried alone
    /// with the real source. The application never calls it.
    func setDiscoveryModeKeepingSourceForTesting(_ on: Bool) {
        discoveryMode = on
    }

    /// The presence check, for the real source outside discovery mode: at
    /// launch, and when leaving discovery mode.
    public func detectScanner() async {
        guard !discoveryMode, source == .real, detection != .checking else { return }
        detection = .checking
        let presence = presence, installation = installation
        let (found, snapshot) = await Task.detached(priority: .userInitiated) { () -> (Bool, InstallationSnapshot?) in
            let found = presence()
            // The installation is read only when no X1 is found: with one, the chain works.
            return (found, found ? nil : installation())
        }.value
        // Discovery mode entered meanwhile: the result does not apply.
        guard !discoveryMode, source == .real else {
            detection = .notChecked
            return
        }
        if var snapshot {
            snapshot.scannerDescription = nil  // as the presence check found it
            launchPresentation = InstallationCheck.launchPresentation(for: InstallationCheck.evaluate(snapshot))
        } else {
            launchPresentation = .nothing
        }
        detection = found ? .found : .notFound
    }

    /// The mark of the files written now: in discovery mode only.
    private var sampleMark: SampleMark? { discoveryMode ? SampleMark(suffix: sampleSuffix) : nil }
    public let virtualScanner: VirtualScanner?
    /// The photograph discovery mode shows instead of the test pattern, once
    /// the application has one (`SampleFilm`); set by the application.
    public var sampleFilm: SyntheticFilm?
    /// Why the virtual X1 is unavailable, when it is.
    public let virtualScannerError: String?
    public let session: PreviewSession
    public private(set) var realStatus: RealScannerStatus = .notRead
    private let inspector: ScannerInspector

    // MARK: Settings

    public let settings: AppSettings

    // MARK: Panel and viewing

    /// The settings panel on the right.
    public let panel: PanelController
    /// Settings > Holders: the holders owned (shown in the panel) and the custom ones.
    public let holders: HolderLibrary
    /// Original and scan settings of the panel (saved, not sent to the scanner yet).
    public var scanSettings: ScanSettings {
        didSet { if let data = try? JSONEncoder().encode(scanSettings) { defaults.set(data, forKey: Keys.scanSettings) } }
    }
    public var tools = ToolState() {
        didSet {
            // The base pipette (lot 3a) needs a complete negative; Esc goes back to the tool before it.
            if tools.selected == .basePipette && oldValue.selected != .basePipette {
                guard basePipetteAvailable else { tools.selected = oldValue.selected; return }
                // Not back into crop mode (it would open Prepare › Framing): the hand instead.
                // From one pipette to the other: the tool before the first one stays the way back.
                if !oldValue.selected.isPipette { pipetteReturnTool = oldValue.showsCropOptions ? .hand : oldValue.selected }
                pipetteEntry = PipetteEntry(base: recipe.conversion?.base, enabled: recipe.conversion?.enabled ?? false)
            }
            if tools.selected != .basePipette && oldValue.selected == .basePipette {
                pipetteEntry = nil
            }
            // The grey pipette (lot 3b, step D3) needs a converted image; Esc puts the colour back.
            if tools.selected == .greyPipette && oldValue.selected != .greyPipette {
                guard greyPipetteAvailable else { tools.selected = oldValue.selected; return }
                // From one pipette to the other: the tool before the first one stays the way back.
                if !oldValue.selected.isPipette { pipetteReturnTool = oldValue.showsCropOptions ? .hand : oldValue.selected }
                greyPipetteEntry = recipe.appliedColor
                greyPipetteFailure = nil
            }
            if tools.selected != .greyPipette && oldValue.selected == .greyPipette {
                greyPipetteEntry = nil
                greyPipetteFailure = nil
            }
            // After the guards: a pipette refused (a beep) is not the one the column's button shows.
            if tools.selected.isPipette { lastPipette = tools.selected }
            trackCropMode(from: oldValue)
            // The rule's line goes with its tool; Space's temporary hand keeps it (user's decision of 2026-11-25).
            if tools.selected != .straighten, ruleLine != nil { ruleLine = nil }
        }
    }
    /// While the crop options are shown (Crop or Straightening Rule tool):
    /// the tool to go back to on Done, and the recipe Esc puts back.
    private var cropEntry: (tool: Tool, recipe: Recipe)?
    /// The grid over the image (lot 1): display only, saved between launches.
    public var grid: GridSettings {
        didSet { if grid != oldValue, let data = try? JSONEncoder().encode(grid) { defaults.set(data, forKey: Keys.grid) } }
    }
    public private(set) var viewport: Viewport
    /// Size of the visible image area, reported by the canvas.
    public var viewSize: CGSize { viewport.viewSize }
    /// The recipe of the image shown (lot 1): orientation, fine angle, crop.
    /// The turns and the angle are kept from one image to the next (a
    /// preview, then the scan of the same frame); the crop frame is not (the
    /// scan covers another area).
    public private(set) var recipe = Recipe() {
        didSet {
            // Undo covers Reset and the tone and colour changes (lot 3b): any other
            // change of the recipe (a turn, a frame, Esc in crop mode, the conversion…)
            // removes every step, so that ⌘Z never brings back a state the user has
            // left in between.
            if !applyingUndoableChange, recipe != oldValue {
                undoManager?.removeAllActions(withTarget: self)
                developGestureStart = nil  // a drag under way registers nothing
            }
            viewport.orientation = recipe.orientation
            viewport.angle = recipe.crop.angle
            // The rule's line measured the image as it was: a turn or another angle removes it.
            if !applyingRule, recipe.orientation != oldValue.orientation || recipe.crop.angle != oldValue.crop.angle {
                ruleLine = nil
            }
            if recipe.crop != oldValue.crop || recipe.orientation != oldValue.orientation {
                let region = histogramRegion
                if region != lastHistogramRegion { refreshHistogram() }
                if region != renderSampleCache?.region { refreshRenderMeasures() }
            }
        }
    }
    private var lastHistogramRegion: PixelRect?
    /// The main window's undo manager (Edit > Undo, ⌘Z), set by the window.
    @ObservationIgnored public weak var undoManager: UndoManager?
    /// Set while Reset, a tone or colour change, or their Undo or Redo, changes the recipe.
    @ObservationIgnored private var applyingUndoableChange = false
    /// The grid drawn inside the crop frame while cropping (thirds by default); nil: none. Saved.
    public var cropGridKind: GridKind? {
        didSet { defaults.set(cropGridKind?.rawValue ?? "none", forKey: Keys.cropGrid) }
    }

    /// The source pixels under the crop frame (their bounding box when the
    /// image is turned by a fine angle); nil without a frame. The histogram
    /// counts these pixels only. Setting it draws an upright frame over them.
    public var cropRect: PixelRect? {
        get {
            guard let frame = cropFrameInDocument, viewport.imageWidth > 0, viewport.imageHeight > 0 else { return nil }
            let inverse = viewport.displayTransform.inverted()
            let source = frame.applying(inverse).standardized
            let aspect = viewport.pixelAspectRatio
            // A pixel edge within a millionth counts as that edge: turns and back
            // leave 99.9999999 where 100 was.
            let tolerance = 1e-6
            let x0 = max(Int((source.minX + tolerance).rounded(.down)), 0)
            let y0 = max(Int((source.minY / aspect + tolerance).rounded(.down)), 0)
            let x1 = min(Int((source.maxX - tolerance).rounded(.up)), viewport.imageWidth)
            let y1 = min(Int((source.maxY / aspect - tolerance).rounded(.up)), viewport.imageHeight)
            guard x1 > x0, y1 > y0 else { return nil }
            return PixelRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
        }
        set {
            setCropFrame(documentRect: newValue.map { viewport.documentRect(forPixelRect: $0) }, constrain: false)
        }
    }

    // MARK: Crop and straighten (lot 1)

    /// The displayed document's size (after the quarter turns), the space of the crop frame.
    private var cropSpace: CGSize { viewport.documentSize }

    /// The frame used for the image, in displayed document coordinates
    /// (upright; the image turns under it by the fine angle); nil: the whole image.
    public var cropFrameInDocument: CGRect? {
        let size = cropSpace
        guard let frame = appliedRecipe.crop.effectiveFrame(imageSize: size), size.width > 0, size.height > 0 else { return nil }
        return CGRect(x: frame.minX * size.width, y: frame.minY * size.height,
                      width: frame.width * size.width, height: frame.height * size.height)
    }

    /// False while a scan is shown (user's decision of 2026-11-25): the X1
    /// scans FlexColor's captured window, a fixed area, until the window
    /// calculator is connected, so the frame drawn on the preview cannot match
    /// it. Neither drawn on the scan nor applied by Export; orientation and
    /// angle still are.
    public var frameAppliesToImage: Bool { !(imageKind == .scan && currentImage != nil) }

    /// The recipe as shown and exported: on a scan, without the frame and with
    /// free proportions (the constraint then only keeps the corners filled).
    public var appliedRecipe: Recipe {
        guard !frameAppliesToImage else { return recipe }
        var applied = recipe
        applied.crop.frame = nil
        applied.crop.aspect = .free
        return applied
    }

    /// Width over height the frame must keep while it is drawn or resized:
    /// the proportions chosen, or with the lock, the frame's own; nil: free.
    public var cropRatio: Double? {
        if let ratio = recipe.crop.ratio(imageSize: cropSpace) { return ratio }
        guard recipe.crop.locked, let frame = cropFrameInDocument, frame.height > 0 else { return nil }
        return frame.width / frame.height
    }

    /// A frame drawn, moved or resized (displayed document coordinates);
    /// nil removes it. With the constraint on it is kept inside the turned image.
    public func setCropFrame(documentRect: CGRect?, constrain: Bool = true) {
        // No frame drawn on a scan (frameAppliesToImage).
        guard frameAppliesToImage || documentRect == nil else { return }
        let size = cropSpace
        guard var rect = documentRect?.standardized, size.width > 0, size.height > 0, rect.width > 0, rect.height > 0 else {
            recipe.crop.frame = nil
            return
        }
        if constrain && recipe.crop.constrained {
            rect = CropGeometry.constrained(rect, imageSize: size, angle: recipe.crop.angle)
        } else {
            rect = rect.intersection(CGRect(origin: .zero, size: size))
            guard !rect.isNull, rect.width > 0, rect.height > 0 else { return }
        }
        recipe.crop.frame = CGRect(x: rect.minX / size.width, y: rect.minY / size.height,
                                   width: rect.width / size.width, height: rect.height / size.height)
    }

    /// Entering crop mode remembers the tool before it and the recipe, and
    /// shows the Framing section (Prepare tab, unfolded; lot 1b); leaving it
    /// by any means forgets them (choosing another tool keeps the changes,
    /// like Done).
    private func trackCropMode(from old: ToolState) {
        if !old.showsCropOptions, tools.showsCropOptions {
            cropEntry = (old.selected, recipe)
            panel.showFraming()
        } else if old.showsCropOptions, !tools.showsCropOptions {
            cropEntry = nil
        }
    }

    /// Done (or Return): leaves crop mode with its changes, back to the tool used before it.
    public func finishCrop() {
        guard tools.showsCropOptions else { return }
        tools.selected = cropEntry?.tool ?? .hand
    }

    /// Esc in crop mode: the whole recipe as it was when the mode was
    /// entered (frame, angle, proportions, lock, constraint, and the turns
    /// and mirror made meanwhile), then back
    /// to the tool used before it.
    public func cancelCrop() {
        guard tools.showsCropOptions else { return }
        if let entry = cropEntry { recipe = entry.recipe }
        ruleLine = nil
        framingRestores += 1
        tools.selected = cropEntry?.tool ?? .hand
    }

    /// Counts Reset and Esc in crop mode (session of 2026-11-25): the Angle
    /// field then drops a value typed and not confirmed. Without it such a
    /// value stayed in the field and was applied when the field lost the
    /// focus, after Reset: Reset seemed not to work. The Esc key reaches
    /// `escape()` with the field focused (`-X1ScanAngleProbe`). With nothing
    /// else to reset, the Reset button is disabled: a typed angle is then
    /// applied on Return or when the field loses the focus, as in any field.
    public private(set) var framingRestores = 0

    /// Esc: stopping a running preview or scan comes first, whatever the
    /// tool (the Stop button's help promises it); otherwise, in crop mode,
    /// it cancels the mode's changes. While a stop is under way, Esc does
    /// nothing (a second Esc must not cancel the crop without a word).
    public func escape() {
        if toolbar.canStop {
            stop()
        } else if toolbar.isStopping {
            return
        } else if tools.selected == .basePipette {
            // The base pipette: cancelled, its measures undone (the base, and whether the
            // conversion was applied); other changes made meanwhile in the panel stay.
            if let entry = pipetteEntry, var conversion = recipe.conversion {
                conversion.base = entry.base
                conversion.enabled = entry.enabled
                recipe.conversion = conversion
            }
            tools.selected = pipetteReturnTool
        } else if tools.selected == .greyPipette {
            // The grey pipette: cancelled, its Global points as they were when it was taken
            // (one Undo step); other colour changes made meanwhile in the panel stay.
            if let entry = greyPipetteEntry, entry.global != recipe.appliedColor.global {
                var color = recipe.appliedColor
                color.global = entry.global
                setColor(color, actionName: greyPipetteActionName)
            }
            tools.selected = pipetteReturnTool
        } else if tools.showsCropOptions {
            cancelCrop()
        } else if !measurePoints.isEmpty {
            // Last: the frozen points (lot 3c), once nothing else uses Esc.
            clearMeasurePoints()
        }
    }

    /// Nothing for Reset to do: not turned or mirrored, no frame, no angle,
    /// free proportions.
    public var framingIsReset: Bool {
        recipe.orientation == Orientation() && recipe.crop.frame == nil && recipe.crop.angle == 0
            && recipe.crop.aspect == .free && !recipe.crop.portrait
    }

    /// Reset (the Framing section's title row, lot 1b; user's decision of
    /// 2026-11-20): the orientation, the proportions, the fine angle and the
    /// frame back to their original state (not turned, free, 0°, the whole
    /// image), in or out of crop mode. The lock and the constraint are
    /// kept; in crop mode, Esc still puts back the state on entering it.
    /// Registered with `undoManager` under `actionName`: Undo puts the
    /// recipe back, Redo resets again, as long as nothing else changed the
    /// recipe and the image area is the same. Returns false when there was
    /// nothing to reset.
    @discardableResult
    public func resetFraming(actionName: String? = nil) -> Bool {
        ruleLine = nil
        framingRestores += 1
        guard !framingIsReset else { return false }
        var reset = recipe
        reset.orientation = Orientation()
        reset.crop.frame = nil
        reset.crop.angle = 0
        reset.crop.aspect = .free
        reset.crop.portrait = false
        setRecipeUndoably(reset, actionName: actionName)
        return true
    }

    /// The recipe changed by Reset, Undo or Redo: the opposite change is registered.
    func setRecipeUndoably(_ new: Recipe, actionName: String?) {
        let old = recipe
        applyingUndoableChange = true
        recipe = new
        applyingUndoableChange = false
        guard let undoManager else { return }
        undoManager.registerUndo(withTarget: self) { model in
            MainActor.assumeIsolated { model.setRecipeUndoably(old, actionName: actionName) }
        }
        if let actionName { undoManager.setActionName(actionName) }
    }

    /// A corner of the frame dragged (or a new frame drawn from `fixed`),
    /// displayed document coordinates: the frame keeps its side of `fixed`
    /// (`direction`), is at least `minimumSide` where there is room, and
    /// stops at the edge of the image (the turned image with the constraint
    /// on), never flipping over or moving its fixed corner
    /// (`CropGeometry.resized`).
    public func resizeCropFrame(fixed: CGPoint, to point: CGPoint, direction: CGVector, minimumSide: Double) {
        let size = cropSpace
        guard size.width > 0, size.height > 0 else { return }
        // With the constraint off, the frame may show empty corners but stays on the image itself.
        let rect = CropGeometry.resized(fixed: fixed, to: point, direction: direction, ratio: cropRatio,
                                        minimumSide: minimumSide, imageSize: size,
                                        angle: recipe.crop.constrained ? recipe.crop.angle : 0)
        setCropFrame(documentRect: rect)
    }

    /// The fine angle (degrees, clockwise; ±45°), kept to the tenth
    /// (`CropSettings.angleResolution`), as the slider, the field and the
    /// rule give it; the arrow keys step by whole degrees.
    public func setCropAngle(_ angle: Double) {
        recipe.crop.angle = angle
        reconstrainCrop()
    }

    /// Proportions chosen: the frame takes them (same centre and area, same
    /// direction), or without a frame, the largest frame of these
    /// proportions appears, in the image's direction.
    /// `asTyped`: a width and a height typed by the user (Custom…), kept in
    /// that direction; otherwise the direction follows the frame's (an
    /// upright frame stays upright).
    public func setCropAspect(_ aspect: CropAspect, asTyped: Bool = false) {
        if asTyped {
            recipe.crop.aspect = aspect
            recipe.crop.portrait = false
        } else {
            recipe.crop.choose(aspect, imageSize: cropSpace, currentFrame: recipe.crop.frame == nil ? nil : cropFrameInDocument)
        }
        applyCropRatio()
    }

    /// Exchanges width and height of the proportions (key X).
    public func toggleCropPortrait() {
        recipe.crop.portrait.toggle()
        if recipe.crop.aspect == .free, let frame = cropFrameInDocument {
            // Free proportions: the frame itself is turned upright or flat.
            let swapped = CGRect(x: frame.midX - frame.height / 2, y: frame.midY - frame.width / 2,
                                 width: frame.height, height: frame.width)
            setCropFrame(documentRect: swapped)
        } else {
            applyCropRatio()
        }
    }

    public func setCropLocked(_ locked: Bool) { recipe.crop.locked = locked }

    public func setCropConstrained(_ constrained: Bool) {
        recipe.crop.constrained = constrained
        reconstrainCrop()
    }

    /// The straightening rule (display coordinates): turns the image so that
    /// the line becomes horizontal or vertical. Returns what was applied.
    @discardableResult
    public func straighten(from a: CGPoint, to b: CGPoint) -> (angle: Double, axis: Straighten.Axis)? {
        guard let correction = Straighten.correction(from: a, to: b) else { return nil }
        // The line is measured on the image as shown, already turned by the current angle.
        setCropAngle(recipe.crop.angle + correction.angle)
        return (recipe.crop.angle, correction.axis)
    }

    // MARK: The straightening rule's line (session of 2026-11-25)

    /// The line of the straightening rule shown over the image (display
    /// coordinates): while it is drawn, then with what it applied. It goes
    /// with what made it: another tool (not Space's temporary hand, even while
    /// the line is drawn: the drag keeps its tool), Esc, Reset,
    /// a turn or an angle changed by other means, another preview (user's request of 2026-11-25:
    /// no click needed to remove it).
    public struct RuleLine: Sendable, Hashable {
        public var start: CGPoint
        public var end: CGPoint
        /// After the release: the angle and axis applied; nil while drawn.
        public var applied: Applied?

        public struct Applied: Sendable, Hashable {
            public var angle: Double
            public var axis: Straighten.Axis
        }
    }

    public private(set) var ruleLine: RuleLine?
    /// Set while the rule applies its angle: that change keeps the line.
    @ObservationIgnored private var applyingRule = false

    /// A rule started at `point` (display coordinates), with the rule tool only.
    public func beginRule(at point: CGPoint) {
        guard tools.effective == .straighten, currentImage != nil else { return }
        ruleLine = RuleLine(start: point, end: point)
    }

    /// The rule's end follows the pointer.
    public func dragRule(to point: CGPoint) {
        guard var line = ruleLine, line.applied == nil else { return }
        line.end = point
        ruleLine = line
    }

    /// The rule released: the image turns so that the line becomes
    /// horizontal or vertical; a line too short is removed.
    public func finishRule() {
        guard let line = ruleLine, line.applied == nil else { return }
        applyingRule = true
        defer { applyingRule = false }
        let applied = straighten(from: line.start, to: line.end)
        ruleLine = applied.map { RuleLine(start: line.start, end: line.end, applied: .init(angle: $0.angle, axis: $0.axis)) }
    }

    private func applyCropRatio() {
        guard frameAppliesToImage else { return }  // proportions kept for the next preview, no frame on a scan
        let size = cropSpace
        guard let ratio = recipe.crop.ratio(imageSize: size), size.width > 0 else { return }
        if let frame = cropFrameInDocument, recipe.crop.frame != nil {
            setCropFrame(documentRect: CropGeometry.reshaped(frame, ratio: ratio))
        } else {
            setCropFrame(documentRect: CropGeometry.largestFrame(ratio: ratio, imageSize: size, angle: recipe.crop.angle))
        }
    }

    private func reconstrainCrop() {
        guard recipe.crop.constrained, let frame = recipe.crop.frame else { return }
        let size = cropSpace
        setCropFrame(documentRect: CGRect(x: frame.minX * size.width, y: frame.minY * size.height,
                                          width: frame.width * size.width, height: frame.height * size.height))
    }
    /// Pixel under the pointer, reported by the canvas.
    public var pointer: PixelCoordinate?
    public private(set) var displayImage: CGImage?
    /// The histogram of the image analysed: the corrected values, before the conversion.
    public private(set) var histogram = Histogram.empty
    /// The histogram of the rendering (lot 3c, step A): the frame's pixels
    /// as exported (conversion, tones, colour), encoded, with the luminance;
    /// the image as it is without a conversion.
    public private(set) var renderedHistogram = Histogram.empty
    /// The shares the rendering clips (lot 3c): the one source of the
    /// histogram's and of Tones › Range's (`densityClipping`); nil without a
    /// conversion or before the measures.
    public private(set) var renderClipping: RenderClipping.Shares?
    /// What the histogram's info line says about the image shown (lot 3c).
    public private(set) var openedScanInfo: ScanInfoLine?
    /// Exposure indicator (lot 1): measured read-only on the raw samples of
    /// the last complete preview; kept while a scan is shown.
    public private(set) var exposure: ExposureReading?
    /// Clipped (red) and near-noise (violet) pixels of that preview, for the overlay.
    public private(set) var exposureZones: CGImage?
    /// Size of the preview `exposureZones` was made from.
    public private(set) var exposureZonesSize: (width: Int, height: Int)?
    /// The overlay of the zones is shown on the preview (saved).
    public var showsExposureZones: Bool {
        didSet { defaults.set(showsExposureZones, forKey: Keys.showsExposureZones) }
    }
    /// The navigator (lot 3c, step C): shown when the image goes beyond the
    /// image area (`Navigator.isNeeded`); on by default, View › Hide
    /// Navigator (⌥⌘N) turns it off. Saved.
    public var showsNavigator: Bool {
        didSet { defaults.set(showsNavigator, forKey: Keys.showsNavigator) }
    }
    private var exposureTask: Task<Void, Never>?
    private var measuredRevision = ImageRevision.none
    private var histogramTask: Task<Void, Never>?
    private var renderedRevision = ImageRevision.none
    /// Set by startPreview: the next image gets the zoom of Settings > Display.
    private var startupZoomPending = true
    private var renderTask: Task<Void, Never>?

    // MARK: Export

    public var exportSettings: ExportSettings {
        didSet { saveExportSettings() }
    }
    /// Metadata templates (Settings › Metadata, lot 2 step E): the default one
    /// goes into exports; its author and copyright into the master, once.
    public var metadataTemplates: MetadataTemplates {
        didSet {
            if let data = try? JSONEncoder().encode(metadataTemplates) { defaults.set(data, forKey: Keys.metadataTemplates) }
        }
    }
    public private(set) var lastExport: Result<URL, ExportError>?
    /// The scan shown was saved as this master (DNG and its recipe):
    /// Export then writes `<master>_v1.tif`, `_v2`… next to it.
    public private(set) var scanMaster: URL?

    // MARK: Opened file (lot 3a, File > Open…)

    /// The file shown instead of the session's image; nil: the session's
    /// preview or scan is shown. Read only, never written.
    public private(set) var openedImage: OpenedImage?
    /// Increases every time `openedImage` changes.
    private var openedRevision = 0
    /// The name of the file being read; nil when none is.
    public private(set) var openingName: String?
    public var isOpening: Bool { openingName != nil }
    /// A reduced copy of the file being read is shown: nothing else is rendered meanwhile.
    @ObservationIgnored private var showingPlaceholder = false
    /// The session's recipe while a file is shown, given back when the file closes.
    private var sessionRecipe: Recipe?

    /// The exposure shown: the last preview's, hidden while a file is shown
    /// (it does not describe that file).
    public var shownExposure: ExposureReading? { imageKind == .file ? nil : exposure }

    /// The image shown: the opened file, or the session's preview or scan.
    public var currentImage: PreviewImage? { openedImage?.image ?? session.image }

    /// What the image shown is.
    public var imageKind: ShownImageKind {
        if openedImage != nil { return .file }
        return session.kind == .scan ? .scan : .preview
    }

    /// Changes whenever the image shown gains rows or is replaced.
    public var imageRevision: ImageRevision {
        ImageRevision(session: session.imageRevision, opened: openedRevision)
    }

    /// Pixels per inch of the image shown: the scan's, the file's, or 72 for a preview.
    var imageResolution: Int {
        switch imageKind {
        case .scan: ScanScript.resolution
        case .file: openedImage?.resolution ?? 72
        case .preview: 72
        }
    }

    /// The master an export is a version of, written next to it: the saved
    /// scan shown; nil for a preview or an opened file, whose exports go to
    /// the export folder (user's tests of 2026-11-29: only the file opened
    /// is read only, not its folder's future versions).
    var exportMaster: URL? { imageKind == .scan ? scanMaster : nil }

    /// File > Open is possible: no run in progress, no file being read.
    public var canOpenImage: Bool { !session.isBusy && !isOpening && realStatus != .reading }

    /// Reads `url` off the main actor and shows it with its recipe (or a new
    /// one). The session's image stays as it was, hidden until the next run.
    @discardableResult
    public func openImage(at url: URL) async -> Result<OpenedImage, OpenedImage.OpenError> {
        openingName = url.lastPathComponent
        // A 3F: a reduced copy first, in a moment, while the whole file is read
        // (user's tests of 2026-11-29: a large 3F took a while to appear).
        let savedViewport = viewport
        let reduced = await Task.detached(priority: .userInitiated) {
            OpenedImage.readReduced(url).map { ($0.width, $0.height, DisplayImage.make(from: $0.image).map(SendableImage.init),
                                                Double($0.width) / Double($0.image.width),
                                                Double($0.height) / Double($0.image.height)) }
        }.value
        if let reduced, let image = reduced.2 {
            showingPlaceholder = true
            renderTask?.cancel()
            viewport.setImage(width: reduced.0, height: reduced.1, pixelAspectRatio: ScanDecoding.pixelAspectRatio)
            if settings.startupZoom == .fit { viewport.fit() } else { viewport.actualSize() }
            displayImage = image.image
            displayFactor = (reduced.3, reduced.4)
        }
        let result = await Task.detached(priority: .userInitiated) {
            Result { () throws(OpenedImage.OpenError) -> OpenedImage in try OpenedImage.read(url) }
        }.value
        openingName = nil
        guard case .success(let opened) = result else {
            if showingPlaceholder {
                // Back to the image shown before, as it was.
                showingPlaceholder = false
                viewport = savedViewport
                displayedKey = nil
                renderedRevision = .none
                refreshImage()
            }
            return result
        }
        showingPlaceholder = false
        show(opened)
        return result
    }

    /// Shows an image already read (tests, and `openImage`).
    func show(_ opened: OpenedImage) {
        renderTask?.cancel()
        lastExport = nil
        leavePipetteForAnotherImage()
        measurePoints = []  // they measured the previous image (lot 3c)
        if openedImage == nil { sessionRecipe = recipe }  // the preview's turns and frame, kept
        openedImage = opened
        openedRevision += 1
        // The image's size first, so that `refreshImage` keeps the recipe's frame.
        viewport.setImage(width: opened.image.width, height: opened.image.height,
                          pixelAspectRatio: ScanDecoding.pixelAspectRatio)
        if settings.startupZoom == .fit { viewport.fit() } else { viewport.actualSize() }
        startupZoomPending = false
        cropEntry = nil
        recipe = opened.recipe
        undoManager?.removeAllActions(withTarget: self)
        ruleLine = nil
        // A master: its scan's holder, resolution and focus from its XMP; a 3F: its resolution only.
        if opened.format == .masterDNG {
            let info = openedInfo(opened)
            openedScanInfo = ScanInfoLine(holder: info.holderFormat, resolution: opened.statedResolution ?? info.resolution,
                                          focusPosition: info.focusPosition)
        } else {
            openedScanInfo = ScanInfoLine(resolution: opened.statedResolution)
        }
        offerFlexColorReprise(opened)
    }

    /// Back to the session's image (a run starts, or the file is closed).
    public func closeOpenedImage() {
        guard openedImage != nil else { return }
        pendingFlexColorReprise = nil
        leavePipetteForAnotherImage()
        measurePoints = []  // they measured the previous image (lot 3c)
        openedImage = nil
        openedRevision += 1
        // The image's size first, so that `refreshImage` keeps the session recipe's frame.
        if let image = session.image {
            viewport.setImage(width: image.width, height: image.expectedHeight,
                              pixelAspectRatio: session.kind == .scan ? ScanDecoding.pixelAspectRatio
                                  : PreviewGeometry.pixelAspectRatio)
        }
        recipe = sessionRecipe ?? Recipe()
        sessionRecipe = nil
        cropEntry = nil
        startupZoomPending = true
        undoManager?.removeAllActions(withTarget: self)
        ruleLine = nil
    }

    /// What an export of the opened file says about it: the file's
    /// resolution and date, the app; a master: its scan's fields from its
    /// XMP (holder, owner, source); a 3F: no holder, no owner.
    func openedInfo(_ opened: OpenedImage) -> MasterInfo {
        let modified = (try? opened.url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        var info = MasterInfo(source: .real, resolution: opened.resolution, appVersion: appVersion,
                              date: modified ?? Date(), sample: opened.recipe.sample)
        info.publisher = MasterInfo.publisher(
            fromCopyright: Bundle.main.object(forInfoDictionaryKey: "NSHumanReadableCopyright") as? String)
        if let template = metadataTemplates.defaultTemplate {
            info.creator = template.creator
            info.rights = template.copyright
        }
        info.lines = opened.image.height
        // A master: its scan's fields (holder, owner, source), as its exports had them after the scan.
        if opened.format == .masterDNG, let data = try? Data(contentsOf: opened.url, options: .mappedIfSafe),
           let packet = TIFFXMP.packet(in: data) {
            info = info.reading(masterPacket: packet)
        }
        return info
    }

    private let defaults: UserDefaults
    private enum Keys {
        static let source = "ScannerSource"
        static let exportSettings = "ExportSettings"
        /// Last `{n}` written in each folder (path → number), lot 2.
        static let exportCounters = "ExportCounters"
        /// Metadata templates and the default one (lot 2, step E).
        static let metadataTemplates = "MetadataTemplates"
        static let scanSettings = "ScanSettings"
        static let grid = "GridSettings"
        static let showsExposureZones = "ShowExposureZones"
        static let showsNavigator = "ShowNavigator"
        static let beforeSource = "BeforeSource"
        static let cropGrid = "CropGrid"
        /// Hidden setting, no interface: `defaults write org.x1scanarm.X1Scan EnableRealPreview -bool YES`.
        static let enableRealPreview = "EnableRealPreview"
        /// Set when a real preview starts, cleared when it completes: true
        /// after a stop, an anomaly or a quit during a real preview.
        static let realPreviewInterrupted = "RealPreviewInterrupted"
        /// Hidden setting, no interface: `defaults write org.x1scanarm.X1Scan EnableRealScan -bool YES`.
        static let enableRealScan = "EnableRealScan"
        /// Bases applied to a roll (lot 3a): roll name → transmissions R G B.
        static let rollBases = "RollBases"
    }

    /// A real preview completed (scanner side) since launch, with no real run
    /// interrupted since: the X1 is in the state the scan needs. Not kept
    /// between launches.
    public private(set) var realPreviewCompletedThisLaunch = false
    /// The master saved after the last scan, or why it could not be.
    public private(set) var lastScanSave: Result<URL, ExportError>?
    /// Details of that master: recipe, SHA-256, lock, raw TIFF.
    public private(set) var lastMasterSave: MasterSave?

    /// The last real preview did not complete (stopped, anomaly, app quit or
    /// crashed while it ran): the next one asks for the X1 to be switched off
    /// and on. Kept between launches.
    public var realPreviewNeedsPowerCycle: Bool { defaults.bool(forKey: Keys.realPreviewInterrupted) }

    /// Opens the real X1 for the captured preview; replaced in tests.
    private let realConnection: @Sendable (CapturedSequenceGuard) -> any ScannerConnection
    /// Where preview logs on the real X1 are written (outside the repository).
    private let captureFolder: URL
    /// The text log of the last preview on the real X1.
    public private(set) var lastPreviewLog: URL?
    private var previewLog: CaptureLog?
    /// The log of the last real preview missed writes (disk full…).
    public var lastPreviewLogIsIncomplete: Bool { previewLog?.isIncomplete ?? false }
    /// The GPU the display, the before and the measures of the rendering use
    /// (the shared one; nil: the CPU reference). The tests of the model pass
    /// nil (2026-12-06: the CI's virtual GPU queued every test's conversions);
    /// the exports always use the shared one.
    @ObservationIgnored let renderEngine: RenderEngine?

    /// The session shows a preview on the real X1 (until the source changes).
    public private(set) var realPreviewActive = false
    /// The last preview started was on the real X1. Kept when the source
    /// changes, so that the end of a stopped real preview is still reported.
    public private(set) var lastPreviewWasReal = false

    public init(virtualScanner: () throws -> VirtualScanner,
                inspector: ScannerInspector = .realScanner,
                defaults: UserDefaults = .standard,
                realConnection: @escaping @Sendable (CapturedSequenceGuard) -> any ScannerConnection = {
                    IOKitTransport(capturedSequence: $0)
                },
                captureFolder: URL = FileManager.default.homeDirectoryForCurrentUser.appending(path: "X1-captures"),
                presence: @escaping @Sendable () -> Bool = { ScannerPresence.isScannerPresent },
                installation: @escaping @Sendable () -> InstallationSnapshot = { InstallationRegistry.snapshot() },
                renderEngine: RenderEngine? = RenderEngine.shared) {
        self.defaults = defaults
        self.renderEngine = renderEngine
        self.presence = presence
        self.installation = installation
        self.inspector = inspector
        self.realConnection = realConnection
        self.captureFolder = captureFolder
        do {
            self.virtualScanner = try virtualScanner()
            virtualScannerError = nil
        } catch {
            self.virtualScanner = nil
            virtualScannerError = String(describing: error)
        }
        session = PreviewSession()
        panel = PanelController(defaults: defaults)
        holders = HolderLibrary(store: defaults)
        var scan = defaults.data(forKey: Keys.scanSettings)
            .flatMap { try? JSONDecoder().decode(ScanSettings.self, from: $0) } ?? ScanSettings()
        // Step 3 typed the holder as free text: keep it as a custom holder, chosen.
        let migratedHolder = scan.legacyHolderName != nil
        if let name = scan.legacyHolderName {
            let holder = holders.addCustom(reference: nil, format: name, aperture: nil, frames: 1)
            scan.holderID = holder.id
            scan.clearLegacyHolder()
        }
        scanSettings = scan
        let settings = AppSettings(defaults: defaults)
        self.settings = settings
        switch settings.startupSource {
        case .virtual: source = .virtual
        case .real: source = .real
        case .last: source = defaults.string(forKey: Keys.source).flatMap(ScannerSourceKind.init) ?? .virtual
        }
        viewport = Viewport(imageWidth: 0, imageHeight: 0, mode: settings.startupZoom == .fit ? .fit : .fixed)
        showsExposureZones = defaults.bool(forKey: Keys.showsExposureZones)
        showsNavigator = defaults.object(forKey: Keys.showsNavigator) as? Bool ?? true
        // A negative's before is its base conversion by default (user's tests of 2026-12-05).
        beforeSource = defaults.string(forKey: Keys.beforeSource).flatMap(BeforeSource.init(rawValue:)) ?? .baseConversion
        let cropGrid = defaults.string(forKey: Keys.cropGrid)
        cropGridKind = cropGrid == "none" ? nil : cropGrid.flatMap(GridKind.init(rawValue:)) ?? .thirds
        grid = defaults.data(forKey: Keys.grid)
            .flatMap { try? JSONDecoder().decode(GridSettings.self, from: $0) } ?? GridSettings()
        exportSettings = defaults.data(forKey: Keys.exportSettings)
            .flatMap { try? JSONDecoder().decode(ExportSettings.self, from: $0) } ?? ExportSettings()
        metadataTemplates = defaults.data(forKey: Keys.metadataTemplates)
            .flatMap { try? JSONDecoder().decode(MetadataTemplates.self, from: $0) } ?? MetadataTemplates()
        // Not saved here: "last chosen" is the last source chosen in the interface
        // (`source.didSet`), never one imposed at launch (startup setting or
        // the -StartupSource argument).
        if migratedHolder, let data = try? JSONEncoder().encode(scanSettings) {
            defaults.set(data, forKey: Keys.scanSettings)  // converted once, not at every launch
        }
    }

    // MARK: Derived state

    /// True without an image (`ToolbarState` checks `hasImage` apart). With one:
    /// the image shown has all its rows and its run ended normally. A preview
    /// stopped (Esc) or failed is incomplete even when all its rows had arrived
    /// (session of 2026-11-25: the virtual X1's preview stopped after its last
    /// row could still be exported); no image counts as complete here.
    public var imageIsComplete: Bool {
        if openedImage != nil { return true }  // a file is read whole
        switch session.state {
        case .stopped, .failed: return session.image == nil
        default: return session.image?.isComplete ?? true
        }
    }

    public var toolbar: ToolbarState {
        var state = ToolbarState(source: source, session: session.state, virtualAvailable: virtualScanner != nil,
                     hasImage: (currentImage?.height ?? 0) > 0, hasExportFolder: exportSettings.folder != nil,
                     realPreviewEnabled: realPreviewEnabled, scanAvailable: virtualScanner?.scanFixture != nil,
                     scanHasExportFolder: exportSettings.folder != nil,
                     realScanEnabled: realScanEnabled,
                     realScanReady: realPreviewCompletedThisLaunch && !realPreviewNeedsPowerCycle,
                     imageIsComplete: imageIsComplete)
        if isExporting { state.canExport = false }  // one export at a time
        if exportNeedsSavedScan { state.canExport = false }
        // A file being read (lot 3a): its reduced copy is shown, the rest is still the previous image's.
        if isOpening {
            state.canExport = false
            state.previewBlock = .busy
            state.scanBlock = .busy
        }
        // A batch of FlexColor files (lot 4, step D): no preview nor scan meanwhile
        // (x1-reviewer, 2026-12-06: quitting must never leave a scan without its stop).
        if flexColorBatch != nil {
            state.previewBlock = .busy
            state.scanBlock = .busy
        }
        return state
    }

    /// The hidden setting (off by default): scan on the real X1 allowed, with a confirmation.
    public var realScanEnabled: Bool { defaults.bool(forKey: Keys.enableRealScan) }

    /// The hidden setting (off by default): preview on the real X1 allowed, with a confirmation.
    public var realPreviewEnabled: Bool { defaults.bool(forKey: Keys.enableRealPreview) }

    public var statusLine: ScannerStatusLine {
        switch source {
        case .virtual:
            ScannerStatusLine(source: .virtual, detail: virtualScanner == nil ? .unavailable : .session)
        case .real where realPreviewActive:
            ScannerStatusLine(source: .real, detail: .session)
        case .real:
            switch realStatus {
            case .notRead: ScannerStatusLine(source: .real, detail: .notRead)
            case .reading: ScannerStatusLine(source: .real, detail: .reading)
            case .read: ScannerStatusLine(source: .real, detail: .read)
            case .failed: ScannerStatusLine(source: .real, detail: .failed)
            }
        }
    }

    /// What the Scanner Information window shows for the current source.
    public var scannerInfo: ScannerInfo? {
        switch source {
        case .virtual: virtualScanner?.info
        case .real: if case .read(let info) = realStatus { info } else { nil }
        }
    }

    public var pixelReading: PixelReading? {
        guard let pointer, let image = currentImage else { return nil }
        return PixelProbe.reading(at: pointer, in: image)
    }

    // MARK: Actions

    /// Preview on the virtual X1. On the real X1 use `startRealPreview(_:)`.
    public func startPreview() {
        guard source == .virtual, toolbar.canPreview, var virtualScanner else { return }
        if discoveryMode, let sampleFilm { virtualScanner.film = sampleFilm }
        prepareNewPreview()
        realPreviewActive = false
        lastPreviewWasReal = false
        previewLog = nil
        session.start(on: virtualScanner)
    }

    /// FlexColor's captured preview on the real X1 (step 4): only with the
    /// hidden setting, the real source, nothing running, and every check asked
    /// confirmed (`RealPreviewConfirmation`). The transport lets through only the captured sequence; every
    /// command and response is logged under `captureFolder`. Returns the log.
    @discardableResult
    public func startRealPreview(_ confirmation: RealPreviewConfirmation) -> Result<URL, RealPreviewError> {
        guard !discoveryMode, source == .real, realPreviewEnabled,
              confirmation.isComplete(powerCycleRequired: realPreviewNeedsPowerCycle), toolbar.canPreview,
              realStatus != .reading else { return .failure(.notAllowed) }
        guard let cold = virtualScanner?.coldFixture, let warm = virtualScanner?.fixture else {
            return .failure(.noCapturedSequence(virtualScannerError ?? "no fixtures"))
        }
        let sequence: CapturedSequenceGuard
        do {
            // Both captured sequences, without the cold capture's page 0x28 read
            // (docs/decisions.md, "Real X1: cold or warm sequence").
            sequence = try CapturedSequenceGuard(alternatives: [cold, warm],
                                                 excluding: [.read(SimulatedX1.page28Read, length: 30)])
        } catch {
            return .failure(.noCapturedSequence(error.description))
        }
        let log: CaptureLog
        do {
            log = try makePreviewLog(Date())
        } catch {
            return .failure(.log(String(describing: error)))
        }
        prepareNewPreview()
        lastPreviewLog = log.textURL
        realPreviewActive = true
        lastPreviewWasReal = true
        previewLog = log
        realPreviewCompletedThisLaunch = false
        let interrupted = beginRealRun()
        session.start(onRealScanner: realConnection(sequence), log: log) { [weak self] state in
            guard let self else { return }
            self.realPreviewCompletedThisLaunch = self.endRealRun(state, interruptedBefore: interrupted)
        }
        return .success(log.textURL)
    }

    /// Marks a real run as started (interrupted until it completes); returns
    /// the flag as it was.
    private func beginRealRun() -> Bool {
        let before = realPreviewNeedsPowerCycle
        defaults.set(true, forKey: Keys.realPreviewInterrupted)
        return before
    }

    /// Updates the interrupted flag at the end of a real run. True when the
    /// scanner side completed (end of session sent), even if decoding failed:
    /// no power cycle is needed then.
    @discardableResult
    private func endRealRun(_ state: PreviewSession.State, interruptedBefore: Bool) -> Bool {
        if state == .finished {
            defaults.set(false, forKey: Keys.realPreviewInterrupted)
            return true
        }
        if case .failed(let failure) = state {
            switch failure.cause {
            case .decoding:
                defaults.set(false, forKey: Keys.realPreviewInterrupted)
                return true
            case .anomaly(.couldNotOpen):
                // Nothing was sent: back to the state before this run.
                defaults.set(interruptedBefore, forKey: Keys.realPreviewInterrupted)
            case .anomaly:
                break
            }
        }
        return false
    }

    /// FlexColor's captured 2 000 ppi scan on the virtual X1; the master is
    /// saved in the export folder at the end.
    public func startScan() {
        guard source == .virtual, toolbar.canScan, var virtualScanner else { return }
        if discoveryMode, let sampleFilm { virtualScanner.scanFilm = sampleFilm }
        prepareNewPreview(forScan: true)
        realPreviewActive = false
        lastPreviewWasReal = false
        previewLog = nil
        lastScanSave = nil
        session.startScan(on: virtualScanner) { [weak self] state in
            if state == .finished { self?.saveScan(Date()) }
        }
    }

    /// FlexColor's captured 2 000 ppi scan on the real X1 (docs/decisions.md,
    /// "Real X1: scan"): only with `EnableRealScan`, the real source, a real
    /// preview completed since launch with nothing interrupted since, and both
    /// checks confirmed. The guard lets through only the scan session with its
    /// one substitution; every command is logged. The master is saved at the end.
    @discardableResult
    public func startRealScan(_ confirmation: RealScanConfirmation) -> Result<URL, RealPreviewError> {
        guard !discoveryMode, source == .real, confirmation.isComplete, toolbar.canScan, realStatus != .reading else {
            return .failure(.notAllowed)
        }
        guard let fixture = virtualScanner?.scanFixture else {
            return .failure(.noCapturedSequence(virtualScannerError ?? "no scan capture"))
        }
        let sequence: CapturedSequenceGuard
        do {
            sequence = try CapturedSequenceGuard.scan(fixture: fixture, allowedPositions: ScanScript.focusPositionRange)
        } catch {
            return .failure(.noCapturedSequence(error.description))
        }
        let date = Date()
        let tolerance = PreviewConfiguration.defaultPositionTolerance
        let log: CaptureLog
        do {
            log = try makeLog(date, prefix: "x1scan-scan", header: [
                "X1 Scan: FlexColor 4.8.13's captured 2 000 ppi scan replayed on the real X1, \(date.ISO8601Format())",
                "Sequence: scan session of scan-sequence-2000ppi.json (frame 609 x 614 px at 2 000 ppi).",
                "One substitution: the target position of the 400-line step's window is the position read",
                "just before, accepted from \(ScanScript.focusPositionRange.lowerBound) to "
                    + "\(ScanScript.focusPositionRange.upperBound) (captured 16 651); later positions are compared with",
                "the target sent (within \(tolerance)). Every position that differs is noted below.",
            ])
        } catch {
            return .failure(.log(String(describing: error)))
        }
        prepareNewPreview(forScan: true)
        lastPreviewLog = log.textURL
        realPreviewActive = true
        lastPreviewWasReal = true
        previewLog = log
        lastScanSave = nil
        let interrupted = beginRealRun()
        session.startScan(onRealScanner: realConnection(sequence), log: log) { [weak self] state in
            guard let self else { return }
            self.endRealRun(state, interruptedBefore: interrupted)
            // Every real scan needs a complete real preview just before it, as in the
            // captures (each is one preview, then one scan); scan after scan was never captured.
            self.realPreviewCompletedThisLaunch = false
            guard state == .finished else { return }
            self.saveScan(Date())
            switch self.lastScanSave {
            case .success(let url)?:
                let size = "\(self.session.image?.width ?? 0) x \(self.session.image?.height ?? 0) px"
                log.note("saved: \(url.path(percentEncoded: false)) (\(size))")
            case .failure(let error)?:
                log.note("not saved: \(error)")
            case nil:
                break
            }
        }
        return .success(log.textURL)
    }

    /// Saves the scan's master (docs/decisions.md, "Master DNG"): a linear
    /// DNG of the decoded pixels, still a negative, never turned or cropped,
    /// written once in the export folder, named by the export template, with
    /// its recipe (orientation, angle, and the master's SHA-256) and, if asked
    /// (Settings > Export), a raw TIFF beside it; then locked. No serial
    /// number. The same name rules as Export (roll name validated, frame
    /// number moved on).
    private func saveScan(_ date: Date) {
        if scanSavedAt == nil { scanSavedAt = date }
        if exportSettings.needsRollValidation { exportSettings.validateRoll() }
        let settings = exportSettings
        // As applied to the scan: without the preview's frame.
        let recipe = appliedRecipe
        let info = scanInfo(date: date)
        let image = session.image, sample = sampleMark, lock = locksMasters, rename = masterRenameExclusive
        let context = nameContext(ppi: ScanScript.resolution)
        let destination = settings.destination(date: date)
        let minimum = destination.map { rememberedCounter(in: $0) }
        let result = Result { () throws(ExportError) -> MasterSave in
            guard let folder = destination else { throw .noFolder }
            guard let image, image.height > 0, image.isComplete else { throw .noImage }
            try ExportService.prepare(folder, settings: settings, fileManager: .default)
            return try MasterWriter.write(image.exportImage, info: info, recipe: recipe, settings: settings,
                                          folder: folder, sample: sample, rawTIFF: settings.savesRawTIFF, lock: lock,
                                          context: context, minimumCounter: minimum, renameExclusive: rename)
        }
        if case .success(let save) = result, let folder = destination { remember(save.counter, in: folder) }
        lastMasterSave = try? result.get()
        journalScan(result, date: date, destination: destination)
        lastScanSave = result.map(\.url)
        if case .success(let save) = result {
            scanMaster = save.url
            scanMasterInfo = info
        }
        if case .success = result, exportSettings.incrementsFrame { exportSettings.frame += 1 }
        // Settings > Export: "Also export after each scan" (off by default).
        if case .success = result, exportSettings.exportsAfterScan {
            Task { await self.export() }
        }
    }

    /// What the master (and a DNG export) says about the scan shown.
    private func scanInfo(date: Date) -> MasterInfo {
        var info = MasterInfo(source: lastPreviewWasReal ? .real : .virtual, resolution: ScanScript.resolution,
                              appVersion: appVersion, date: date, sample: sampleMark != nil)
        info.publisher = MasterInfo.publisher(
            fromCopyright: Bundle.main.object(forInfoDictionaryKey: "NSHumanReadableCopyright") as? String)
        if let holder = selectedHolder {
            info.holderFormat = holder.format
            info.holderReference = holder.reference
            info.holderCode = holder.code
            info.lens = MasterInfo.lens(for: holder)
        }
        info.owner = exportSettings.scannerOwner
        // Author and copyright of the default template, written once in the master
        // (user's decision 4 of 2026-11-26); nothing when it is empty.
        if let template = metadataTemplates.defaultTemplate {
            info.creator = template.creator
            info.rights = template.copyright
        }
        if let window = try? PreviewSession.scanGeometry() {
            info.windowFirstColumn = window.firstColumn
            info.windowWidth = window.width
            info.windowBinning = window.binning
        }
        info.lines = session.image?.height
        return info
    }

    /// The metadata written in `scanMaster`, reused by a DNG export.
    private var scanMasterInfo: MasterInfo?
    /// The holder and owner as they were when the preview shown completed
    /// (user's decision of 2026-11-29): its exports carry them, even if the
    /// panel changed since. Frozen by the first render of the complete image
    /// (`refreshImage`). Only its lens and owner are read for a preview.
    private var previewDeviceInfo: MasterInfo?

    /// Opens a file just exported with the application of Settings > Export
    /// (set by the app, which knows the applications).
    public var openExported: (@MainActor (URL) -> Void)?

    /// Export as DNG needs a saved scan: the master's pixels and metadata.
    public var exportNeedsSavedScan: Bool {
        exportSettings.fileType == .dng && exportMaster == nil && imageKind != .file
    }

    // MARK: Journal (lot 2, step C)

    /// The journal's words, in the app's language (set by the app).
    public var journalLabels: JournalLabels = .english
    /// Why the last journal line could not be written; nil when it was
    /// (shown in the status bar, user's request of 2026-11-26).
    public private(set) var lastJournalFailure: JournalFailure?
    /// Start of the current run, for the journal's duration.
    private var runStartedAt: Date?
    /// The current scan already has its journal line.
    private var runJournaled = false
    /// When the current scan ended and was first saved.
    private var scanSavedAt: Date?

    /// "6×7 (50200401)", for the journal.
    private var holderForJournal: String? {
        selectedHolder.map { holder in holder.format + (holder.reference.map { " (\($0))" } ?? "") }
    }

    /// A line for the scan just saved (or not saved).
    private func journalScan(_ result: Result<MasterSave, ExportError>, date: Date, destination: URL?) {
        var entry = JournalEntry(date: date, kind: .scan, outcome: .completed)
        entry.holder = holderForJournal
        entry.resolution = ScanScript.resolution
        entry.duration = runStartedAt.map { date.timeIntervalSince($0) }
        var folder = destination
        switch result {
        case .success(let save):
            entry.master = save.url.lastPathComponent
            entry.recipe = save.recipeURL.lastPathComponent
            if case .success(let tiff)? = save.rawTIFF { entry.rawTIFF = tiff.lastPathComponent }
            if case .failure(let error)? = save.rawTIFF {
                entry.outcome = .error
                entry.issue = IssueClassifier.id(for: error).rawValue
            }
            folder = save.url.deletingLastPathComponent()
        case .failure(let error):
            entry.outcome = .error
            entry.issue = IssueClassifier.id(for: error).rawValue
        }
        runJournaled = true
        writeJournal(entry, preferring: folder)
    }

    /// A line for a scan that stopped or failed before its master
    /// (called by the window when the session ends that way).
    public func recordScanEnd(_ state: PreviewSession.State) {
        guard session.kind == .scan, !runJournaled else { return }
        let date = Date()
        var entry: JournalEntry
        switch state {
        case .stopped(let outcome):
            entry = JournalEntry(date: date, kind: .scan, outcome: .stopped)
            entry.issue = (IssueClassifier.stopFailed(outcome) ? IssueID.stopIncomplete : .stoppedByUser).rawValue
        case .failed(let failure):
            entry = JournalEntry(date: date, kind: .scan, outcome: .error)
            entry.issue = IssueClassifier.id(for: failure).rawValue
        default:
            return
        }
        entry.holder = holderForJournal
        entry.resolution = ScanScript.resolution
        entry.duration = runStartedAt.map { date.timeIntervalSince($0) }
        runJournaled = true
        writeJournal(entry, preferring: exportSettings.destination(date: date))
    }

    /// Into `folder` if it exists, else the export folder if it exists; nowhere otherwise.
    func writeJournal(_ entry: JournalEntry, preferring folder: URL?) {
        let manager = FileManager.default
        var isDirectory: ObjCBool = false
        let target = [folder, exportSettings.folder].compactMap { $0 }.first {
            manager.fileExists(atPath: $0.path, isDirectory: &isDirectory) && isDirectory.boolValue
        }
        guard let target else {
            lastJournalFailure = .noFolder
            return
        }
        do {
            try ScanJournal.append(entry, labels: journalLabels, in: target)
            lastJournalFailure = nil
        } catch {
            lastJournalFailure = .write(error.localizedDescription)
        }
    }

    // MARK: Before a scan (lot 2, step C; user's decision 5 of 2026-11-26)

    /// Why a scan could not save its master, checked before it starts: no
    /// folder, or a folder missing or not writable. The free space is not
    /// checked (user's decision of 2026-11-26): a full disk is said when the
    /// write fails, with "Choose Another Folder…". Nothing is sent to the scanner here.
    public func scanDestinationProblem() -> ExportError? {
        guard let folder = exportSettings.folder else { return .noFolder }
        let manager = FileManager.default
        var isDirectory: ObjCBool = false
        guard manager.fileExists(atPath: folder.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            return .folderMissing(folder.path)
        }
        let destination = exportSettings.destination(date: Date()) ?? folder
        let checked = manager.fileExists(atPath: destination.path) ? destination : folder
        guard manager.isWritableFile(atPath: checked.path) else { return .folderUnwritable(checked.path) }
        return nil
    }

    /// After a scan whose master could not be written: try again (in the
    /// export folder as it is now, e.g. another one just chosen). The image
    /// is still the scan's: nothing is scanned again.
    public func saveScanAgain() {
        guard session.kind == .scan, session.state == .finished, case .failure? = lastScanSave else { return }
        runJournaled = false
        // The scan's own date (name, DNG, journal), not the time of this new try.
        saveScan(scanSavedAt ?? Date())
    }

    /// What file names are made of besides the settings: the holder chosen
    /// and, for a scan, its resolution.
    func nameContext(ppi: Int?) -> NameContext {
        // An opened file: the panel's holder says nothing about it (lot 3a).
        guard imageKind != .file else { return NameContext(holder: "", ppi: openedImage?.statedResolution) }
        return NameContext(holder: selectedHolder.map { ExportService.sanitizedFileName($0.format) ?? "" } ?? "", ppi: ppi)
    }

    /// The counter remembered for `folder`: the next `{n}` is never below it
    /// plus one, even after files were removed (lot 2).
    func rememberedCounter(in folder: URL) -> Int {
        let counters = defaults.dictionary(forKey: Keys.exportCounters) as? [String: Int] ?? [:]
        return (counters[folder.resolvingSymlinksInPath().standardizedFileURL.path] ?? -1) + 1
    }

    func remember(_ counter: Int?, in folder: URL) {
        guard let counter else { return }
        var counters = defaults.dictionary(forKey: Keys.exportCounters) as? [String: Int] ?? [:]
        let key = folder.resolvingSymlinksInPath().standardizedFileURL.path
        counters[key] = max(counters[key] ?? counter, counter)
        defaults.set(counters, forKey: Keys.exportCounters)
    }

    /// The app's version ("0.2"), written in the master.
    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
    }

    /// The master's rename without replacing; tests replace it to play a network volume.
    var masterRenameExclusive: @Sendable (String, String) -> Int32 = MasterWriter.renameExclusive

    /// Masters are locked once written; tests turn it off so that their temporary folders can be removed.
    var locksMasters = true

    /// `forScan`: the exposure measured on the preview stays shown during and after the scan.
    private func prepareNewPreview(forScan: Bool = false) {
        lastExport = nil
        runStartedAt = Date()
        runJournaled = false
        if forScan { lastJournalFailure = nil }  // a preview writes no journal line
        scanSavedAt = nil
        measuredRevision = .none
        // A run replaces the file shown (lot 3a): its pixels come next.
        leavePipetteForAnotherImage()
        measurePoints = []  // they measured the previous image (lot 3c)
        closeOpenedImage()
        // A new preview takes the film of Prepare › Original (user's decision of 2026-11-29),
        // and another frame: not the base measured on the previous one (its roll's, if applied).
        if !forScan, recipe.conversion != nil {
            recipe.conversion?.filmType = scanSettings.filmType
            recipe.conversion?.base = nil
        }
        if !forScan {
            // A new preview: no measure of the previous one over its rows.
            exposureTask?.cancel()
            exposure = nil
            exposureZones = nil
            exposureZonesSize = nil
        }
        scanMaster = nil
        scanMasterInfo = nil
        previewDeviceInfo = nil
        lastMasterSave = nil
        // Another image, whatever its size (user's decision after lot 1b): ⌘Z no longer
        // undoes a Reset made on the previous one.
        undoManager?.removeAllActions(withTarget: self)
        ruleLine = nil  // drawn on the previous image
        // Every new preview gets the zoom of Settings > Display when its first
        // rows arrive (refreshImage). The crop rectangle is kept if the size is the same.
        startupZoomPending = true
        // The session counts image revisions from 0 again: the next one must be rendered.
        renderedRevision = .none
    }

    private func makePreviewLog(_ date: Date) throws -> CaptureLog {
        let cold: ClosedRange<Int> = PreviewScript.coldCalibrationPositions
        let coldRange: String = "F0 00 00 01 01 01, \(cold.lowerBound) to \(cold.upperBound) (captured 14219). Every position"
        return try makeLog(date, prefix: "x1scan-apercu", header: [
            "X1 Scan: FlexColor 4.8.13's captured preview replayed on the real X1, \(date.ISO8601Format())",
            "Sequences: right after power-on (preview-sequence-cold.json, without its page 0x28",
            "read) or after earlier use (preview-sequence.json), chosen by the first page 0x20 read.",
            "Position tolerance \(PreviewConfiguration.defaultPositionTolerance); after the cold calibration's",
            coldRange,
            "that differs from the capture is noted below.",
        ])
    }

    /// `<captureFolder>/<yyyy-MM-dd>/<prefix>-<HHmmss>.txt` and `.raw`; `-2`,
    /// `-3`… are added when a log of that second already exists. The header
    /// lines are followed by the format and the serial-number warning.
    private func makeLog(_ date: Date, prefix: String, header: [String]) throws -> CaptureLog {
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let day = String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
        let time = String(format: "%02d%02d%02d", parts.hour ?? 0, parts.minute ?? 0, parts.second ?? 0)
        let folder = captureFolder.appending(path: day)
        var base = "\(prefix)-\(time)"
        var suffix = 2
        while FileManager.default.fileExists(atPath: folder.appending(path: base + ".txt").path)
                || FileManager.default.fileExists(atPath: folder.appending(path: base + ".raw").path) {
            base = "\(prefix)-\(time)-\(suffix)"
            suffix += 1
        }
        let lines = header + [
            "Format of tools/capture/cap3.py; image data in \(base).raw.",
            "Contains the scanner's serial number: keep outside the repository.",
        ]
        return try CaptureLog(textURL: folder.appending(path: base + ".txt"), rawURL: folder.appending(path: base + ".raw"),
                              header: lines.joined(separator: "\n"))
    }

    public func stop() {
        session.stop()
    }

    /// Reads the real X1 (reads only, device closed afterwards).
    public func readRealScanner() async {
        // Never while a preview runs: the preview has the scanner open.
        guard !discoveryMode, source == .real, realStatus != .reading, !session.isBusy else { return }
        realStatus = .reading
        do {
            realStatus = .read(try await inspector.read())
        } catch {
            realStatus = .failed(error)
        }
    }

    /// An export is being rendered and written (Export is disabled meanwhile).
    public internal(set) var isExporting = false

    /// The export in progress, for the status bar (lot 3a+): the file's name and how far it is (0...1).
    public struct ExportProgress: Sendable, Equatable {
        public var fileName: String
        public var fraction: Double
    }
    public internal(set) var exportProgress: ExportProgress?
    /// The file just exported, shown for a few seconds ("Export done", Show in Finder); nil afterwards.
    public internal(set) var exportDone: URL?
    /// An export that lasted at least `exportNotificationThreshold`, for a
    /// macOS notification (user's tests of 2026-12-04); nil once posted.
    public struct FinishedExport: Sendable, Equatable {
        public var url: URL
        public var duration: Duration
    }
    public internal(set) var exportToNotify: FinishedExport?
    /// Shorter exports are seen in the status bar: no notification.
    public var exportNotificationThreshold: Duration = .seconds(5)
    /// The application has posted the notification.
    public func exportNotified() { exportToNotify = nil }

    /// How long "Export done" stays in the status bar.
    public static let exportDoneDuration: Duration = .seconds(6)
    @ObservationIgnored var exportDoneTask: Task<Void, Never>?

    /// Called from the export's background task with its progress; it only grows.
    func reportExportProgress(_ fraction: Double) {
        guard var progress = exportProgress else { return }
        progress.fraction = max(progress.fraction, fraction)
        exportProgress = progress
    }

    /// Renders the recipe into the image shown and writes it, off the main
    /// actor (a scan with a fine angle takes a while to resample).
    @discardableResult
    public func export(date: Date = Date()) async -> Result<URL, ExportError> {
        guard imageIsComplete else { return .failure(.noImage) }  // Export is disabled then
        // Exporting right after typing a new roll name counts as validating it.
        if exportSettings.needsRollValidation { exportSettings.validateRoll() }
        // The recipe applied to the image shown, written as a new file with its recipe:
        // a version of the scan's master, or a preview named by the template.
        let master = exportMaster
        let resolution = imageResolution
        let image = currentImage, settings = exportSettings, recipe = appliedRecipe, sample = sampleMark
        let aspect = viewport.pixelAspectRatio
        let context = nameContext(ppi: imageKind == .preview ? nil : resolution)
        let destination = master == nil ? settings.destination(date: date) : nil
        let minimum = destination.map { rememberedCounter(in: $0) }
        // DNG: from a saved scan or an opened file only (Export is disabled otherwise).
        if exportNeedsSavedScan { return .failure(.noImage) }
        // The master's own metadata (holder, owner as they were at the scan), or
        // for a preview those frozen when it completed.
        var info = openedImage.map(openedInfo) ?? scanMasterInfo ?? previewDeviceInfo ?? scanInfo(date: scanSavedAt ?? date)
        info.filmStock = recipe.flexColor?.filmStock  // a FlexColor preset's film (lot 4, step C)
        let conversion = conversionParameters()
        // A DNG holds the positive when the conversion is active, unless Output asks for the negative (lot 3a).
        let dngConversion: ConversionParameters = settings.dngContent == .negative ? .off : conversion
        let baseTemplate = exportBaseTemplate
        let metadataFile = metadataFileURL
        let presetBrand = flexColorPresetBrand
        let software = info.software  // "X1 Scan <version> by <publisher>", as in the master
        isExporting = true
        let started = ContinuousClock.now
        exportDoneTask?.cancel()
        exportDone = nil
        exportProgress = ExportProgress(fileName: (nextExportFileName(date: date) as NSString).lastPathComponent, fraction: 0.05)
        let progress: @Sendable (Double) -> Void = { [weak self] fraction in
            Task { @MainActor in self?.reportExportProgress(fraction) }
        }
        let written = await Task.detached(priority: .userInitiated) {
            Result { () throws(ExportError) -> (url: URL, counter: Int?) in
                // The film fields already in the file or its sidecar (a 3F reopened keeps them),
                // then the recipe's (lot 2c); read here, off the main thread.
                let stored: FilmFields = metadataFile.map { ImageMetadata.read($0).film } ?? FilmFields()
                let template = MetadataTemplate.withFilm(baseTemplate, recipe: recipe, stored: stored, presetBrand: presetBrand)
                if settings.fileType == .dng {
                    guard let image, image.isComplete else { throw .noImage }
                    if let master {
                        let url = try ExportService.exportDNG(image.exportImage, info: info, recipe: recipe, versionOf: master,
                                                              sample: sample, template: template, conversion: dngConversion,
                                                              progress: progress)
                        return (url, nil)
                    }
                    return try ExportService.exportDNG(image.exportImage, info: info, recipe: recipe, settings: settings,
                                                       date: date, context: context, minimumCounter: minimum, sample: sample,
                                                       template: template, conversion: dngConversion, progress: progress)
                }
                // The scan's device fields (make, model, holder, owner), as in the master.
                let xmp = XMPPacket.export(software: software, date: date, template: template,
                                           device: info, filmStock: info.filmStock)  // a 3F: X1 Scan and the Flextight X1 only (user's decision of 2026-11-29)
                return try ExportService.exportFile(image, settings: settings, date: date, resolution: resolution,
                                                    recipe: recipe, applyRecipe: true, pixelAspectRatio: aspect,
                                                    versionOf: master, sample: sample, context: context,
                                                    minimumCounter: minimum, xmp: xmp, writesDevice: true, camera: template?.film,
                                                    conversion: conversion, progress: progress)
            }
        }.value
        isExporting = false
        exportProgress = nil
        if case .success(let file) = written {
            let duration = ContinuousClock.now - started
            if duration >= exportNotificationThreshold { exportToNotify = FinishedExport(url: file.url, duration: duration) }
            // "Export done" for a few seconds, with Show in Finder.
            exportDone = file.url
            exportDoneTask = Task { [weak self] in
                try? await Task.sleep(for: Self.exportDoneDuration)
                guard !Task.isCancelled, self?.exportDone == file.url else { return }
                self?.exportDone = nil
            }
        }
        if case .success(let file) = written, let destination { remember(file.counter, in: destination) }
        let result = written.map(\.url)
        lastExport = result
        var entry = JournalEntry(date: date, kind: .export, outcome: .completed)
        entry.master = master?.lastPathComponent
        entry.holder = holderForJournal
        entry.resolution = imageKind == .preview ? nil : resolution
        switch result {
        case .success(let url):
            entry.exports = [url.lastPathComponent]
            entry.recipe = Recipe.fileURL(forImage: url).lastPathComponent
            writeJournal(entry, preferring: url.deletingLastPathComponent())
        case .failure(let error):
            entry.outcome = .error
            entry.issue = IssueClassifier.id(for: error).rawValue
            writeJournal(entry, preferring: master?.deletingLastPathComponent() ?? destination)
        }
        // A version of a master is the same frame: the frame number does not move.
        if case .success = result, master == nil, exportSettings.incrementsFrame { exportSettings.frame += 1 }
        if case .success(let url) = result { openExported?(url) }
        return result
    }

    // MARK: Orientation (lot 1)

    // The frame and the angle follow the image (user's decision, lot 1 step F).
    public func rotateClockwise() {
        var updated = recipe
        updated.orientation.rotateClockwise()
        updated.crop.turnQuarter(clockwise: true)
        recipe = updated
    }
    public func rotateCounterclockwise() {
        var updated = recipe
        updated.orientation.rotateCounterclockwise()
        updated.crop.turnQuarter(clockwise: false)
        recipe = updated
    }
    public func mirrorHorizontally() {
        var updated = recipe
        updated.orientation.mirrorHorizontally()
        updated.crop.mirrorHorizontally()
        recipe = updated
    }
    public func toggleGrid() { grid.isVisible.toggle() }
    public func toggleNavigator() { showsNavigator.toggle() }

    /// Choosing a kind of grid shows it.
    public func showGrid(_ kind: GridKind) {
        grid.kind = kind
        grid.isVisible = true
    }

    /// A preview runs or stops, or the real X1 is being read.
    public var isBusy: Bool { session.isBusy || realStatus == .reading }

    /// For quitting: stops a running preview and returns once the stop
    /// sequence is over and any read of the real X1 has finished.
    public func stopAndWait() async {
        session.stop()
        await session.waitUntilIdle()
        while realStatus == .reading {
            try? await Task.sleep(for: .milliseconds(50))
        }
    }

    /// The holder shown in the panel: the chosen one if it is still owned, else none.
    public var selectedHolder: Holder? {
        guard let holder = holders.holder(id: scanSettings.holderID), holders.isOwned(holder.id) else { return nil }
        return holder
    }

    /// Uncompressed size of the file an export would write now (bottom bar).
    /// The pixels Export writes: turned, cropped, square (session of 2026-11-25).
    public var estimatedExportBytes: Int? {
        exportPixelSize.map { exportSettings.format.pixelBytes(width: $0.width, height: $0.height) }
    }

    /// Input size of the panel: the source pixels under the crop frame, or the whole image.
    public var inputPixelSize: (width: Int, height: Int)? {
        if let cropRect { return (cropRect.width, cropRect.height) }
        guard let image = currentImage else { return nil }
        return (image.width, image.expectedHeight)
    }

    /// Size of the file Export writes: turned, straightened, cropped (before the scale).
    public var exportPixelSize: (width: Int, height: Int)? {
        guard let image = currentImage else { return nil }
        return RecipeRenderer.outputSize(width: image.width, height: image.expectedHeight,
                                         pixelAspectRatio: viewport.pixelAspectRatio, recipe: appliedRecipe)
    }

    /// The name the next export would get.
    public func nextExportFileName(date: Date = Date()) -> String {
        // As the export will write it: with the roll name validated, a version of the
        // scan's master when a saved scan is shown, a recipe beside it, in the batch sub-folder.
        let settings = exportSettings.validated
        let master = exportMaster
        let name = ExportService.nextFileName(settings: settings, date: date, versionOf: master, withRecipe: true,
                                              sample: sampleMark,
                                              context: nameContext(ppi: imageKind == .preview ? nil : imageResolution),
                                              minimumCounter: settings.destination(date: date).map { rememberedCounter(in: $0) },
                                              fileExtension: settings.fileType.fileExtension)
        guard master == nil, let batch = settings.batchFolderName(date: date) else { return name }
        return batch + "/" + name
    }

    /// The name the next scan's master would get ("Lot-A/X1-019.dng"), lot 2.
    public func nextScanFileName(date: Date = Date()) -> String {
        let settings = exportSettings.validated
        let destination = settings.destination(date: date)
        let taken = destination.map { MasterWriter.isTaken(in: $0, rawTIFF: settings.savesRawTIFF) }
        let name = ExportService.fileName(settings: settings, date: date, context: nameContext(ppi: ScanScript.resolution),
                                          minimumCounter: destination.map { rememberedCounter(in: $0) },
                                          suffix: sampleMark?.suffix ?? "", fileExtension: MasterWriter.fileExtension) {
            taken?($0) ?? false
        }
        guard let batch = settings.batchFolderName(date: date) else { return name }
        return batch + "/" + name
    }

    // MARK: Viewport

    /// The image area changed size: window, full screen, settings panel shown or hidden.
    public func viewSizeChanged(_ size: CGSize) { viewport.viewSizeChanged(size) }

    public func zoomToFit() { viewport.fit() }
    public func zoomToFill() { viewport.fill() }
    public func zoomToActualSize() { viewport.actualSize() }
    public func zoomIn() { viewport.zoomIn() }
    public func zoomOut() { viewport.zoomOut() }
    public func zoom(to magnification: Double) { viewport.setMagnification(magnification) }
    /// A value typed in the bottom bar. Returns false (nothing changed) if it is not a number.
    @discardableResult
    public func zoom(typed text: String) -> Bool {
        guard let value = Viewport.magnification(fromTyped: text) else { return false }
        viewport.setMagnification(value)
        return true
    }
    /// Pinch or zoom tool: the canvas reports the magnification it applied.
    public func magnificationChanged(_ value: Double) { viewport.setMagnification(value) }

    // MARK: Image updates

    /// Called by the view layer when `session.imageRevision` changes: builds
    /// the display image and the histogram off the main actor, keeping only
    /// the latest result.
    public func refreshImage() {
        guard !showingPlaceholder else { return }
        leavePipetteIfUnavailable()
        let revision = imageRevision
        guard revision != renderedRevision else {
            refreshDisplay()  // the conversion or the zoom level may have changed
            return
        }
        renderedRevision = revision
        guard let image = currentImage else {
            displayImage = nil
            displayFactor = (1, 1)
            displayedKey = nil
            histogram = .empty
            renderTask?.cancel()
            refreshRenderMeasures()
            return
        }
        // A complete preview: its holder and owner are frozen for its exports.
        if imageKind == .preview, previewDeviceInfo == nil, image.isComplete {
            previewDeviceInfo = scanInfo(date: Date())
        }
        // Preview pixels are 3 times taller than wide; a scan's are square
        // (2 000 ppi both ways, docs/protocol.md §10).
        let aspect = imageKind == .preview ? PreviewGeometry.pixelAspectRatio : ScanDecoding.pixelAspectRatio
        if viewport.imageWidth != image.width || viewport.imageHeight != image.expectedHeight
            || viewport.pixelAspectRatio != aspect {
            viewport.setImage(width: image.width, height: image.expectedHeight, pixelAspectRatio: aspect)
            // Another area: the frame drawn on the previous image does not apply.
            // TODO(window calculator): once validated by captures, the scan window could be
            // enlarged to cover the turned frame drawn on the preview; today the X1 always
            // scans FlexColor's captured window, and the frame must fit inside the area scanned.
            recipe.crop.frame = nil
            cropEntry?.recipe.crop.frame = nil  // Esc cannot bring back a frame of the previous image
            undoManager?.removeAllActions(withTarget: self)  // nor ⌘Z the recipe of the previous image
        }
        if startupZoomPending {
            // A new preview: the zoom of Settings > Display, Fit by default.
            startupZoomPending = false
            if settings.startupZoom == .fit { viewport.fit() } else { viewport.actualSize() }
        }
        adoptRollBase()
        measureExposure(image, revision: revision)
        histogramTask?.cancel()
        let region = histogramRegion
        lastHistogramRegion = region
        histogramTask = Task {
            let histogram = await Task.detached(priority: .userInitiated) {
                Histogram(samples: image.corrected, width: image.width, region: region)
            }.value
            guard !Task.isCancelled, revision == self.imageRevision, region == self.histogramRegion else { return }
            self.histogram = histogram
        }
        displayedKey = nil
        refreshDisplay()
    }

    // MARK: Display and conversion (lot 3a)

    /// Width and height of a source pixel over a pixel of `displayImage`:
    /// 1 at full resolution, 2 for the first reduced level… (`ImagePyramid`).
    public private(set) var displayFactor: (x: Double, y: Double) = (1, 1)
    /// Screen pixels per point, set by the canvas (2 on a Retina screen).
    @ObservationIgnored public var displayScale: Double = 2
    /// What `displayImage` was made from; nil: nothing, or to be made again.
    @ObservationIgnored private var displayedKey: DisplayKey?
    private struct DisplayKey: Hashable {
        var revision: ImageRevision
        var conversion: ConversionSettings?
        /// The tones applied after the conversion (lot 3b); neutral without a conversion.
        var tones: ToneSettings
        /// The colour after the tones (lot 3b, step D); neutral without a conversion.
        var color: ColorSettings
        var frame: PixelRect?
        /// The pyramid level; -1 before the pyramid exists.
        var level: Int
    }
    /// The pyramid of the image shown, made once per image.
    @ObservationIgnored private var pyramidCache: (revision: ImageRevision, pyramid: ImagePyramid)?
    /// The parameters last resolved, for the display and the export.
    @ObservationIgnored private var parametersCache: (key: ParametersKey, parameters: ConversionParameters)? {
        didSet { if parametersCache?.key != oldValue?.key { measuresChanged &+= 1 } }
    }
    /// Counts the measures cached, so that what reads them is observed (step C).
    private var measuresChanged = 0
    private struct ParametersKey: Hashable {
        var revision: ImageRevision
        var conversion: ConversionSettings
        var frame: PixelRect?
    }

    /// The conversion settings of the image shown, as Develop › Conversion
    /// shows them: the recipe's, or before any choice the film type of
    /// Prepare › Original, not applied.
    public var conversionSettings: ConversionSettings {
        if let conversion = recipe.conversion { return conversion }
        // A first conversion takes Auto's percentiles of Settings › Develop (lot 3b).
        var conversion = ConversionSettings(filmType: scanSettings.filmType, enabled: false)
        conversion.blackPercentile = settings.autoBlackPercentile
        conversion.whitePercentile = settings.autoWhitePercentile
        return conversion
    }

    /// The film of the image shown: one value per image, in its recipe,
    /// shown by both Prepare › Original and Develop › Conversion (user's
    /// decision of 2026-11-29); before any choice, Prepare's saved film.
    public var filmType: FilmType { recipe.conversion?.filmType ?? scanSettings.filmType }

    /// Prepare › Original › Film or Develop › Conversion › Film: the image's
    /// film, converted with it. For a preview or a scan it is also Prepare's
    /// saved film, which every new preview takes; an opened file keeps its own.
    public func setFilmType(_ type: FilmType) {
        var conversion = conversionSettings
        conversion.filmType = type
        conversion.enabled = true
        recipe.conversion = conversion
        if imageKind != .file { scanSettings.filmType = type }
        adoptRollBase()
        leavePipetteIfUnavailable()
    }

    // MARK: Metadata of the image shown (lot 3a+)

    /// The file whose metadata the Metadata tool shows: the opened file, or
    /// the saved scan's master; nil for a preview (no file yet).
    public var metadataFileURL: URL? {
        switch imageKind {
        case .file: openedImage?.url
        case .scan: scanMaster
        case .preview: nil
        }
    }

    /// The film fields saved with the image (lot 2c): kept in its recipe
    /// (written with its exports), not an Undo step, like the other metadata.
    public func setRecipeFilm(_ film: FilmFields) {
        let value: FilmFields? = film.isEmpty ? nil : film
        guard recipe.film != value else { return }
        // Metadata, not a development step: the Undo steps of the image stay.
        applyingUndoableChange = true
        recipe.film = value
        applyingUndoableChange = false
    }

    // MARK: Roll base (lot 3a; the roll's finer management comes with lot 6)

    /// The roll named in the export settings ({roll}), trimmed; empty: none.
    public var currentRoll: String { exportSettings.roll.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Bases applied to a roll, kept between launches: roll name → transmissions R G B.
    public var rollBases: [String: [Double]] {
        (defaults.dictionary(forKey: Keys.rollBases) as? [String: [Double]]) ?? [:]
    }

    /// "Apply to the Roll" can be used: a roll is named and a negative is converted with a base.
    public var canApplyBaseToRoll: Bool { !currentRoll.isEmpty && resolvedBase != nil && activeConversion != nil }

    /// The base of the image shown becomes its roll's: the next images of
    /// the roll without a base of their own take it.
    public func applyBaseToRoll() {
        guard canApplyBaseToRoll, let base = resolvedBase else { return }
        var bases = rollBases
        bases[currentRoll] = base
        defaults.set(bases, forKey: Keys.rollBases)
        var conversion = conversionSettings
        if conversion.base == nil { conversion.base = FilmBase(transmission: base, origin: .estimated) }
        conversion.base?.roll = currentRoll
        recipe.conversion = conversion
    }

    /// A negative without a base of its own takes its roll's, if one was applied.
    func adoptRollBase() {
        guard imageKind != .file, var conversion = recipe.conversion, conversion.filmType.isNegative, conversion.base == nil,
              !currentRoll.isEmpty, let base = rollBases[currentRoll], base.count == 3 else { return }
        conversion.base = FilmBase(transmission: base, origin: .roll, roll: currentRoll)
        recipe.conversion = conversion
    }

    /// "Undo conversion" and back: the raw image, the settings kept.
    public func setConversionEnabled(_ enabled: Bool) {
        var conversion = conversionSettings
        conversion.enabled = enabled
        recipe.conversion = conversion
        leavePipetteIfUnavailable()  // the grey pipette needs the conversion
    }

    /// The analysis margin, 0...0.10 of the frame (lot 3a, step E).
    public func setAnalysisMargin(_ margin: Double) {
        var conversion = conversionSettings
        conversion.setMargin(margin)
        recipe.conversion = conversion
    }

    // MARK: Tones and colour (lot 3b)

    /// The tones of the image shown, as Develop › Tones shows them.
    public var toneSettings: ToneSettings { recipe.appliedTones }
    /// The colour of the image shown, as Develop › Colour shows it.
    public var colorSettings: ColorSettings { recipe.appliedColor }

    /// The part of the recipe a tone or colour change touches, and its Undo
    /// puts back: the tones, the colour, and Auto's percentiles (kept in the
    /// conversion, lot 3a; nil without one).
    struct DevelopState: Equatable {
        var tones: ToneSettings?
        var color: ColorSettings?
        var blackPercentile: Double?
        var whitePercentile: Double?
    }

    var developState: DevelopState {
        DevelopState(tones: recipe.tones, color: recipe.color, blackPercentile: recipe.conversion?.blackPercentile,
                     whitePercentile: recipe.conversion?.whitePercentile)
    }

    /// The tones and colour when a slider drag began; nil outside a drag.
    @ObservationIgnored private var developGestureStart: DevelopState?

    /// Develop › Tones: every change is undone by ⌘Z (lot 3b), one step per
    /// call (a field, a double-click, a menu, Auto) or per drag
    /// (`beginDevelopGesture` … `endDevelopGesture`). Only the tones and
    /// the colour are put back, never the framing or the conversion.
    public func setTones(_ tones: ToneSettings, actionName: String? = nil) {
        var state = developState
        state.tones = tones.isNeutral ? nil : tones
        changeDevelop(to: state, actionName: actionName)
    }

    /// The range Develop › Colour's C/M/Y sliders show (step D2): the
    /// panel's choice, not the recipe's; Global at launch.
    public var colorRange: ColorRange = .global

    /// Develop › Colour, undone as `setTones` is.
    public func setColor(_ color: ColorSettings, actionName: String? = nil) {
        var state = developState
        state.color = color.isNeutral ? nil : color
        changeDevelop(to: state, actionName: actionName)
    }

    /// Auto (Develop › Tones, lot 3b): the black and white points per channel
    /// measured on the analysis area with the percentiles of Settings ›
    /// Develop, and every setting that moves those points back to 0:
    /// Exposure, Density, the density window, Whites and Blacks (user's tests
    /// of 2026-12-02: a conversion is already measured with Auto's points, so
    /// an Auto that kept Exposure changed nothing visible). The shape of the
    /// curve (rendering, contrast, highlights, shadows, midtones, soft toe
    /// and shoulder) stays. One Undo step; the status bar says what it did,
    /// also when the image already had Auto's points.
    public func autoTones(actionName: String? = nil) {
        guard activeConversion != nil else { return }
        var state = developState
        var tones = recipe.appliedTones
        tones.exposure = 0
        tones.density = 0
        tones.window = nil
        tones.whites = 0
        tones.blacks = 0
        state.tones = tones.isNeutral ? nil : tones
        state.blackPercentile = settings.autoBlackPercentile
        state.whitePercentile = settings.autoWhitePercentile
        let changed = state != developState
        changeDevelop(to: state, actionName: actionName)
        reportAuto(changed ? .applied : .alreadyApplied)
    }

    /// Settings › Develop: Auto's percentiles. The image shown, when converted,
    /// is measured again with them at once, its other tones kept (user's
    /// request of 2026-12-02: a change of percentile did nothing until Auto);
    /// one Undo step. Other images keep theirs until Auto. The same values
    /// again (a field left without typing) change nothing, not even an image
    /// rendered with other percentiles.
    public func setAutoPercentiles(black: Double, white: Double, actionName: String? = nil) {
        let before = (settings.autoBlackPercentile, settings.autoWhitePercentile)
        settings.autoBlackPercentile = black
        settings.autoWhitePercentile = white
        guard (settings.autoBlackPercentile, settings.autoWhitePercentile) != before,
              activeConversion != nil else { return }
        var state = developState
        state.blackPercentile = settings.autoBlackPercentile
        state.whitePercentile = settings.autoWhitePercentile
        guard state != developState else { return }
        changeDevelop(to: state, actionName: actionName)
        reportAuto(.measuredAgain)
    }

    /// What Auto, or a change of its percentiles, did to the image shown: in
    /// the status bar for a few seconds, with the percentiles used.
    public struct AutoReport: Sendable, Equatable {
        public enum Outcome: Sendable, Equatable {
            /// Auto changed the image.
            case applied
            /// The image already had Auto's points: nothing to change.
            case alreadyApplied
            /// Settings › Develop: the image shown measured with new percentiles.
            case measuredAgain
        }
        public var outcome: Outcome
        /// Fractions, e.g. 0.001 and 0.999.
        public var black: Double
        public var white: Double
        /// Tells two reports with the same values apart (the status bar shows each).
        public var serial: Int
    }
    public private(set) var autoReport: AutoReport?
    public static let autoReportDuration: Duration = .seconds(4)
    @ObservationIgnored private var autoReportTask: Task<Void, Never>?

    private func reportAuto(_ outcome: AutoReport.Outcome) {
        let report = AutoReport(outcome: outcome, black: settings.autoBlackPercentile,
                                white: settings.autoWhitePercentile, serial: (autoReport?.serial ?? 0) + 1)
        autoReport = report
        autoReportTask?.cancel()
        autoReportTask = Task { [weak self] in
            try? await Task.sleep(for: Self.autoReportDuration)
            guard !Task.isCancelled, self?.autoReport == report else { return }
            self?.autoReport = nil
        }
    }

    /// A slider drag begins: its changes make one Undo step, registered when it ends.
    public func beginDevelopGesture() {
        if developGestureStart == nil { developGestureStart = developState }
    }

    /// A slider drag ends: one Undo step back to where it began, if anything changed.
    public func endDevelopGesture(actionName: String? = nil) {
        guard let start = developGestureStart else { return }
        developGestureStart = nil
        if start != developState { registerDevelopUndo(back: start, actionName: actionName) }
    }

    /// Sets the tones and colour without removing the Undo steps (a develop
    /// change is undoable itself), and registers its own unless a drag is under way.
    private func changeDevelop(to state: DevelopState, actionName: String?) {
        let old = developState
        guard state != old else { return }
        setDevelopState(state)
        if developGestureStart == nil { registerDevelopUndo(back: old, actionName: actionName) }
    }

    private func setDevelopState(_ state: DevelopState) {
        var updated = recipe
        updated.tones = state.tones
        updated.color = state.color
        if var conversion = updated.conversion, let black = state.blackPercentile, let white = state.whitePercentile {
            conversion.blackPercentile = black
            conversion.whitePercentile = white
            updated.conversion = conversion
        }
        applyingUndoableChange = true
        recipe = updated
        applyingUndoableChange = false
    }

    /// Undo puts `state` back and registers the way forward again (Redo).
    private func registerDevelopUndo(back state: DevelopState, actionName: String?) {
        guard let undoManager else { return }
        undoManager.registerUndo(withTarget: self) { model in
            MainActor.assumeIsolated {
                let current = model.developState
                model.setDevelopState(state)
                model.registerDevelopUndo(back: current, actionName: actionName)
            }
        }
        if let actionName { undoManager.setActionName(actionName) }
    }

    // MARK: Base pipette (lot 3a, step D)

    /// The tool selected before the base pipette, given back by Return or Esc.
    @ObservationIgnored private var pipetteReturnTool: Tool = .hand
    /// The base before the base pipette was taken, put back by Esc.
    private struct PipetteEntry {
        var base: FilmBase?
        var enabled: Bool
    }

    /// Another image is shown: the pipette's measures belong to the previous
    /// one, Esc must not bring them onto this one; the tool before comes back.
    private func leavePipetteForAnotherImage() {
        guard tools.selected.isPipette else { return }
        pipetteEntry = nil
        greyPipetteEntry = nil
        tools.selected = pipetteReturnTool
    }
    @ObservationIgnored private var pipetteEntry: PipetteEntry?

    /// Return with a pipette: its last measure is kept, the tool before comes back.
    public func finishPipette() {
        guard tools.selected.isPipette else { return }
        tools.selected = pipetteReturnTool
    }

    /// The base pipette can be used: a complete image whose film is a negative.
    public var basePipetteAvailable: Bool { currentImage?.isComplete == true && filmType.isNegative }

    /// The pipette goes when it can no longer measure (a positive film, a new
    /// image, a preview starting, the conversion undone): back to the tool before it.
    func leavePipetteIfUnavailable() {
        if tools.selected == .basePipette && !basePipetteAvailable { tools.selected = pipetteReturnTool }
        if tools.selected == .greyPipette && !greyPipetteAvailable { tools.selected = pipetteReturnTool }
    }

    // MARK: Before / after (lot 3c, step D)

    /// How the image area compares the rendering with the before (Y cycles); Simple at launch.
    public var compareMode: CompareMode = .simple {
        didSet { if compareMode != oldValue { refreshBefore() } }
    }
    /// B held in Simple mode: the before instead of the rendering.
    public var showingBefore = false {
        didSet { if showingBefore != oldValue { refreshBefore() } }
    }
    /// Side by Side: the before on the right instead of the left.
    public var compareSwapped = false
    /// Split: the separator, as a share of the image area's width from its left.
    public var compareSplit = CompareSplit.initial
    /// What the before shows; saved (Settings-like choice of the View menu).
    public var beforeSource: BeforeSource {
        didSet {
            defaults.set(beforeSource.rawValue, forKey: Keys.beforeSource)
            if beforeSource != oldValue { refreshBefore() }
        }
    }
    /// Y: the next comparison mode.
    public func cycleCompareMode() { compareMode = compareMode.next }

    /// The before is on the screen now (a mode other than Simple, or B held).
    public var showsBefore: Bool { compareMode != .simple || showingBefore }
    /// What the before is in fact: the base conversion only for a converted
    /// negative (user's tests of 2026-12-05: a positive's before stays the original).
    public var beforeShown: BeforeSource { baseConversionAvailable ? beforeSource : .original }
    /// The base conversion can be the before: a converted negative.
    public var baseConversionAvailable: Bool { activeConversion?.filmType.isNegative == true }
    /// The before as displayed; `beforeFactor` as `displayFactor`.
    public private(set) var beforeImage: CGImage?
    public private(set) var beforeFactor: (x: Double, y: Double) = (1, 1)
    /// The navigator's thumbnail with a conversion: the image as scanned (the
    /// negative; a positive's image analysed), from the pyramid's smallest
    /// level (the brief of lot 3c); nil without a conversion (`displayImage` is that image then).
    private var navigatorMade: (revision: ImageRevision, image: CGImage, factor: (x: Double, y: Double))?
    @ObservationIgnored private var navigatorRevision: ImageRevision?
    /// The navigator's image and its factor (as `displayFactor`): the image
    /// as scanned, never the rendering; nil while it is being made.
    public var navigatorThumbnail: (image: CGImage, factor: (x: Double, y: Double))? {
        guard activeConversion != nil else { return displayImage.map { ($0, displayFactor) } }
        guard let made = navigatorMade, made.revision == imageRevision else { return nil }
        return (made.image, made.factor)
    }

    @ObservationIgnored private var beforeKey: BeforeKey?
    @ObservationIgnored private var beforeTask: Task<Void, Never>?
    private struct BeforeKey: Hashable {
        var revision: ImageRevision
        var conversion: ConversionSettings?
        var frame: PixelRect?
        var level: Int
    }

    /// Makes `beforeImage` when the before is shown and its image, source
    /// or pyramid level changed: the image as scanned at full resolution, or
    /// the base conversion (neutral tones and colour) at the display's level.
    func refreshBefore() {
        guard showsBefore, !showingPlaceholder, let image = currentImage else { return }
        let revision = imageRevision
        let conversion = beforeShown == .baseConversion ? activeConversion : nil
        let frame = conversion == nil ? nil : analysisFrame
        let pyramid = pyramidCache?.revision == revision ? pyramidCache?.pyramid : nil
        let scale = viewport.magnification * displayScale
        let level = conversion == nil ? 0 : (pyramid?.levelIndex(forScale: scale) ?? -1)
        let key = BeforeKey(revision: revision, conversion: conversion, frame: frame, level: level)
        guard key != beforeKey else { return }
        // Never the before of another image or of the other source (its label would be wrong);
        // another pyramid level keeps the one shown until the next is made.
        if beforeKey?.revision != revision || beforeKey?.conversion != conversion { beforeImage = nil }
        beforeKey = key
        beforeTask?.cancel()
        let cached: ConversionParameters? = conversion.flatMap { conversion in
            parametersCache.flatMap { cache in
                cache.key == ParametersKey(revision: revision, conversion: conversion, frame: frame) ? cache.parameters : nil
            }
        }
        beforeTask = Task {
            let engine = renderEngine
            let made = await Task.detached(priority: .userInitiated) { () -> (SendableImage?, Double, Double) in
                guard let conversion else { return (DisplayImage.make(from: image).map(SendableImage.init), 1, 1) }
                let full = image.exportImage
                let parameters = cached ?? ConversionAnalysis.parameters(for: full, settings: conversion, frame: frame)
                let levels = pyramid ?? ImagePyramid(full)
                let reduced = levels.levels[levels.levelIndex(forScale: scale)]
                let base = Conversion.render(reduced, parameters: parameters.developed(.neutral, color: .neutral), engine: engine)
                return (DisplayImage.make(from: base).map(SendableImage.init),
                        Double(full.width) / Double(reduced.width), Double(full.height) / Double(reduced.height))
            }.value
            guard !Task.isCancelled, revision == self.imageRevision else { return }
            self.beforeImage = made.0?.image
            self.beforeFactor = (made.1, made.2)
        }
    }

    /// The navigator's thumbnail of the image as scanned, once per image, from `levels`.
    private func refreshNavigatorImage(_ levels: ImagePyramid, revision: ImageRevision, full: (width: Int, height: Int)) {
        guard navigatorRevision != revision, let smallest = levels.levels.last else { return }
        navigatorRevision = revision
        Task {
            let made = await Task.detached(priority: .utility) { DisplayImage.make(from: smallest).map(SendableImage.init) }.value
            guard revision == self.imageRevision, let image = made?.image else { return }
            self.navigatorMade = (revision, image,
                                  (Double(full.width) / Double(smallest.width), Double(full.height) / Double(smallest.height)))
        }
    }

    // MARK: Densitometer (lot 3c, step B)

    /// What the densitometer reads at `pixel` of the image shown: the values
    /// as exported and the film's densities of the grey pipette's area, its
    /// cells of `cell` source pixels (nil: sized to the zoom shown). Nil
    /// outside the image, or while a conversion is not measured yet (its
    /// values would be wrong).
    public func renderedReading(at pixel: PixelCoordinate, cell: Int? = nil) -> RenderedReading? {
        guard let image = currentImage else { return nil }
        let parameters: ConversionParameters?
        if activeConversion != nil {
            guard let measured = measuredDevelopedParameters else { return nil }
            parameters = measured
        } else {
            parameters = nil
        }
        return RenderedReading.read(image.corrected, width: image.width, height: image.height, at: pixel,
                                    cell: cell ?? greyPipetteCell, parameters: parameters)
    }

    /// The reading under the pointer (the status bar, Information › Measures).
    public var pointerReading: RenderedReading? { pointer.flatMap { renderedReading(at: $0) } }

    /// The points frozen by a ⌥-click with the hand (at most
    /// `MeasurePoint.maximumCount`); cleared by Esc, the Clear button or
    /// another image. Not in the recipe, never exported.
    public private(set) var measurePoints: [MeasurePoint] = []

    /// A ⌥-click with the hand at `pixel`: removes the point there (within
    /// `measurePointReach` screen points), otherwise freezes a new one.
    /// False when nothing changed (all the points taken, no image).
    @discardableResult
    public func toggleMeasurePoint(at pixel: PixelCoordinate) -> Bool {
        guard currentImage != nil else { return false }
        let magnification = viewport.magnification.isFinite && viewport.magnification > 0 ? viewport.magnification : 1
        guard let points = MeasurePoint.toggled(measurePoints, at: pixel, reach: Self.measurePointReach / magnification,
                                                aspect: viewport.pixelAspectRatio, cell: greyPipetteCell) else { return false }
        measurePoints = points
        return true
    }
    /// How near a ⌥-click must be to a point to remove it, in screen points.
    public static let measurePointReach = 8.0

    public func clearMeasurePoints() { measurePoints = [] }

    /// The reading of a frozen point, with the settings shown now.
    public func reading(of point: MeasurePoint) -> RenderedReading? { renderedReading(at: point.pixel, cell: point.cell) }

    // MARK: Neutral grey pipette (lot 3b, step D3)

    /// The pipette the column's pipette button shows and takes on a click:
    /// the one selected, or else the last one used (user's tests of
    /// 2026-12-04: one button for both, as a tool group).
    public private(set) var lastPipette: Tool = .basePipette

    /// The pipette the column's button shows: the one selected; else the last
    /// used, unless only the other can be taken now (a positive converted:
    /// the grey one), so that a click never only beeps when one would work.
    public var shownPipette: Tool {
        if tools.selected.isPipette { return tools.selected }
        let other: Tool = lastPipette == .basePipette ? .greyPipette : .basePipette
        return !pipetteAvailable(lastPipette) && pipetteAvailable(other) ? other : lastPipette
    }

    /// The pipette `tool` can be taken now.
    public func pipetteAvailable(_ tool: Tool) -> Bool {
        switch tool {
        case .basePipette: basePipetteAvailable
        case .greyPipette: greyPipetteAvailable
        default: false
        }
    }

    /// The grey pipette can be used: a converted image.
    public var greyPipetteAvailable: Bool { activeConversion != nil }
    /// The colour before the grey pipette was taken, put back by Esc.
    @ObservationIgnored private var greyPipetteEntry: ColorSettings?
    /// Why the last click could not neutralise the area; nil after a measure that worked.
    public private(set) var greyPipetteFailure: NeutralPipette.Failure?
    /// Counts the refused clicks, so that each is announced, the same reason twice included.
    public private(set) var greyPipetteFailures = 0
    /// Set by the application: the Edit › Undo name of the pipette's changes.
    @ObservationIgnored public var greyPipetteActionName: String?
    /// The FlexColor settings of the 3F just opened, waiting for the user's
    /// answer (Settings › Develop: Ask; lot 4); nil otherwise.
    public internal(set) var pendingFlexColorReprise: FlexColorReprise?
    /// Edit › Undo's name for taking FlexColor's settings, set by the window (localised).
    @ObservationIgnored public var flexColorRepriseActionName: String?
    /// The FlexColor presets imported (lot 4, step C), read by
    /// `reloadFlexColorPresets()` from `flexColorPresetsFolder`.
    public internal(set) var flexColorPresets = FlexColorPresetLibrary()
    /// Where imported presets are copied (Application Support; a test's own folder).
    @ObservationIgnored public var flexColorPresetsFolder = FlexColorPresetLibrary.defaultFolder
    /// Moves a preset file to the Trash (Settings › Presets › Delete, lot 2c);
    /// replaced in the tests, which must not fill the user's Trash.
    @ObservationIgnored public var trashFlexColorPresetFile: (URL) throws -> Void = { url in
        try FileManager.default.trashItem(at: url, resultingItemURL: nil)
    }
    /// Edit › Undo's name for a preset chosen, set by the window (localised).
    @ObservationIgnored public var flexColorPresetActionName: String?
    /// The FlexColor batch export in progress (lot 4, step D); nil otherwise.
    public internal(set) var flexColorBatch: FlexColorBatchProgress?
    /// File › Stop: the batch ends after the file being written.
    @ObservationIgnored var flexColorBatchStopRequested = false

    /// The click of the grey pipette: Develop › Colour's global points set so
    /// that the 5 × 5 area at `pixel` prints grey, the ranges and the
    /// saturation kept; one Undo step per click. The pipette stays until
    /// Return (kept) or Esc (the colour as it was). False when the area could
    /// not be neutralised (`greyPipetteFailure` says why) or not measured.
    @discardableResult
    public func measureNeutral(at pixel: PixelCoordinate) -> Bool {
        guard greyPipetteAvailable, let reading = greyLoupeReading(at: pixel) else { return false }
        guard let parameters = measuredDevelopedParameters else {
            greyPipetteFailure = .notMeasured
            greyPipetteFailures &+= 1
            return false
        }
        let t = (reading.transmission[0], reading.transmission[1], reading.transmission[2])
        switch NeutralPipette.globalPoints(for: t, parameters: parameters, color: recipe.appliedColor) {
        case .success(let points):
            greyPipetteFailure = nil
            var color = recipe.appliedColor
            color.global = points
            setColor(color, actionName: greyPipetteActionName)
            colorRange = .global  // the fields show the points the click set
            return true
        case .failure(let failure):
            greyPipetteFailure = failure
            greyPipetteFailures &+= 1
            return false
        }
    }

    /// The side of a grey pipette's loupe cell, in source pixels: about
    /// `greyPipetteCellPoints` on the screen at the zoom shown, so that the
    /// measured area (5 × 5 cells, about 10 points) is what the eye sees as
    /// one tone, the grain averaged out (user's tests of 2026-12-04: 5 × 5
    /// source pixels at 8 % gave corrections 5 to 11 points apart 7 pixels away).
    public var greyPipetteCell: Int {
        let magnification = viewport.magnification
        guard magnification.isFinite, magnification > 0 else { return 1 }
        return min(max(Int((Self.greyPipetteCellPoints / magnification).rounded()), 1), Self.greyPipetteMaximumCell)
    }
    public static let greyPipetteCellPoints = 2.0
    public static let greyPipetteMaximumCell = 40

    /// The raw reading the grey pipette measures at `pixel`, its cells sized to the zoom.
    func greyLoupeReading(at pixel: PixelCoordinate) -> LoupeReading? {
        guard let image = currentImage else { return nil }
        return LoupeReading.read(image.corrected, width: image.width, height: image.height, at: pixel,
                                 cell: greyPipetteCell)
    }

    /// What the grey pipette's loupe shows at `pixel`: the pixels as printed
    /// (the conversion, the tones and the colour), linear light; nil outside
    /// or before the measures.
    public func printedLoupeReading(at pixel: PixelCoordinate) -> LoupeReading? {
        guard let parameters = measuredDevelopedParameters, var reading = greyLoupeReading(at: pixel) else { return nil }
        func printed(_ t: [Double]) -> [Double] {
            let light = parameters.apply((t[0], t[1], t[2]))
            return [max(light.0, 1e-6), max(light.1, 1e-6), max(light.2, 1e-6)]
        }
        reading.grid = reading.grid.map { $0.map(printed) }
        reading.transmission = printed(reading.transmission)
        return reading
    }

    /// What the pixel loupe shows at `pixel` of the image shown (raw pixels,
    /// before the conversion); nil outside, or too near the border.
    public func loupeReading(at pixel: PixelCoordinate) -> LoupeReading? {
        guard let image = currentImage else { return nil }
        return LoupeReading.read(image.corrected, width: image.width, height: image.height, at: pixel)
    }

    /// The click of the base pipette: the 5 × 5 area at `pixel` becomes the
    /// recipe's measured base and the conversion is applied. The pipette
    /// stays: each click replaces the measure, until Return (kept) or Esc
    /// (undone) (user's decision of 2026-11-29). False when nothing could be measured.
    @discardableResult
    public func measureBase(at pixel: PixelCoordinate) -> Bool {
        guard basePipetteAvailable, let reading = loupeReading(at: pixel) else { return false }
        var conversion = conversionSettings
        conversion.base = FilmBase(transmission: reading.transmission, origin: .measured,
                                   point: CGPoint(x: pixel.x, y: pixel.y), size: LoupeReading.areaSide)
        conversion.enabled = true
        recipe.conversion = conversion
        return true
    }

    /// The base used by the conversion shown (measured, from the roll or
    /// estimated), R G B transmissions; nil for a positive or without conversion.
    public private(set) var resolvedBase: [Double]?

    /// The conversion shown and exported: the recipe's, when enabled, on a
    /// complete image; nil: the image as the scanner gave it.
    public var activeConversion: ConversionSettings? {
        guard let conversion = recipe.conversion, conversion.enabled, currentImage?.isComplete == true else { return nil }
        return conversion
    }

    /// The frame the automatic measures use, in source pixels (lot 3a): the
    /// crop applied to the image, or nil for the whole image.
    var analysisFrame: PixelRect? { frameAppliesToImage ? histogramRegion : nil }

    /// The parameters of the active conversion for the image shown (resolved
    /// on the full image, shared by the screen and the export), with the
    /// recipe's tones (lot 3b). The measures are cached apart from the tones:
    /// moving a tone slider measures nothing again.
    func conversionParameters() -> ConversionParameters {
        guard let conversion = activeConversion, let image = currentImage else { return .off }
        let key = ParametersKey(revision: imageRevision, conversion: conversion, frame: analysisFrame)
        if let cache = parametersCache, cache.key == key { return cache.parameters.developed(recipe.appliedTones, color: recipe.appliedColor) }
        let parameters = ConversionAnalysis.parameters(for: image.exportImage, settings: conversion, frame: key.frame)
        parametersCache = (key, parameters)
        return parameters.developed(recipe.appliedTones, color: recipe.appliedColor)
    }

    /// The measured parameters of the image shown, with its tones, only when
    /// already measured (never measures on the main actor: the display's
    /// task does); nil otherwise or without a conversion.
    var measuredDevelopedParameters: ConversionParameters? {
        _ = measuresChanged  // observed: the views follow the measures as they arrive
        guard let conversion = activeConversion else { return nil }
        let key = ParametersKey(revision: imageRevision, conversion: conversion, frame: analysisFrame)
        guard let cache = parametersCache, cache.key == key else { return nil }
        return cache.parameters.developed(recipe.appliedTones, color: recipe.appliedColor)
    }

    /// Develop › Tones › Range (lot 3b, step C): the density window printed,
    /// Density included, as the two-handle slider shows it; nil until the
    /// image is converted and measured.
    public var densityWindowShown: DensityWindow? { measuredDevelopedParameters?.densityWindow }

    /// What the two handles reach (step C): Auto's window widened on each
    /// side by its width (at least 0.5 D), to the tenth, and always the
    /// window shown; nil until measured. Fixed for an image, so that the
    /// slider does not move under the pointer.
    public var densityRangeBounds: ClosedRange<Double>? {
        guard let developed = measuredDevelopedParameters, let shown = developed.densityWindow,
              let conversion = activeConversion else { return nil }
        let key = ParametersKey(revision: imageRevision, conversion: conversion, frame: analysisFrame)
        guard let auto = parametersCache.flatMap({ $0.key == key ? $0.parameters.densityWindow : nil }) else { return nil }
        let margin = max(auto.width, 0.5)
        let limits = DensityWindow.limits
        let low = max(min((auto.low - margin) * 10, shown.low * 10).rounded(.down) / 10, limits.lowerBound)
        let high = min(max((auto.high + margin) * 10, shown.high * 10).rounded(.up) / 10, limits.upperBound)
        return low...high
    }

    /// The shares of the analysis area clipped to black and to white by the
    /// window shown (soft ends included); nil until measured.
    /// Since lot 3c, the rendering's shares (`renderClipping`), as the histogram
    /// shows them: the range, the soft ends, the tones and the colour.
    public var densityClipping: (black: Double, white: Double)? {
        guard measuredDevelopedParameters != nil, let shares = renderClipping else { return nil }
        return (shares.black, shares.white)
    }

    /// The two-handle slider moved: the window `shown` (Density included)
    /// kept in the recipe without Density's move. Undone as `setTones`.
    public func setDensityWindow(shown: DensityWindow, actionName: String? = nil) {
        guard let conversion = activeConversion else { return }
        let key = ParametersKey(revision: imageRevision, conversion: conversion, frame: analysisFrame)
        guard let cache = parametersCache, cache.key == key else { return }
        var tones = recipe.appliedTones
        tones.window = cache.parameters.storedWindow(displayed: shown, density: tones.density)
        setTones(tones, actionName: actionName)
    }

    /// Makes `displayImage` again when the image, its conversion, the
    /// analysis frame or the pyramid level needed by the zoom changed.
    func refreshDisplay() {
        guard !showingPlaceholder, let image = currentImage else { return }
        let revision = imageRevision
        let conversion = activeConversion
        let frame = conversion == nil ? nil : analysisFrame
        let scale = viewport.magnification * displayScale
        let pyramid = pyramidCache?.revision == revision ? pyramidCache?.pyramid : nil
        let level = conversion == nil ? 0 : (pyramid?.levelIndex(forScale: scale) ?? -1)
        let tones = conversion == nil ? ToneSettings.neutral : recipe.appliedTones
        let color = conversion == nil ? ColorSettings.neutral : recipe.appliedColor
        let key = DisplayKey(revision: revision, conversion: conversion, tones: tones, color: color, frame: frame,
                             level: level)
        guard key != displayedKey else { return }
        displayedKey = key
        renderTask?.cancel()
        let cached: ConversionParameters? = conversion.flatMap { conversion in
            parametersCache.flatMap { cache in
                cache.key == ParametersKey(revision: revision, conversion: conversion, frame: frame) ? cache.parameters : nil
            }
        }
        renderTask = Task {
            // Moves of a frame or of the zoom come in bursts: only where they rest is rendered.
            if conversion != nil, cached == nil || pyramid == nil { try? await Task.sleep(for: .milliseconds(30)) }
            guard !Task.isCancelled else { return }
            let engine = renderEngine
            let rendered = await Task.detached(priority: .userInitiated) { () -> DisplayRender in
                guard let conversion else {
                    return DisplayRender(image: DisplayImage.make(from: image).map(SendableImage.init),
                                         factor: (1, 1), pyramid: nil, parameters: nil, level: 0)
                }
                let full = image.exportImage
                let parameters = cached ?? ConversionAnalysis.parameters(for: full, settings: conversion, frame: frame)
                let levels = pyramid ?? ImagePyramid(full)
                let index = levels.levelIndex(forScale: scale)
                let level = levels.levels[index]
                let converted = Conversion.render(level, parameters: parameters.developed(tones, color: color), engine: engine)
                let factor = (Double(full.width) / Double(level.width), Double(full.height) / Double(level.height))
                return DisplayRender(image: DisplayImage.make(from: converted).map(SendableImage.init), factor: factor,
                                     pyramid: levels, parameters: parameters, level: index)
            }.value
            guard !Task.isCancelled, revision == self.imageRevision else { return }
            if let levels = rendered.pyramid {
                self.pyramidCache = (revision, levels)
                self.refreshNavigatorImage(levels, revision: revision, full: (image.width, image.height))
            }
            if let conversion, let parameters = rendered.parameters {
                self.parametersCache = (ParametersKey(revision: revision, conversion: conversion, frame: frame), parameters)
            }
            self.displayedKey?.level = rendered.level
            self.resolvedBase = conversion?.filmType.isNegative == true && conversion?.activeFlexColorLevels == nil
                ? rendered.parameters?.base : nil
            self.displayImage = rendered.image?.image
            self.displayFactor = rendered.factor
            // After the display: the histogram never delays the image.
            self.refreshRenderMeasures()
            self.refreshBefore()  // the zoom may need another level of the base conversion
        }
    }

    // MARK: Measures of the rendering (lot 3c, step A)

    /// The frame's pixels the rendered histogram counts, made once per image and frame.
    @ObservationIgnored private var renderSampleCache: (revision: ImageRevision, region: PixelRect?, sample: [UInt16])?
    @ObservationIgnored private(set) var renderMeasuresRunning = false
    @ObservationIgnored private var renderMeasuresPending = false

    /// Measures the rendered histogram and the clipped shares again, off the
    /// main actor. Calls during a measure are gathered into one more, with
    /// the settings as they are by then: a drag never queues measures.
    func refreshRenderMeasures() {
        renderMeasuresPending = true
        guard !renderMeasuresRunning else { return }
        renderMeasuresRunning = true
        Task {
            while self.renderMeasuresPending {
                self.renderMeasuresPending = false
                await self.measureRendering()
            }
            self.renderMeasuresRunning = false
        }
    }

    private func measureRendering() async {
        guard let image = currentImage else {
            renderedHistogram = .empty
            renderClipping = nil
            renderSampleCache = nil
            renderMeasuredKey = nil
            return
        }
        let revision = imageRevision
        let region = histogramRegion
        // Converted but not measured yet: the display's task measures, then calls again.
        // Another image meanwhile: the previous one's measures go at once.
        let parameters = measuredDevelopedParameters
        if activeConversion != nil, parameters == nil {
            if renderSampleCache?.revision != revision {
                renderedHistogram = .empty
                renderClipping = nil
                renderMeasuredKey = nil
            }
            return
        }
        // Nothing changed since the last measure (a zoom, another pyramid level): nothing to
        // render again (2026-12-06: every display measured again, which loaded the CI's GPU).
        let key = RenderMeasuresKey(revision: revision, region: region, parameters: parameters)
        if key == renderMeasuredKey { return }
        let cached = renderSampleCache.flatMap { $0.revision == revision && $0.region == region ? $0.sample : nil }
        let engine = renderEngine
        let result = await Task.detached(priority: .userInitiated) {
            let sample = cached ?? RenderSample.extract(image.corrected, width: image.width, region: region)
            let measured = RenderMeasures.measure(sample: sample, parameters: parameters, engine: engine)
            return (sample, measured.histogram, measured.clipping)
        }.value
        guard revision == imageRevision, region == histogramRegion else {
            renderMeasuresPending = true  // the image or the frame changed meanwhile
            return
        }
        renderSampleCache = (revision, region, result.0)
        renderedHistogram = result.1
        renderClipping = result.2
        renderMeasuredKey = key
    }

    /// What the last measure of the rendering was made from.
    private struct RenderMeasuresKey: Hashable {
        var revision: ImageRevision
        var region: PixelRect?
        var parameters: ConversionParameters?
    }
    @ObservationIgnored private var renderMeasuredKey: RenderMeasuresKey?

    /// The rendering curve over the histogram (lot 3c): the tones on a
    /// neutral grey; nil without a conversion or before the measures.
    public var renderingCurve: [Double]? { measuredDevelopedParameters.flatMap { RenderingCurve.values($0) } }

    /// The histogram's info line (lot 3c): the holder, the resolution and the
    /// focus position, those known; nil when none is.
    public var scanInfoLine: ScanInfoLine? {
        let line: ScanInfoLine
        switch imageKind {
        case .file:
            line = openedScanInfo ?? ScanInfoLine()
        case .scan:
            let info = scanMasterInfo
            line = ScanInfoLine(holder: info?.holderFormat ?? selectedHolder?.format, resolution: ScanScript.resolution,
                                focusPosition: info?.focusPosition)
        case .preview:
            guard currentImage != nil else { return nil }
            line = ScanInfoLine(holder: previewDeviceInfo?.holderFormat ?? selectedHolder?.format)
        }
        return line.isEmpty ? nil : line
    }

    /// Once a preview is complete: the exposure reading and the zone overlay,
    /// off the main actor. Read-only: nothing is changed in the image.
    private func measureExposure(_ image: PreviewImage, revision: ImageRevision) {
        guard imageKind == .preview, image.isComplete, revision != measuredRevision else { return }
        measuredRevision = revision
        exposureTask?.cancel()
        exposureTask = Task {
            let result = await Task.detached(priority: .userInitiated) {
                (ExposureMeter.measure(raw: image.raw),
                 Self.zoneImage(ExposureMeter.zoneMask(raw: image.raw), width: image.width, height: image.height)
                    .map(SendableImage.init))
            }.value
            guard !Task.isCancelled else { return }
            self.exposure = result.0
            self.exposureZones = result.1?.image
            self.exposureZonesSize = (image.width, image.height)
        }
    }

    /// RGBA premultiplied, 8 bits, sRGB.
    nonisolated static func zoneImage(_ mask: [UInt8], width: Int, height: Int) -> CGImage? {
        guard width > 0, height > 0, mask.count == width * height * 4,
              let provider = CGDataProvider(data: Data(mask) as CFData),
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                       space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }

    /// The crop the histogram counts: none below 2 × 2 pixels (a click with the
    /// crop tool draws a 1 × 1 rectangle, which would leave a one-pixel histogram).
    var histogramRegion: PixelRect? { Self.histogramRegion(of: cropRect) }

    static func histogramRegion(of crop: PixelRect?) -> PixelRect? {
        guard let crop, crop.width >= 2, crop.height >= 2 else { return nil }
        return crop
    }

    /// The histogram of the crop (or of the whole image without one), after the
    /// crop changed; the display image does not change.
    private func refreshHistogram() {
        histogramTask?.cancel()
        lastHistogramRegion = histogramRegion
        guard let image = currentImage else {
            histogram = .empty
            return
        }
        let region = histogramRegion
        histogramTask = Task {
            // While the crop is being dragged, only the position it rests at is counted:
            // each mouse move cancels the previous task during this pause.
            try? await Task.sleep(for: .milliseconds(50))
            guard !Task.isCancelled else { return }
            let histogram = await Task.detached(priority: .userInitiated) {
                Histogram(samples: image.corrected, width: image.width, region: region)
            }.value
            guard !Task.isCancelled, region == self.histogramRegion else { return }
            self.histogram = histogram
        }
    }

    /// Waits for the latest `refreshImage` / histogram work (tests).
    public func waitForRendering() async {
        await renderTask?.value
        await exposureTask?.value
        await histogramTask?.value
    }

    private func saveExportSettings() {
        if let data = try? JSONEncoder().encode(exportSettings) {
            defaults.set(data, forKey: Keys.exportSettings)
        }
    }
}

/// CGImage is immutable and thread-safe; it is not marked Sendable.
private struct SendableImage: @unchecked Sendable {
    let image: CGImage
}

/// What a display render brings back to the main actor.
private struct DisplayRender: Sendable {
    var image: SendableImage?
    var factor: (x: Double, y: Double)
    var pyramid: ImagePyramid?
    var parameters: ConversionParameters?
    var level: Int
}
