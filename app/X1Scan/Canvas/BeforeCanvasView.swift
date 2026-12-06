// SPDX-License-Identifier: MIT
import AppKit
import QuartzCore
import SwiftUI
import X1ScanCore

/// The before of the Side by Side mode (lot 3c, step D): the document view
/// of a second scroll view next to the image area, the same size, turned
/// like the canvas, its zoom and scrolling following the canvas's (set by
/// `CanvasViewController`). It takes no tool: the tools act on the after;
/// the wheel and the pinch go to the canvas's scroll view, so that both move.
@MainActor
final class BeforeCanvasView: NSView {
    private let model: AppModel
    private let sourceLayer = CALayer()
    private let imageLayer = CALayer()
    private var observers: [Observing] = []
    /// The canvas's scroll view: the wheel and the pinch go there.
    weak var leader: NSScrollView?

    init(model: AppModel) {
        self.model = model
        super.init(frame: .zero)
        wantsLayer = true
        layerContentsRedrawPolicy = .never
        imageLayer.contentsGravity = .resize
        imageLayer.magnificationFilter = .nearest
        imageLayer.minificationFilter = .trilinear
        sourceLayer.anchorPoint = .zero
        sourceLayer.addSublayer(imageLayer)
        for sublayer in [sourceLayer, imageLayer] {
            sublayer.actions = ["contents": NSNull(), "bounds": NSNull(), "position": NSNull(), "transform": NSNull(),
                                "hidden": NSNull(), "frame": NSNull()]
        }
        observers.append(Observing { [weak self] in self?.updateLayers() })
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    override var isFlipped: Bool { true }
    override var wantsUpdateLayer: Bool { true }

    override func makeBackingLayer() -> CALayer {
        let layer = CALayer()
        layer.addSublayer(sourceLayer)
        return layer
    }

    private func updateLayers() {
        let viewport = model.viewport
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let size = viewport.documentSize
        if frame.size != size { setFrameSize(size) }
        let sourceSize = viewport.sourceDocumentSize
        sourceLayer.bounds = CGRect(origin: .zero, size: sourceSize)
        sourceLayer.position = .zero
        sourceLayer.setAffineTransform(viewport.displayTransform)
        let image = model.currentImage == nil ? nil : model.beforeImage
        imageLayer.contents = image
        imageLayer.isHidden = image == nil
        if let image {
            let factor = model.beforeFactor
            let width: CGFloat = CGFloat(Double(image.width) * factor.x)
            let height: CGFloat = CGFloat(Double(image.height) * factor.y * viewport.pixelAspectRatio)
            imageLayer.frame = CGRect(x: 0, y: 0, width: width, height: height)
        }
        CATransaction.commit()
    }

    // VoiceOver: an image named by what it shows (the label over it).
    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .image }
    override func accessibilityLabel() -> String? {
        Strings.beforeLabel(model.beforeShown, negative: model.baseConversionAvailable)
    }

    override func scrollWheel(with event: NSEvent) { leader?.scrollWheel(with: event) }
    override func magnify(with event: NSEvent) { leader?.magnify(with: event) }
}

/// VoiceOver hears the mode chosen (Y, the menus): nothing else says it.
@MainActor
func announceCompareMode(_ mode: CompareMode) {
    NSAccessibility.post(element: NSApp.mainWindow as Any, notification: .announcementRequested,
                         userInfo: [.announcement: Strings.compareModeAnnouncement(mode),
                                    .priority: NSAccessibilityPriorityLevel.high.rawValue])
}

/// The labels of before / after over an image pane (lot 3c, step D), at the
/// top left, never taking a click: what each side shows.
struct CompareLabels: View {
    @Bindable var model: AppModel
    /// The Side by Side pane of the before (true), or the canvas's (false).
    let beforePane: Bool

    var body: some View {
        GeometryReader { proxy in
            let before = Strings.beforeLabel(model.beforeShown, negative: model.baseConversionAvailable)
            // The before's label only over the before: not while it is being made.
            let ready = model.beforeImage != nil
            if model.currentImage != nil {
                switch model.compareMode {
                case .simple:
                    if model.showingBefore, !beforePane, ready { label(before) }
                case .sideBySide:
                    if !beforePane || ready { label(beforePane ? before : Strings.afterLabel) }
                case .split:
                    if !beforePane {
                        if ready { label(before) }
                        label(Strings.afterLabel)
                            .offset(x: proxy.size.width * CGFloat(model.compareSplit))
                    }
                }
            }
        }
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(.black.opacity(0.6), in: .rect(cornerRadius: 3))
            .padding(8)
            .fixedSize()
    }
}
