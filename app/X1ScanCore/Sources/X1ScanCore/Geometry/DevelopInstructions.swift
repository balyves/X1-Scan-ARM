// SPDX-License-Identifier: MIT
import CoreGraphics

/// The recipe as instructions for a raw developer (lot 2, step D;
/// docs/decisions.md, "Export"): a DNG export keeps the master's pixels, not
/// turned, and says how to show them. Lightroom and Camera Raw read these
/// from the XMP (`tiff:Orientation`, `crs:Crop…`), where they stay editable.
public struct DevelopInstructions: Sendable, Hashable {
    /// EXIF / TIFF orientation, 1...8.
    public var orientation: Int
    /// The crop, normalised (0...1) in the stored image (pixels as written,
    /// before the orientation); nil: no crop.
    public var crop: CGRect?
    /// The fine angle in degrees, in the stored image.
    public var angle: Double

    /// From `recipe` for an image of `width` × `height` stored pixels with
    /// square pixels (a scan). The frame used is the one Export renders
    /// (`CropSettings.effectiveFrame`): the frame drawn, or with an angle the
    /// largest frame without empty corners.
    ///
    /// [hypothesis] Lightroom's crop coordinates are in the stored image and
    /// its CropAngle has the sign of our angle; a mirror reverses the angle.
    /// To be checked in Lightroom and Camera Raw (docs/hypotheses.md).
    public init(recipe: Recipe, width: Int, height: Int) {
        let orientation = recipe.orientation
        self.orientation = Self.exifOrientation(orientation)
        let stored = CGSize(width: width, height: height)
        let oriented = orientation.orientedSize(stored)
        angle = orientation.mirrored ? -recipe.crop.angle : recipe.crop.angle
        guard let frame = recipe.crop.effectiveFrame(imageSize: oriented),
              frame != CGRect(x: 0, y: 0, width: 1, height: 1) else {
            // An angle without a frame (the constraint off): the whole image, so that the angle is written.
            crop = angle != 0 ? CGRect(x: 0, y: 0, width: 1, height: 1) : nil
            return
        }
        // The frame's corners, in oriented pixels, taken back to stored pixels.
        let corners = [CGPoint(x: frame.minX, y: frame.minY), CGPoint(x: frame.maxX, y: frame.maxY)].map { point in
            orientation.sourcePoint(CGPoint(x: point.x * oriented.width, y: point.y * oriented.height), sourceSize: stored)
        }
        let xs = corners.map(\.x), ys = corners.map(\.y)
        let rect = CGRect(x: xs.min()! / stored.width, y: ys.min()! / stored.height,
                          width: (xs.max()! - xs.min()!) / stored.width, height: (ys.max()! - ys.min()!) / stored.height)
        crop = rect.intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
    }

    /// Our orientation (mirror, then quarter turns clockwise) as EXIF's value.
    public static func exifOrientation(_ orientation: Orientation) -> Int {
        switch (orientation.quarterTurns, orientation.mirrored) {
        case (0, false): 1
        case (1, false): 6
        case (2, false): 3
        case (3, false): 8
        case (0, true): 2
        case (1, true): 7
        case (2, true): 4
        default: 5  // three quarter turns after the mirror
        }
    }
}
