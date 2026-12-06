// SPDX-License-Identifier: MIT
import AppKit
import QuartzCore
import X1ScanCore

/// The document view of the image area. Its frame is the viewport's document
/// size (image height × pixel aspect ratio); the scroll view magnifies it.
///
/// The image is the contents of a layer. Core Animation colour-matches it
/// from its colour space (linear sRGB, provisional) to the display's profile.
///
/// Lot 1: the frame is the *displayed* document (turned and mirrored). The
/// image layers sit in a source layer whose transform turns them; the
/// overlays (crop) are drawn in display coordinates.
@MainActor
final class ImageCanvasView: NSView {
    private let model: AppModel
    /// Holds the image in source document coordinates; turned by its transform.
    private let sourceLayer = CALayer()
    private let pendingLayer = CALayer()
    private let imageLayer = CALayer()
    /// Before / after (lot 3c, step D): the before over the rendering, whole
    /// while B is held, masked to the left of the separator in Split mode.
    private let beforeLayer = CALayer()
    private let beforeMask = CAShapeLayer()
    /// The Split mode's separator, in display coordinates: a white line on a dark edge, a handle.
    private let separatorEdgeLayer = CAShapeLayer()
    private let separatorLayer = CAShapeLayer()
    /// A drag of the separator under way.
    private var separatorDrag = false
    /// Clipped and near-noise pixels of the preview (lot 1), over the image, turned with it.
    private let zonesLayer = CALayer()
    private let cropLayer = CAShapeLayer()
    /// The grid (lot 1), in display coordinates; never part of an export.
    /// One line of one screen point; green by default (distinct from the crop
    /// frame and the rule, in the accent colour, and the exposure zones, red
    /// and violet),
    /// colour and opacity chosen by the user.
    private let gridLayer = CAShapeLayer()
    /// Crop mode (lot 1): the image outside the frame darkened, the frame's handles.
    private let shadeLayer = CAShapeLayer()
    private let handlesLayer = CAShapeLayer()
    /// The straightening rule and its label.
    private let rulerLayer = CAShapeLayer()
    private let rulerEdgeLayer = CAShapeLayer()
    private let rulerLabel = CATextLayer()
    /// The frozen points of the densitometer (lot 3c, step B): a white ring
    /// on a dark edge, and its number, at the screen size whatever the zoom.
    private let pointsEdgeLayer = CAShapeLayer()
    private let pointsLayer = CAShapeLayer()
    private let pointLabels: [CATextLayer] = (0..<MeasurePoint.maximumCount).map { _ in CATextLayer() }
    private var observers: [Observing] = []
    private var trackingArea: NSTrackingArea?
    private var dragStart: (point: NSPoint, origin: NSPoint)?
    private var cropDrag: CropDrag?
    /// The tool a drag started with: it keeps it to the release, even if Space is
    /// pressed or released meanwhile (session of 2026-11-25: Space during the rule's
    /// line removed it).
    private var drag: (tool: Tool, selected: Tool)?
    /// The tool the mouse acts with: the drag's, unless another tool was chosen meanwhile.
    private var actingTool: Tool {
        if let drag, drag.selected == model.tools.selected { return drag.tool }
        return model.tools.effective
    }
    private var appliedTool: Tool?

    /// What a drag with the crop tool does.
    private enum CropDrag {
        /// A new frame from this point.
        case draw(from: CGPoint)
        /// The frame moved, from where the drag started.
        case move(from: CGPoint, frame: CGRect)
        /// A corner handle dragged; the opposite one stays, and the frame
        /// stays on the side of it given by `direction` (it never flips over).
        /// A new frame (`draw`) takes instead the side the pointer is on.
        case resize(fixed: CGPoint, direction: CGVector)
    }

    init(model: AppModel) {
        self.model = model
        super.init(frame: .zero)
        wantsLayer = true
        layerContentsRedrawPolicy = .never
        pendingLayer.backgroundColor = NSColor.black.withAlphaComponent(0.18).cgColor
        imageLayer.contentsGravity = .resize
        imageLayer.magnificationFilter = .nearest  // pixels stay visible when zoomed in
        imageLayer.minificationFilter = .trilinear
        cropLayer.fillColor = nil
        cropLayer.strokeColor = NSColor.controlAccentColor.cgColor
        cropLayer.lineWidth = 1.5
        cropLayer.lineDashPattern = [6, 4]
        gridLayer.fillColor = nil
        shadeLayer.fillColor = NSColor.black.withAlphaComponent(0.5).cgColor
        shadeLayer.fillRule = .evenOdd
        handlesLayer.fillColor = NSColor.white.cgColor
        handlesLayer.strokeColor = NSColor.black.withAlphaComponent(0.6).cgColor
        rulerEdgeLayer.strokeColor = NSColor.black.withAlphaComponent(0.6).cgColor
        rulerEdgeLayer.fillColor = nil
        rulerLayer.fillColor = nil  // a line: nothing to fill
        // White text: legible on the dark background whatever the image under it.
        rulerLabel.foregroundColor = NSColor.white.cgColor
        rulerLabel.backgroundColor = NSColor.black.withAlphaComponent(0.6).cgColor
        rulerLabel.cornerRadius = 3
        rulerLabel.alignmentMode = .center
        rulerLabel.font = NSFont.systemFont(ofSize: 12, weight: .semibold)
        pointsEdgeLayer.fillColor = nil
        pointsEdgeLayer.strokeColor = NSColor.black.withAlphaComponent(0.6).cgColor
        pointsLayer.fillColor = nil
        pointsLayer.strokeColor = NSColor.white.cgColor
        for label in pointLabels {
            label.foregroundColor = NSColor.white.cgColor
            label.backgroundColor = NSColor.black.withAlphaComponent(0.6).cgColor
            label.cornerRadius = 3
            label.alignmentMode = .center
            label.font = NSFont.systemFont(ofSize: 11, weight: .semibold)
        }
        sourceLayer.anchorPoint = .zero
        sourceLayer.addSublayer(pendingLayer)
        sourceLayer.addSublayer(imageLayer)
        beforeLayer.contentsGravity = .resize
        beforeLayer.magnificationFilter = .nearest
        beforeLayer.minificationFilter = .trilinear
        beforeLayer.mask = beforeMask
        sourceLayer.addSublayer(beforeLayer)
        separatorEdgeLayer.strokeColor = NSColor.black.withAlphaComponent(0.6).cgColor
        separatorEdgeLayer.fillColor = NSColor.black.withAlphaComponent(0.6).cgColor
        separatorLayer.strokeColor = NSColor.white.cgColor
        separatorLayer.fillColor = NSColor.white.cgColor
        zonesLayer.contentsGravity = .resize
        zonesLayer.magnificationFilter = .nearest
        zonesLayer.opacity = 0.75
        sourceLayer.addSublayer(zonesLayer)
        for sublayer in [sourceLayer, pendingLayer, imageLayer, zonesLayer, cropLayer, gridLayer,
                         shadeLayer, handlesLayer, rulerEdgeLayer, rulerLayer, rulerLabel,
                         pointsEdgeLayer, pointsLayer, beforeLayer, beforeMask, separatorEdgeLayer,
                         separatorLayer] + pointLabels {
            sublayer.actions = ["contents": NSNull(), "bounds": NSNull(), "position": NSNull(), "path": NSNull(),
                                "transform": NSNull(), "lineWidth": NSNull(), "hidden": NSNull(),
                                "string": NSNull(), "fontSize": NSNull(), "frame": NSNull()]
        }
        observers.append(Observing { [weak self] in self?.updateLayers() })
        observers.append(Observing { [weak self] in self?.updateCursor() })
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override var wantsUpdateLayer: Bool { true }

    override func makeBackingLayer() -> CALayer {
        let layer = CALayer()
        layer.addSublayer(sourceLayer)
        layer.addSublayer(shadeLayer)
        layer.addSublayer(gridLayer)
        layer.addSublayer(cropLayer)
        layer.addSublayer(handlesLayer)
        layer.addSublayer(rulerEdgeLayer)
        layer.addSublayer(rulerLayer)
        layer.addSublayer(rulerLabel)
        layer.addSublayer(separatorEdgeLayer)
        layer.addSublayer(separatorLayer)
        layer.addSublayer(pointsEdgeLayer)
        layer.addSublayer(pointsLayer)
        for label in pointLabels { layer.addSublayer(label) }
        return layer
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        updateLayers()
    }

    // MARK: Layers

    private func updateLayers() {
        let viewport = model.viewport
        let image = model.displayImage
        let pixelAspect = viewport.pixelAspectRatio
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let sourceSize = viewport.sourceDocumentSize
        sourceLayer.bounds = CGRect(origin: .zero, size: sourceSize)
        sourceLayer.position = .zero
        sourceLayer.setAffineTransform(viewport.displayTransform)
        pendingLayer.frame = CGRect(origin: .zero, size: sourceSize)
        pendingLayer.isHidden = image == nil && model.currentImage == nil
        imageLayer.contents = image
        if let image {
            // Only the rows received so far, stretched by the aspect ratio; a
            // reduced level of the pyramid (lot 3a) covers the same source pixels.
            let factor = model.displayFactor
            imageLayer.frame = CGRect(x: 0, y: 0, width: CGFloat(Double(image.width) * factor.x),
                                      height: CGFloat(Double(image.height) * factor.y) * pixelAspect)
        }
        model.displayScale = Double(window?.backingScaleFactor ?? 2)
        updateZones(viewport)
        updateGrid(viewport)
        updateCrop(viewport)
        updateRuler(viewport)
        updateMeasurePoints(viewport)
        updateBefore(viewport)
        CATransaction.commit()
    }

    /// One screen point, in document coordinates.
    private func screenPoint(_ viewport: Viewport) -> CGFloat { 1 / max(viewport.magnification, 0.01) }

    /// The frame: dashed outside crop mode; in crop mode solid, with handles, the rest darkened.
    private func updateCrop(_ viewport: Viewport) {
        // On a scan the frame cannot be edited (frameAppliesToImage): no handles.
        let editing = model.tools.showsCropOptions && model.currentImage != nil && model.frameAppliesToImage
        guard let frame = model.cropFrameInDocument, model.currentImage != nil else {
            cropLayer.isHidden = true
            shadeLayer.isHidden = true
            handlesLayer.isHidden = true
            return
        }
        let point = screenPoint(viewport)
        cropLayer.path = CGPath(rect: frame, transform: nil)
        cropLayer.isHidden = false
        if editing {
            cropLayer.strokeColor = NSColor.white.cgColor
            cropLayer.lineWidth = point
            cropLayer.lineDashPattern = nil
            let shade = CGMutablePath()
            shade.addRect(bounds.insetBy(dx: -bounds.width, dy: -bounds.height))
            shade.addRect(frame)
            shadeLayer.path = shade
            shadeLayer.isHidden = false
            let side = 8 * point
            let handles = CGMutablePath()
            for corner in corners(of: frame) {
                handles.addRect(CGRect(x: corner.x - side / 2, y: corner.y - side / 2, width: side, height: side))
            }
            handlesLayer.path = handles
            handlesLayer.lineWidth = point
            handlesLayer.isHidden = false
        } else {
            cropLayer.strokeColor = NSColor.controlAccentColor.cgColor
            cropLayer.lineWidth = 1.5 * point
            cropLayer.lineDashPattern = [NSNumber(value: 6 * point), NSNumber(value: 4 * point)]
            shadeLayer.isHidden = true
            handlesLayer.isHidden = true
        }
    }

    private func corners(of rect: CGRect) -> [CGPoint] {
        [CGPoint(x: rect.minX, y: rect.minY), CGPoint(x: rect.maxX, y: rect.minY),
         CGPoint(x: rect.minX, y: rect.maxY), CGPoint(x: rect.maxX, y: rect.maxY)]
    }

    /// The rule: a dashed line in the crop frame's colour and its result ("−1.3° · horizontal") next to its end.
    private func updateRuler(_ viewport: Viewport) {
        // The model's line: it goes with its tool, Esc, Reset, a turn… (`AppModel.ruleLine`).
        guard let ruler = model.ruleLine else {
            rulerLayer.isHidden = true
            rulerEdgeLayer.isHidden = true
            rulerLabel.isHidden = true
            return
        }
        let point = screenPoint(viewport)
        let path = CGMutablePath()
        path.move(to: ruler.start)
        path.addLine(to: ruler.end)
        rulerLayer.path = path
        rulerLayer.lineWidth = 2 * point
        rulerLayer.lineDashPattern = [NSNumber(value: 6 * point), NSNumber(value: 4 * point)]
        rulerLayer.isHidden = false
        // The same colour as the crop frame's line, read at each update (accent and appearance may change).
        rulerLayer.strokeColor = NSColor.controlAccentColor.cgColor
        // A dark edge under the dashes: visible on light areas and areas of the accent colour.
        rulerEdgeLayer.path = path
        rulerEdgeLayer.lineWidth = 4 * point
        rulerEdgeLayer.isHidden = false
        // While drawn: the angle the rule would give; released: the angle applied.
        let result = ruler.applied.map { (angle: $0.angle, axis: $0.axis) }
            ?? Straighten.correction(from: ruler.start, to: ruler.end).map {
                (angle: CropSettings.clampedAngle(model.recipe.crop.angle + $0.angle), axis: $0.axis)
            }
        guard let label = result.map({ Strings.straightenLabel(angle: $0.angle, axis: $0.axis) }) else {
            rulerLabel.isHidden = true
            return
        }
        // The label keeps its screen size at any zoom.
        let font = NSFont.systemFont(ofSize: 12, weight: .semibold)
        rulerLabel.string = label
        rulerLabel.fontSize = 12 * point
        rulerLabel.contentsScale = (window?.backingScaleFactor ?? 2) * viewport.magnification
        let width = (label as NSString).size(withAttributes: [.font: font]).width + 12
        rulerLabel.frame = CGRect(x: ruler.end.x + 8 * point, y: ruler.end.y - 10 * point,
                                  width: width * point, height: 18 * point)
        rulerLabel.isHidden = false
    }

    /// The scroll view showed another part of the image: the Split mode's
    /// separator stays at its place in the view (lot 3c, step D).
    func visibleAreaChanged() {
        guard model.compareMode == .split else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        updateBefore(model.viewport)
        CATransaction.commit()
    }

    /// The separator's x, in document coordinates: its share of the part shown.
    private var separatorX: CGFloat? {
        guard model.compareMode == .split, model.currentImage != nil, let visible = enclosingScrollView?.documentVisibleRect else { return nil }
        return visible.minX + CGFloat(model.compareSplit) * visible.width
    }

    /// The before: whole while B is held (Simple), left of the separator
    /// (Split), not here Side by Side (its own pane).
    private func updateBefore(_ viewport: Viewport) {
        let image = model.beforeImage
        let whole = model.compareMode == .simple && model.showingBefore
        let split = separatorX
        let shown = image != nil && model.currentImage != nil && (whole || split != nil)
        beforeLayer.isHidden = !shown
        imageLayer.isHidden = shown && whole
        separatorLayer.isHidden = split == nil
        separatorEdgeLayer.isHidden = split == nil
        if shown, let image {
            beforeLayer.contents = image
            let factor = model.beforeFactor
            let width: CGFloat = CGFloat(Double(image.width) * factor.x)
            let height: CGFloat = CGFloat(Double(image.height) * factor.y * viewport.pixelAspectRatio)
            beforeLayer.frame = CGRect(x: 0, y: 0, width: width, height: height)
            beforeMask.frame = beforeLayer.bounds
            if let split, let visible = enclosingScrollView?.documentVisibleRect {
                // Left of the separator, in display coordinates, brought back to the source layer's.
                let far = max(viewport.documentSize.width, viewport.documentSize.height) * 4
                let left = CGRect(x: visible.minX - far, y: visible.minY - far, width: split - visible.minX + far,
                                  height: visible.height + 2 * far)
                let inverse = viewport.displayTransform.inverted()
                let path = CGMutablePath()
                path.addLines(between: [CGPoint(x: left.minX, y: left.minY), CGPoint(x: left.maxX, y: left.minY),
                                        CGPoint(x: left.maxX, y: left.maxY), CGPoint(x: left.minX, y: left.maxY)]
                    .map { $0.applying(inverse) })
                path.closeSubpath()
                beforeMask.path = path
            } else {
                beforeMask.path = CGPath(rect: CGRect(x: -1e6, y: -1e6, width: 2e6, height: 2e6), transform: nil)
            }
        }
        guard let split, let visible = enclosingScrollView?.documentVisibleRect else { return }
        let point = screenPoint(viewport)
        let line = CGMutablePath()
        line.move(to: CGPoint(x: split, y: visible.minY))
        line.addLine(to: CGPoint(x: split, y: visible.maxY))
        // A round handle in the middle, to show it can be dragged.
        let radius = 7 * point
        let handle = CGPath(ellipseIn: CGRect(x: split - radius, y: visible.midY - radius, width: 2 * radius, height: 2 * radius),
                            transform: nil)
        let edge = CGMutablePath()
        edge.addPath(line)
        edge.addPath(handle)
        separatorEdgeLayer.path = edge
        separatorEdgeLayer.lineWidth = 4 * point
        separatorLayer.path = edge
        separatorLayer.lineWidth = 1.5 * point
    }

    /// The pointer is on the separator (within 6 screen points).
    private func onSeparator(_ point: CGPoint) -> Bool {
        guard let x = separatorX else { return false }
        return abs(point.x - x) <= 6 * screenPoint(model.viewport)
    }

    /// The frozen points: a ring around each pixel and its number above right.
    private func updateMeasurePoints(_ viewport: Viewport) {
        let points = model.currentImage == nil ? [] : model.measurePoints
        let point = screenPoint(viewport)
        let rings = CGMutablePath()
        let radius = 6 * point
        let font = NSFont.systemFont(ofSize: 11, weight: .semibold)
        for (index, label) in pointLabels.enumerated() {
            guard index < points.count else {
                label.isHidden = true
                continue
            }
            let pixel = points[index].pixel
            let cell = viewport.documentRect(forPixelRect: PixelRect(x: pixel.x, y: pixel.y, width: 1, height: 1))
            let center = CGPoint(x: cell.midX, y: cell.midY)
            rings.addEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius))
            let text = "\(points[index].number)"
            let width = (text as NSString).size(withAttributes: [.font: font]).width + 8
            label.string = text
            label.fontSize = 11 * point
            label.contentsScale = (window?.backingScaleFactor ?? 2) * viewport.magnification
            label.frame = CGRect(x: center.x + radius, y: center.y - radius - 14 * point, width: width * point, height: 15 * point)
            label.isHidden = false
        }
        pointsLayer.path = rings
        pointsLayer.lineWidth = 1.5 * point
        pointsEdgeLayer.path = rings
        pointsEdgeLayer.lineWidth = 3.5 * point
        pointsLayer.isHidden = points.isEmpty
        pointsEdgeLayer.isHidden = points.isEmpty
    }

    /// The zone overlay: only on the preview it was measured on.
    private func updateZones(_ viewport: Viewport) {
        let size = model.exposureZonesSize
        guard model.showsExposureZones, model.imageKind == .preview, let zones = model.exposureZones,
              let size, size.width == viewport.imageWidth, size.height == viewport.imageHeight else {
            zonesLayer.isHidden = true
            zonesLayer.contents = nil
            return
        }
        zonesLayer.contents = zones
        zonesLayer.frame = CGRect(origin: .zero, size: viewport.sourceDocumentSize)
        zonesLayer.isHidden = false
    }

    /// The grid over the whole image shown, one screen point wide at any zoom;
    /// while cropping, the crop grid inside the frame instead.
    private func updateGrid(_ viewport: Viewport) {
        let grid = model.grid
        var area = CGRect(origin: .zero, size: viewport.documentSize)
        var kind: GridKind? = grid.isVisible ? grid.kind : nil
        if model.tools.showsCropOptions {
            area = model.cropFrameInDocument ?? area
            kind = model.cropGridKind
        }
        guard let kind, model.currentImage != nil, area.width > 0 else {
            gridLayer.isHidden = true
            return
        }
        let path = CGMutablePath()
        for (start, end) in GridSettings.lines(kind, in: area, fineDivisions: grid.fineDivisions) {
            path.move(to: start)
            path.addLine(to: end)
        }
        gridLayer.path = path
        // One screen point at any zoom: thin, and never lost between two device pixels.
        gridLayer.lineWidth = screenPoint(viewport)
        // Set here so that it follows the appearance (light or dark) and the settings.
        let color: NSColor = switch grid.color {
        case .green: .systemGreen
        case .pink: .systemPink
        case .white: .white
        case .black: .black
        }
        gridLayer.strokeColor = color.withAlphaComponent(grid.opacity).cgColor
        gridLayer.isHidden = false
    }

    // MARK: Cursor and tracking

    private func updateCursor() {
        let tool = actingTool
        guard tool != appliedTool else { return }
        appliedTool = tool
        window?.invalidateCursorRects(for: self)
    }

    private var toolCursor: NSCursor {
        switch actingTool {
        // ⌥ with the hand freezes a point (lot 3c): the crosshair says so.
        case .hand: dragStart != nil ? .closedHand : NSEvent.modifierFlags.contains(.option) ? .crosshair : .openHand
        case .zoom: NSEvent.modifierFlags.contains(.option) ? .zoomOut : .zoomIn
        case .crop, .straighten: .crosshair
        case .basePipette: Self.basePipetteCursor  // user's tests of 2026-11-29: a pipette
        case .greyPipette: Self.greyPipetteCursor  // user's tests of 2026-12-04: told apart from the base's
        }
    }

    /// The base pipette's cursor: the empty eyedropper.
    static let basePipetteCursor = pipetteCursor(.basePipette, swatch: false)
    /// The grey pipette's cursor: the full eyedropper and a small grey square
    /// above its bulb (user's tests of 2026-12-04: the two pipettes told apart).
    static let greyPipetteCursor = pipetteCursor(.greyPipette, swatch: true)

    /// A pipette's cursor: its symbol, black with a white outline so that it
    /// shows on any image; its tip (bottom left) is the hot spot.
    static func pipetteCursor(_ icon: AppIcon, swatch: Bool) -> NSCursor {
        let side: CGFloat = 24
        let configuration = NSImage.SymbolConfiguration(pointSize: 15, weight: .regular)
        guard let name = icon.symbolName,
              let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(configuration) else { return .crosshair }
        func tinted(_ color: NSColor) -> NSImage {
            NSImage(size: symbol.size, flipped: false) { rect in
                symbol.draw(in: rect)
                color.set()
                rect.fill(using: .sourceAtop)
                return true
            }
        }
        let white = tinted(.white), black = tinted(.black)
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { _ in
            let origin = NSPoint(x: 2, y: 2)
            for dx in [-1.0, 0, 1] { for dy in [-1.0, 0, 1] where dx != 0 || dy != 0 {
                white.draw(at: NSPoint(x: origin.x + dx, y: origin.y + dy), from: .zero, operation: .sourceOver, fraction: 1)
            } }
            black.draw(at: origin, from: .zero, operation: .sourceOver, fraction: 1)
            if swatch {
                // A mid grey square, outlined black then white, in the top right corner.
                let square = NSRect(x: side - 9, y: side - 9, width: 7, height: 7)
                NSColor.white.setFill()
                square.insetBy(dx: -2, dy: -2).fill()
                NSColor.black.setFill()
                square.insetBy(dx: -1, dy: -1).fill()
                NSColor(white: 0.5, alpha: 1).setFill()
                square.fill()
            }
            return true
        }
        // The tip of the symbol is at its bottom left; the hot spot counts from the top left.
        return NSCursor(image: image, hotSpot: NSPoint(x: 3, y: side - 3))
    }

    override func resetCursorRects() {
        addCursorRect(visibleRect, cursor: toolCursor)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea { removeTrackingArea(trackingArea) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow,
                                                         .inVisibleRect], owner: self)
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseMoved(with event: NSEvent) {
        // Over the navigator (lot 3c): its own cursor, no value under the pointer.
        if let hit = window?.contentView?.hitTest(event.locationInWindow), !hit.isDescendant(of: self),
           !(hit is NSScroller), hit !== enclosingScrollView, hit !== enclosingScrollView?.contentView {
            model.pointer = nil
            pointerLocation?.location = nil
            NSCursor.arrow.set()
            return
        }
        model.pointer = pixel(for: event)
        updatePointerLocation(event)
        if onSeparator(convert(event.locationInWindow, from: nil)) {
            NSCursor.resizeLeftRight.set()
        } else if dragStart == nil {
            toolCursor.set()  // whatever views lie over the image
        }
    }

    override func mouseExited(with event: NSEvent) {
        model.pointer = nil
        pointerLocation?.location = nil
    }

    /// The loupe's anchor (lot 3a): the pointer in the image area, top left origin.
    var pointerLocation: CanvasPointer?

    private func updatePointerLocation(_ event: NSEvent) {
        guard let pointerLocation, let scrollView = enclosingScrollView else { return }
        let point = scrollView.convert(event.locationInWindow, from: nil)
        pointerLocation.location = CGPoint(x: point.x, y: scrollView.isFlipped ? point.y : scrollView.bounds.height - point.y)
    }

    private func pixel(for event: NSEvent) -> PixelCoordinate? {
        model.viewport.pixel(atDocumentPoint: convert(event.locationInWindow, from: nil))
    }

    // MARK: Accessibility

    // VoiceOver reaches the image and its actions (lot 3c): an image, its value the comparison mode.
    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .image }
    override func accessibilityLabel() -> String? { Strings.canvasLabel }
    override func accessibilityValue() -> Any? {
        model.compareMode == .simple ? nil : Strings.compareModeName(model.compareMode)
    }

    override func accessibilityCustomActions() -> [NSAccessibilityCustomAction]? {
        // Before / after (lot 3c, step D): Y, and the separator's drag, as named actions.
        var compare = [NSAccessibilityCustomAction(name: Strings.cycleCompareAction) { [weak self] in
            guard let self else { return false }
            self.model.cycleCompareMode()
            announceCompareMode(self.model.compareMode)
            return true
        }]
        if model.compareMode == .split {
            for (name, step) in [(Strings.separatorLeft, -0.1), (Strings.separatorRight, 0.1)] {
                compare.append(NSAccessibilityCustomAction(name: name) { [weak self] in
                    guard let self else { return false }
                    self.model.compareSplit = CompareSplit.clamped(self.model.compareSplit + step)
                    return true
                })
            }
        }
        return (toolAccessibilityActions() ?? []) + compare
    }

    /// The tools' clicks as named actions: the base pipette's (lot 3a) measures under the pointer.
    private func toolAccessibilityActions() -> [NSAccessibilityCustomAction]? {
        if model.tools.selected == .hand {
            // Lot 3c, step B: the ⌥-click of the hand, and Clear, as named actions.
            var actions = [NSAccessibilityCustomAction(name: Strings.freezePointAction) { [weak self] in
                guard let self, let pixel = self.model.pointer else { return false }
                return self.model.toggleMeasurePoint(at: pixel)
            }]
            if !model.measurePoints.isEmpty {
                actions.append(NSAccessibilityCustomAction(name: Strings.clearPointsAction) { [weak self] in
                    self?.model.clearMeasurePoints()
                    return true
                })
            }
            return actions
        }
        guard model.tools.selected.isPipette else { return nil }
        let grey = model.tools.selected == .greyPipette
        return [
            NSAccessibilityCustomAction(name: grey ? Strings.measureNeutralAction : Strings.measureBaseAction) { [weak self] in
                guard let self, let pixel = self.model.pointer else { return false }
                return grey ? self.model.measureNeutral(at: pixel) : self.model.measureBase(at: pixel)
            },
            // Return and Esc reach the canvas only with the focus: the same as actions.
            NSAccessibilityCustomAction(name: Strings.finishPipetteAction) { [weak self] in
                self?.model.finishPipette()
                return true
            },
            NSAccessibilityCustomAction(name: Strings.cancelPipetteAction) { [weak self] in
                self?.model.escape()
                return true
            },
        ]
    }

    // MARK: Mouse

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        let point = convert(event.locationInWindow, from: nil)
        if onSeparator(point) {
            // Split mode (lot 3c, step D): the separator is dragged, whatever the tool.
            separatorDrag = true
            return
        }
        drag = (model.tools.effective, model.tools.selected)
        switch model.tools.effective {
        case .hand:
            if event.modifierFlags.contains(.option) {
                // Lot 3c, step B: ⌥-click freezes a point of the densitometer, or removes the one there.
                if let pixel = pixel(for: event), model.toggleMeasurePoint(at: pixel) { return }
                NSSound.beep()
                return
            }
            guard let clip = enclosingScrollView?.contentView else { return }
            dragStart = (event.locationInWindow, clip.bounds.origin)
            NSCursor.closedHand.set()
        case .zoom:
            model.tools.springZoom?.used = true  // Z held then clicked: the tool before comes back on release (lot 3c)
            zoom(at: point, out: event.modifierFlags.contains(.option))
        case .crop:
            guard model.currentImage != nil else { return }
            cropDrag = cropDrag(startingAt: point)
        case .straighten:
            model.beginRule(at: point)
            // The edge scrolling runs for the whole line (lot 3c, step C), not only from
            // a drag event already in the edge zone.
            ruleDragLocation = event.locationInWindow
            if tracing {
                RuleTrace.shared.begin("rule down at \(RuleTrace.point(point)) magnification \(model.viewport.magnification) "
                    + "document \(RuleTrace.size(bounds.size)) shown \(RuleTrace.rect(enclosingScrollView?.documentVisibleRect ?? .zero)) "
                    + "image \(model.currentImage != nil) line \(model.ruleLine != nil) "
                    + "event \(event.subtype.rawValue) buttons \(NSEvent.pressedMouseButtons)")
            }
            startRuleAutoscroll()
        case .basePipette:
            // Lot 3a: the 5 × 5 area under the pointer becomes the measured base.
            if let pixel = pixel(for: event), model.measureBase(at: pixel) { return }
            NSSound.beep()
        case .greyPipette:
            // Lot 3b, step D3: the 5 × 5 area under the pointer made grey (global C/M/Y points).
            if let pixel = pixel(for: event), model.measureNeutral(at: pixel) { return }
            NSSound.beep()
        }
    }

    /// On a corner handle: resize; inside the frame: move; elsewhere: a new frame.
    private func cropDrag(startingAt point: CGPoint) -> CropDrag {
        guard let frame = model.cropFrameInDocument, model.tools.showsCropOptions else { return .draw(from: point) }
        let reach = 8 * screenPoint(model.viewport)
        let all = corners(of: frame)
        // The nearest corner within reach (on a small frame the reaches overlap).
        let distances = all.map { hypot($0.x - point.x, $0.y - point.y) }
        if let index = distances.indices.min(by: { distances[$0] < distances[$1] }), distances[index] <= reach {
            let fixed = all[3 - index]  // the diagonally opposite corner
            return .resize(fixed: fixed, direction: CGVector(dx: all[index].x - fixed.x, dy: all[index].y - fixed.y))
        }
        if frame.contains(point) { return .move(from: point, frame: frame) }
        return .draw(from: point)
    }

    /// Smallest side of a frame resized or drawn: the handles must stay apart.
    private var minimumCropSide: CGFloat { 24 * screenPoint(model.viewport) }

    override func mouseDragged(with event: NSEvent) {
        if separatorDrag {
            if let visible = enclosingScrollView?.documentVisibleRect, visible.width > 0 {
                let x = convert(event.locationInWindow, from: nil).x
                model.compareSplit = CompareSplit.clamped(Double((x - visible.minX) / visible.width))
            }
            return
        }
        model.pointer = pixel(for: event)
        switch actingTool {
        case .hand:
            guard let (start, origin) = dragStart, let scrollView = enclosingScrollView else { return }
            // Window points to document points: divide by the magnification. The document is flipped.
            let scale = scrollView.magnification
            let dx = (event.locationInWindow.x - start.x) / scale
            let dy = (event.locationInWindow.y - start.y) / scale
            scrollView.contentView.scroll(to: NSPoint(x: origin.x - dx, y: origin.y + dy))
            scrollView.reflectScrolledClipView(scrollView.contentView)
        case .crop:
            let point = convert(event.locationInWindow, from: nil)
            switch cropDrag {
            case .draw(let anchor):
                // A new frame takes the side the pointer is on. Nothing replaces the frame until the
                // pointer has gone 5 points: a click that shakes a little draws nothing.
                if hypot(point.x - anchor.x, point.y - anchor.y) >= 5 * screenPoint(model.viewport) {
                    model.resizeCropFrame(fixed: anchor, to: point,
                                          direction: CGVector(dx: point.x - anchor.x, dy: point.y - anchor.y),
                                          minimumSide: minimumCropSide)
                }
            case .move(let start, let frame):
                model.setCropFrame(documentRect: frame.offsetBy(dx: point.x - start.x, dy: point.y - start.y))
            case .resize(let fixed, let direction):
                model.resizeCropFrame(fixed: fixed, to: point, direction: direction, minimumSide: minimumCropSide)
            case nil:
                break
            }
        case .straighten:
            model.dragRule(to: convert(event.locationInWindow, from: nil))
            // Lot 3a+: near the edge of the view, the image scrolls, so that a long line can be drawn.
            ruleDragLocation = event.locationInWindow
            if tracing, let scrollView = enclosingScrollView {
                let clip = scrollView.contentView
                let pointer = clip.convert(event.locationInWindow, from: nil)
                let offset = EdgeAutoscroll.offset(pointer: pointer, visible: clip.bounds, document: bounds.size,
                                                   magnification: scrollView.magnification)
                RuleTrace.shared.log("drag pointer \(RuleTrace.point(pointer)) shown \(RuleTrace.rect(clip.bounds)) "
                    + "offset \(RuleTrace.size(offset)) timer \(ruleAutoscrollTimer != nil) buttons \(NSEvent.pressedMouseButtons)")
            }
            startRuleAutoscroll()
        case .zoom, .basePipette, .greyPipette:
            break
        }
    }

    override func mouseUp(with event: NSEvent) {
        if separatorDrag {
            separatorDrag = false
            window?.invalidateCursorRects(for: self)
            return
        }
        if tracing, actingTool == .straighten { RuleTrace.shared.log("rule up at \(RuleTrace.point(convert(event.locationInWindow, from: nil)))") }
        stopRuleAutoscroll()
        dragStart = nil
        cropDrag = nil
        // The rule turns the image: the line drawn is then horizontal (or vertical).
        if actingTool == .straighten { model.finishRule() }
        drag = nil
        updateCursor()
        window?.invalidateCursorRects(for: self)
    }

    // MARK: Rule autoscroll (lot 3a+; lot 3c, step C)

    /// The pointer of the rule's drag, in window coordinates; nil outside a drag.
    private var ruleDragLocation: NSPoint?
    private var ruleAutoscrollTimer: Timer?
    /// Consecutive ticks with no button down as the system reports it: a
    /// release lost (an alert or a sheet opening, another application) stops
    /// the scrolling after half a second, while a few missed reports do not.
    private var ruleButtonUpTicks = 0
    /// Settings › Display › the rule's diagnostic journal (`RuleTrace`).
    private var tracing: Bool { model.settings.ruleTrace }

    /// From the mouse down to the release of the rule, a timer scrolls the
    /// image while the pointer is near an edge of the image area or beyond
    /// it, also while the mouse rests (the drag sends no event then).
    /// Lot 3c, step C (user's tests of lot 3a: no scrolling at a high zoom):
    /// the timer no longer waits for a drag event inside the edge zone, no
    /// longer stops at the image's end in one direction (the other keeps
    /// scrolling); the release stops it, or 15 ticks in a row without the
    /// button reported down (a release that never reached the view), or the
    /// window losing the key status. The trackpad drag the user made reported
    /// its button down at every tick (the second journal of 2026-12-06:
    /// 3 979 lines with the button down, none up) [confirmed]; which trackpad
    /// drag mode it was is not recorded.
    private func startRuleAutoscroll() {
        guard ruleAutoscrollTimer == nil else { return }
        let timer = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.ruleAutoscrollTick() }
        }
        RunLoop.main.add(timer, forMode: .common)  // also during event tracking
        ruleAutoscrollTimer = timer
        ruleButtonUpTicks = 0
        if tracing { RuleTrace.shared.log("timer started") }
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        if newWindow == nil { stopRuleAutoscroll("view left window") }
    }

    private func stopRuleAutoscroll(_ reason: String = "release") {
        if tracing, ruleAutoscrollTimer != nil { RuleTrace.shared.log("timer stopped: \(reason)") }
        ruleAutoscrollTimer?.invalidate()
        ruleAutoscrollTimer = nil
        ruleDragLocation = nil
    }

    private func ruleAutoscrollTick() {
        let tickStart = CACurrentMediaTime()
        let buttons = NSEvent.pressedMouseButtons
        ruleButtonUpTicks = buttons & 1 == 0 ? ruleButtonUpTicks + 1 : 0
        guard let location = ruleDragLocation, drag != nil, actingTool == .straighten, ruleButtonUpTicks < 15,
              window?.isKeyWindow == true, let scrollView = enclosingScrollView else {  // Space acts after the drag
            stopRuleAutoscroll("guard: location \(ruleDragLocation != nil) drag \(drag != nil) tool \(actingTool) "
                + "button-up ticks \(ruleButtonUpTicks) key \(window?.isKeyWindow == true)")
            return
        }
        let clip = scrollView.contentView
        let pointer = clip.convert(location, from: nil)
        let offset = EdgeAutoscroll.offset(pointer: pointer, visible: clip.bounds,
                                           document: bounds.size, magnification: scrollView.magnification)
        guard offset != .zero else {  // away from the edges: wait
            if tracing { RuleTrace.shared.log("tick pointer \(RuleTrace.point(pointer)) shown \(RuleTrace.rect(clip.bounds)) offset 0 buttons \(buttons)") }
            return
        }
        let before = clip.bounds.origin
        clip.scroll(to: NSPoint(x: before.x + offset.width, y: before.y + offset.height))
        scrollView.reflectScrolledClipView(clip)
        // The user's journals of 2026-12-06 [confirmed]: before this line, the timer moved the
        // clip view's origin 12 points a tick at 200 % while the user saw a still image, with the
        // trackpad and the mouse; with it, the user saw the image scroll (one gesture of each,
        // this Mac, 200 %). Kept (user's decision of 2026-12-06, no A/B trial); that this flush is
        // what made the difference, and why, stay a [hypothesis] (hypotheses.md).
        CATransaction.flush()
        if tracing {
            // Where the layers are, for the next journal: the clip view's layer bounds, the
            // canvas's layer position and its origin in the window's content layer, the tick's cost.
            let clipLayer = clip.layer?.bounds.origin ?? .zero
            let canvasLayer = layer?.position ?? .zero
            let contentLayer = window?.contentView?.layer
            let inContent = layer.flatMap { own in contentLayer.map { own.convert(CGPoint.zero, to: $0) } } ?? .zero
            let cost = (CACurrentMediaTime() - tickStart) * 1000
            RuleTrace.shared.log("layers clip \(RuleTrace.point(clipLayer)) canvas position \(RuleTrace.point(canvasLayer)) "
                + "canvas origin in content \(RuleTrace.point(inContent)) tick \(String(format: "%.1f", cost)) ms")
        }
        if tracing {
            RuleTrace.shared.log("tick pointer \(RuleTrace.point(pointer)) shown \(RuleTrace.rect(clip.bounds)) "
                + "offset \(RuleTrace.size(offset)) origin \(RuleTrace.point(before)) → \(RuleTrace.point(clip.bounds.origin)) buttons \(buttons)")
        }
        guard clip.bounds.origin != before else { return }
        // The pointer stays still on screen: the line follows the image under it.
        let point = convert(location, from: nil)
        model.dragRule(to: point)
        model.pointer = model.viewport.pixel(atDocumentPoint: point)
    }

    /// Zoom tool: next step in or out, keeping the clicked point under the pointer.
    private func zoom(at point: NSPoint, out: Bool) {
        guard model.currentImage != nil, let scrollView = enclosingScrollView else { return }
        if out { model.zoomOut() } else { model.zoomIn() }
        scrollView.setMagnification(CGFloat(model.viewport.magnification), centeredAt: point)
    }

    // MARK: Keyboard

    /// The tool keys and X are handled by the window, wherever the focus is
    /// (`MainWindowController.windowKey(_:)`), and the space bar while the
    /// pointer is over the image (`MainWindowController.pointerKey(_:)`); the
    /// canvas handles Esc (a run, crop mode, a pipette, then the frozen points), and in crop mode the arrows and Return
    /// (`AppShortcut.canvasKeys`, the source of their tooltips too).
    override func keyDown(with event: NSEvent) {
        let cropping = model.tools.showsCropOptions
        let pipette = model.tools.selected.isPipette
        let shortcut: AppShortcut? = AppShortcut.matching(KeyPress(event),
                                                          among: AppShortcut.canvasKeys(cropping: cropping, pipette: pipette))
        switch shortcut {
        case .angle, .angleLarge:
            // ← →: the next whole degree (⇧: the next multiple of 5°).
            let step = shortcut == .angleLarge ? CropSettings.angleLargeStep : CropSettings.angleKeyStep
            model.setCropAngle(CropSettings.nudgedAngle(model.recipe.crop.angle,
                                                     by: event.keyCode == KeyShortcut.Key.rightArrowKeyCode ? step : -step))
        case .done:
            if pipette { model.finishPipette() } else { model.finishCrop() }
        case .escape:
            // Stop a preview or scan first; in crop mode, cancel its changes.
            model.escape()
        default:
            // The space bar with the pointer elsewhere: nothing, without the beep.
            if !KeyShortcut.Key.space.keyCodes.contains(event.keyCode) { super.keyDown(with: event) }
        }
    }

    override func flagsChanged(with event: NSEvent) {
        super.flagsChanged(with: event)
        if model.tools.effective == .zoom || model.tools.effective == .hand {
            window?.invalidateCursorRects(for: self)
            if dragStart == nil, model.pointer != nil { toolCursor.set() }
        }
    }
}

extension NSWindow {
    /// Gives the keyboard focus back to the image area (after Return in a
    /// field), so that Tab, the tool keys and the crop keys work again at once.
    func focusImageCanvas() {
        func canvas(in view: NSView) -> ImageCanvasView? {
            if let canvas = view as? ImageCanvasView { return canvas }
            for subview in view.subviews {
                if let canvas = canvas(in: subview) { return canvas }
            }
            return nil
        }
        if let canvas = contentView.flatMap(canvas(in:)) { makeFirstResponder(canvas) }
    }
}
