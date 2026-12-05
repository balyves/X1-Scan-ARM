// SPDX-License-Identifier: MIT
import AppKit
import Observation
import SwiftUI
import X1ScanCore

/// The part of the document shown by the scroll view, reported by the
/// canvas's controller (lot 3c, step C): what the navigator frames.
@Observable
final class CanvasVisibleArea {
    var rect: CGRect = .zero
}

/// The navigator (lot 3c, step C): at the top right of the image area, the
/// whole image as scanned (turned and mirrored as displayed; the negative,
/// or a positive's image analysed, never the rendering), the
/// part shown framed in the accent colour. Dragging the frame, or clicking
/// elsewhere in the thumbnail, moves the view. Only when the image goes
/// beyond the image area (`Navigator.isNeeded`: at Fit it would hide a
/// corner of the image for nothing) and View › Hide Navigator (⌥⌘N) is
/// not chosen.
struct NavigatorView: View {
    @Bindable var model: AppModel
    let area: CanvasVisibleArea
    /// Scrolls the view so that its origin is this document point.
    let scroll: (CGPoint) -> Void
    /// While dragging: from the pointer to the frame's centre, in thumbnail points.
    @State private var grab: CGSize?

    private func move(_ dx: CGFloat, _ dy: CGFloat, size: CGSize, document: CGSize, frame: CGRect) {
        let center = CGPoint(x: frame.midX + dx * frame.width / 2, y: frame.midY + dy * frame.height / 2)
        scroll(Navigator.origin(centeredAt: center, thumbnail: size, document: document, visible: area.rect.size))
    }

    var body: some View {
        let document = model.viewport.documentSize
        // The image as scanned, never the rendering (the brief of lot 3c): the negative, or a positive's image analysed.
        if model.showsNavigator, model.currentImage != nil, let thumbnail = model.navigatorThumbnail,
           Navigator.isNeeded(document: document, visible: area.rect) {
            let size = Navigator.thumbnailSize(document: document)
            let frame = Navigator.frame(visible: area.rect, document: document, thumbnail: size)
            Canvas { context, _ in
                // The display image in source coordinates, turned as the canvas turns it.
                let scale = size.width / document.width
                var transform = CGAffineTransform(scaleX: scale, y: scale)
                transform = model.viewport.displayTransform.concatenating(transform)
                let image = thumbnail.image
                let factor = thumbnail.factor
                let rowsWidth: CGFloat = CGFloat(Double(image.width) * factor.x)
                let rowsHeight: CGFloat = CGFloat(Double(image.height) * factor.y * model.viewport.pixelAspectRatio)
                let rows = CGRect(x: 0, y: 0, width: rowsWidth, height: rowsHeight)
                var drawn = context
                drawn.concatenate(transform)
                drawn.draw(Image(decorative: image, scale: 1), in: rows)
                let box = Path(frame.insetBy(dx: 0.5, dy: 0.5))
                context.stroke(box, with: .color(.black.opacity(0.6)), lineWidth: 3)
                context.stroke(box, with: .color(.accentColor), lineWidth: 1.5)
            }
            .frame(width: size.width, height: size.height)
            .background(Color.black.opacity(0.18))
            .clipShape(.rect(cornerRadius: 4))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.white.opacity(0.35), lineWidth: 1))
            .shadow(color: .black.opacity(0.35), radius: 4)
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        // Grabbed inside the frame: it follows the hand without jumping; elsewhere,
                        // the view centres on the click.
                        if grab == nil {
                            grab = frame.contains(value.startLocation)
                                ? CGSize(width: frame.midX - value.startLocation.x, height: frame.midY - value.startLocation.y)
                                : .zero
                        }
                        let offset = grab ?? .zero
                        let center = CGPoint(x: value.location.x + offset.width, y: value.location.y + offset.height)
                        scroll(Navigator.origin(centeredAt: center, thumbnail: size, document: document,
                                                visible: area.rect.size))
                    }
                    .onEnded { _ in grab = nil }
            )
            .help(Strings.navigatorHelp)
            .accessibilityElement()
            .accessibilityLabel(Strings.navigatorLabel)
            .accessibilityValue(Strings.navigatorValue(frame, thumbnail: size))
            .accessibilityAddTraits(.isImage)
            // The drag as named actions: half the part shown per step.
            .accessibilityAction(named: Strings.navigatorMove(-1, 0)) { move(-1, 0, size: size, document: document, frame: frame) }
            .accessibilityAction(named: Strings.navigatorMove(1, 0)) { move(1, 0, size: size, document: document, frame: frame) }
            .accessibilityAction(named: Strings.navigatorMove(0, -1)) { move(0, -1, size: size, document: document, frame: frame) }
            .accessibilityAction(named: Strings.navigatorMove(0, 1)) { move(0, 1, size: size, document: document, frame: frame) }
            .padding(Navigator.margin)
        }
    }
}

/// The navigator's host: it takes the clicks in its own frame only, with an
/// arrow cursor over the thumbnail instead of the tool's.
final class NavigatorHostingView<Content: View>: NSHostingView<Content> {
    override func resetCursorRects() {
        // Nothing while the navigator is hidden (zero size: the inset rectangle would be null).
        let thumbnail = bounds.insetBy(dx: Navigator.margin, dy: Navigator.margin)
        if !thumbnail.isNull, !thumbnail.isEmpty { addCursorRect(thumbnail, cursor: .arrow) }
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        // Only the thumbnail, not the margin around it.
        let hit = super.hitTest(point)
        return bounds.insetBy(dx: Navigator.margin, dy: Navigator.margin).contains(convert(point, from: superview)) ? hit : nil
    }
}
