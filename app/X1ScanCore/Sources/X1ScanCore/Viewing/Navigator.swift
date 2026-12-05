// SPDX-License-Identifier: MIT
import CoreGraphics
import Foundation

/// The navigator (lot 3c, step C): a thumbnail of the displayed image at
/// the top right of the image area, the part shown framed by a rectangle
/// that can be dragged. Pure geometry, in the displayed document's
/// coordinates (magnification 1, origin top left, the canvas's frame).
public enum Navigator {
    /// Longest side of the thumbnail, in points.
    public static let thumbnailSide: CGFloat = 180
    /// Margin from the image area's edges, in points.
    public static let margin: CGFloat = 10

    /// The thumbnail's size for a document of `size`: its longest side
    /// `thumbnailSide`, the document's proportions; zero for an empty document.
    public static func thumbnailSize(document size: CGSize) -> CGSize {
        guard size.width > 0, size.height > 0 else { return .zero }
        let scale = thumbnailSide / max(size.width, size.height)
        return CGSize(width: (size.width * scale).rounded(), height: (size.height * scale).rounded())
    }

    /// Whether the navigator is worth showing: part of the document is out
    /// of sight (more than half a point), so that at Fit it never hides a
    /// corner of the image for nothing.
    public static func isNeeded(document size: CGSize, visible: CGRect) -> Bool {
        guard size.width > 0, size.height > 0, !visible.isEmpty else { return false }
        return visible.minX > 0.5 || visible.minY > 0.5
            || visible.maxX < size.width - 0.5 || visible.maxY < size.height - 0.5
    }

    /// The rectangle of the part shown, in the thumbnail's coordinates
    /// (`thumbnail` its size): `visible` clipped to the document, scaled.
    public static func frame(visible: CGRect, document size: CGSize, thumbnail: CGSize) -> CGRect {
        guard size.width > 0, size.height > 0 else { return .zero }
        let shown = visible.intersection(CGRect(origin: .zero, size: size))
        guard !shown.isNull else { return .zero }
        let sx = thumbnail.width / size.width, sy = thumbnail.height / size.height
        return CGRect(x: shown.minX * sx, y: shown.minY * sy, width: shown.width * sx, height: shown.height * sy)
    }

    /// The origin of the part shown that puts its centre at `point` of the
    /// thumbnail, kept inside the document (the edges cannot be passed):
    /// a click or a drag in the navigator.
    public static func origin(centeredAt point: CGPoint, thumbnail: CGSize, document size: CGSize,
                              visible: CGSize) -> CGPoint {
        guard thumbnail.width > 0, thumbnail.height > 0 else { return .zero }
        let center = CGPoint(x: point.x / thumbnail.width * size.width, y: point.y / thumbnail.height * size.height)
        func clamped(_ value: CGFloat, _ span: CGFloat, _ total: CGFloat) -> CGFloat {
            span >= total ? (total - span) / 2 : min(max(value, 0), total - span)
        }
        return CGPoint(x: clamped(center.x - visible.width / 2, visible.width, size.width),
                       y: clamped(center.y - visible.height / 2, visible.height, size.height))
    }
}

/// The scrolling of the Straightening Rule near the edges of the image area
/// (lot 3a+; lot 3c, step C): how far to scroll at each tick for the
/// drag's pointer, in document coordinates.
public enum EdgeAutoscroll {
    /// Width of the zone along the edges where the image scrolls, in screen points.
    public static let zone: CGFloat = 32
    /// Fastest scroll, in screen points per tick (at the very edge or beyond).
    public static let speed: CGFloat = 24

    /// Zero away from the edges; faster closer to an edge, the fastest at it
    /// and beyond it. `point` and `visible` in the same coordinates (the clip
    /// view's: document units), `magnification` the scroll view's. Only
    /// towards a side where the document goes on: at the image's end in one
    /// direction, the other still scrolls.
    public static func offset(pointer point: CGPoint, visible: CGRect, document size: CGSize,
                              magnification: CGFloat) -> CGSize {
        let scale = max(magnification, 0.01)
        let zone = Self.zone / scale
        func speed(_ depth: CGFloat) -> CGFloat {
            depth <= 0 ? 0 : min(depth / zone, 1) * Self.speed / scale
        }
        var dx = speed(point.x - (visible.maxX - zone)) - speed(visible.minX + zone - point.x)
        var dy = speed(point.y - (visible.maxY - zone)) - speed(visible.minY + zone - point.y)
        // Nothing towards an end already reached: the other direction keeps its speed.
        if (dx > 0 && visible.maxX >= size.width) || (dx < 0 && visible.minX <= 0) { dx = 0 }
        if (dy > 0 && visible.maxY >= size.height) || (dy < 0 && visible.minY <= 0) { dy = 0 }
        return CGSize(width: dx, height: dy)
    }
}
