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

        NSLayoutConstraint.activate([
            scrollView.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: root.trailingAnchor),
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
        observers.append(Observing { [weak self] in
            guard let self else { return }
            let color = model.settings.canvasBackground.color
            scrollView.backgroundColor = NSColor(srgbRed: color.red, green: color.green, blue: color.blue, alpha: 1)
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
