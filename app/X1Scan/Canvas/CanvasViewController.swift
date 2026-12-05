// SPDX-License-Identifier: MIT
import AppKit
import SwiftUI
import X1ScanCore

/// The image area: a magnifying scroll view holding the image, the floating
/// tool capsule on the left and the status bar at the bottom.
@MainActor
final class CanvasViewController: NSViewController {
    private let model: AppModel
    private let scrollView = NSScrollView()
    private let canvas: ImageCanvasView
    private var observers: [Observing] = []
    private var appliedDocumentSize: CGSize = .zero
    /// The pointer for the base pipette's loupe (lot 3a).
    private let pointer = CanvasPointer()
    /// The part of the document shown, for the navigator (lot 3c).
    private let visibleArea = CanvasVisibleArea()
    /// Before / after, Side by Side (lot 3c, step D): the before's pane and the layouts.
    private let beforeScrollView = NSScrollView()
    private lazy var beforeCanvas = BeforeCanvasView(model: model)
    private var single: [NSLayoutConstraint] = []
    private var sideBySide: [NSLayoutConstraint] = []
    private var swapped: [NSLayoutConstraint] = []
    private var appliedCompare: (mode: CompareMode, swapped: Bool) = (.simple, false)

    init(model: AppModel) {
        self.model = model
        canvas = ImageCanvasView(model: model)
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    override func loadView() {
        let root = NSView()
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.contentView = CenteringClipView()
        scrollView.documentView = canvas
        scrollView.hasHorizontalScroller = true
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.allowsMagnification = true
        scrollView.minMagnification = Viewport.minimumMagnification
        scrollView.maxMagnification = Viewport.maximumMagnification
        scrollView.drawsBackground = true
        root.addSubview(scrollView)

        // Discovery mode's banner (lot A): no height outside the mode.
        let banner = NSHostingView(rootView: DiscoveryBanner(model: model))
        banner.translatesAutoresizingMaskIntoConstraints = false
        banner.sizingOptions = [.intrinsicContentSize]
        root.addSubview(banner)

        // The base pipette's banner and loupe (lot 3a), over the image, never taking a click.
        canvas.pointerLocation = pointer
        let overlay = PassThroughHostingView(rootView: PipetteOverlay(model: model, pointer: pointer, area: visibleArea))
        overlay.translatesAutoresizingMaskIntoConstraints = false
        overlay.sizingOptions = []  // sized by the image area only, never by its content
        root.addSubview(overlay)

        // The navigator (lot 3c, step C), top right of the image area, over the loupe's overlay.
        let navigator = NavigatorHostingView(rootView: NavigatorView(model: model, area: visibleArea) { [weak self] origin in
            self?.scrollDocument(to: origin)
        })
        navigator.translatesAutoresizingMaskIntoConstraints = false
        navigator.sizingOptions = [.intrinsicContentSize]
        root.addSubview(navigator)

        let status = NSHostingView(rootView: StatusBarView(model: model))
        status.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(status)

        // Before / after, Side by Side (lot 3c, step D): the before's pane, its labels.
        beforeScrollView.translatesAutoresizingMaskIntoConstraints = false
        beforeScrollView.contentView = CenteringClipView()
        beforeScrollView.documentView = beforeCanvas
        beforeScrollView.hasHorizontalScroller = false
        beforeScrollView.hasVerticalScroller = false
        beforeScrollView.allowsMagnification = true
        beforeScrollView.minMagnification = Viewport.minimumMagnification
        beforeScrollView.maxMagnification = Viewport.maximumMagnification
        beforeScrollView.drawsBackground = true
        beforeScrollView.isHidden = true
        beforeCanvas.leader = scrollView
        root.addSubview(beforeScrollView)
        let beforeLabels = PassThroughHostingView(rootView: CompareLabels(model: model, beforePane: true))
        beforeLabels.translatesAutoresizingMaskIntoConstraints = false
        beforeLabels.sizingOptions = []
        root.addSubview(beforeLabels)
        let labels = PassThroughHostingView(rootView: CompareLabels(model: model, beforePane: false))
        labels.translatesAutoresizingMaskIntoConstraints = false
        labels.sizingOptions = []
        root.addSubview(labels, positioned: .below, relativeTo: navigator)

        single = [
            scrollView.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: root.trailingAnchor),
        ]
        // The before on the left (or on the right, swapped), 1 point apart, the same width.
        let gap: CGFloat = 1
        sideBySide = [
            beforeScrollView.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            scrollView.leadingAnchor.constraint(equalTo: beforeScrollView.trailingAnchor, constant: gap),
            scrollView.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            beforeScrollView.widthAnchor.constraint(equalTo: scrollView.widthAnchor),
        ]
        swapped = [
            scrollView.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            beforeScrollView.leadingAnchor.constraint(equalTo: scrollView.trailingAnchor, constant: gap),
            beforeScrollView.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            beforeScrollView.widthAnchor.constraint(equalTo: scrollView.widthAnchor),
        ]
        NSLayoutConstraint.activate(single + [
            beforeScrollView.topAnchor.constraint(equalTo: scrollView.topAnchor),
            beforeScrollView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor),
            beforeLabels.leadingAnchor.constraint(equalTo: beforeScrollView.leadingAnchor),
            beforeLabels.trailingAnchor.constraint(equalTo: beforeScrollView.trailingAnchor),
            beforeLabels.topAnchor.constraint(equalTo: beforeScrollView.topAnchor),
            beforeLabels.bottomAnchor.constraint(equalTo: beforeScrollView.bottomAnchor),
            labels.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            labels.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            labels.topAnchor.constraint(equalTo: scrollView.topAnchor),
            labels.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor),
        ])
        NSLayoutConstraint.activate([
            // Below the toolbar, so that Zoom to Fit shows the whole image.
            banner.topAnchor.constraint(equalTo: root.safeAreaLayoutGuide.topAnchor),
            banner.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            banner.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: banner.bottomAnchor),
            scrollView.bottomAnchor.constraint(equalTo: status.topAnchor),
            status.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            status.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            status.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            overlay.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            overlay.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            overlay.topAnchor.constraint(equalTo: scrollView.topAnchor),
            overlay.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor),
            navigator.topAnchor.constraint(equalTo: scrollView.topAnchor),
            // Clear of the vertical scroller, shown or overlaid and widened on hover.
            navigator.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor,
                                                constant: -NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy)),
        ])
        view = root

        NotificationCenter.default.addObserver(self, selector: #selector(liveMagnifyEnded(_:)),
                                               name: NSScrollView.didEndLiveMagnifyNotification, object: scrollView)
        // The part shown, for the navigator: scrolling, zooming and resizing move it.
        scrollView.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(visibleAreaChanged(_:)),
                                               name: NSView.boundsDidChangeNotification, object: scrollView.contentView)
        // The image area size, also when it changes without a layout pass of this view
        // (split view resizing, full screen): Fit and Fill depend on it.
        scrollView.postsFrameChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(scrollViewFrameChanged(_:)),
                                               name: NSView.frameDidChangeNotification, object: scrollView)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        observers.append(Observing { [weak self] in self?.applyViewport() })
        observers.append(Observing { [weak self] in self?.applyCompareLayout() })
        observers.append(Observing { [weak self] in
            guard let self else { return }
            let color = model.settings.canvasBackground.color
            scrollView.backgroundColor = NSColor(srgbRed: color.red, green: color.green, blue: color.blue, alpha: 1)
            beforeScrollView.backgroundColor = scrollView.backgroundColor  // the before's pane too (lot 3c)
        })
        observers.append(Observing { [weak self] in
            guard let self else { return }
            _ = model.imageRevision
            model.refreshImage()
        })
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        view.window?.makeFirstResponder(canvas)
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        reportViewSize()
    }

    @objc private func scrollViewFrameChanged(_ notification: Notification) {
        reportViewSize()
        reportVisibleArea()
    }

    @objc private func visibleAreaChanged(_ notification: Notification) { reportVisibleArea() }

    private func reportVisibleArea() {
        let rect = scrollView.documentVisibleRect
        if rect != visibleArea.rect { visibleArea.rect = rect }
        canvas.visibleAreaChanged()
        followCanvas()
    }

    /// Side by Side: the before's pane shows the same part, at the same zoom.
    private func followCanvas() {
        guard !beforeScrollView.isHidden else { return }
        if abs(beforeScrollView.magnification - scrollView.magnification) > 0.0001 {
            beforeScrollView.magnification = scrollView.magnification
        }
        let clip = beforeScrollView.contentView
        clip.scroll(to: scrollView.contentView.bounds.origin)
        beforeScrollView.reflectScrolledClipView(clip)
    }

    /// The layout of the mode: one pane, or the before's next to the canvas's.
    private func applyCompareLayout() {
        let wanted = (mode: model.compareMode, swapped: model.compareSwapped)
        guard wanted != appliedCompare else { return }
        appliedCompare = wanted
        NSLayoutConstraint.deactivate(single + sideBySide + swapped)
        let side = wanted.mode == .sideBySide
        NSLayoutConstraint.activate(side ? (wanted.swapped ? swapped : sideBySide) : single)
        beforeScrollView.isHidden = !side
        view.layoutSubtreeIfNeeded()
        followCanvas()
    }

    /// The navigator's drag: the part shown starts at `origin` (document points).
    private func scrollDocument(to origin: CGPoint) {
        let clip = scrollView.contentView
        clip.scroll(to: origin)
        scrollView.reflectScrolledClipView(clip)
    }

    private func reportViewSize() {
        let size = scrollView.contentSize
        if size != model.viewSize { model.viewSizeChanged(size) }
    }

    /// Mirrors the model's viewport in the scroll view.
    private func applyViewport() {
        let viewport = model.viewport
        let size = viewport.documentSize
        if size != appliedDocumentSize {
            appliedDocumentSize = size
            canvas.setFrameSize(size)
        }
        let target = CGFloat(viewport.magnification)
        if abs(scrollView.magnification - target) > 0.0001 {
            let visible = scrollView.documentVisibleRect
            let center = NSPoint(x: visible.midX, y: visible.midY)
            scrollView.setMagnification(target, centeredAt: center)
        }
    }

    @objc private func liveMagnifyEnded(_ notification: Notification) {
        model.magnificationChanged(Double(scrollView.magnification))
    }
}

/// Keeps the document centred when it is smaller than the visible area.
final class CenteringClipView: NSClipView {
    override func constrainBoundsRect(_ proposedBounds: NSRect) -> NSRect {
        var rect = super.constrainBoundsRect(proposedBounds)
        guard let document = documentView else { return rect }
        let frame = document.frame
        if rect.width > frame.width { rect.origin.x = (frame.width - rect.width) / 2 }
        if rect.height > frame.height { rect.origin.y = (frame.height - rect.height) / 2 }
        return rect
    }
}
