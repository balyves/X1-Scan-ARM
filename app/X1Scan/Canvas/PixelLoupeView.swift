// SPDX-License-Identifier: MIT
import SwiftUI
import X1ScanCore

/// Where the pointer is over the image area, in the overlay's coordinates
/// (top left origin), for the floating loupe (lot 3a). Set by the canvas.
@MainActor @Observable
final class CanvasPointer {
    var location: CGPoint?
}

/// The pixel loupe (lot 3a; reused by the neutral grey pipette of lot 3b):
/// the enlarged pixels around the pointer, the measured area framed, its
/// densities R G B, and a warning when the area is not uniform.
struct PixelLoupeView: View {
    let reading: LoupeReading
    /// The grey pipette's loupe (lot 3b): the pixels as printed, and their cast.
    var printed = false
    /// The image's orientation and the shape of a source pixel as shown (a
    /// preview pixel is 3 times taller than wide), so that the loupe looks like the screen.
    var orientation: Orientation = .identity
    var pixelSize = CGSize(width: 1, height: 1)
    /// Points of the longer side of a pixel in the grid.
    static let cell: CGFloat = 7
    /// The loupe's content width (lot 3c, step E: the user's tests of
    /// 2026-12-04, "Area not uniform" ran out of the loupe at the bottom):
    /// a set width, so that the warnings wrap inside it and the loupe's
    /// height counts every line, in French as in English.
    static let width: CGFloat = 180

    var body: some View {
        let n = LoupeReading.gridSide
        let longer = max(pixelSize.width, pixelSize.height, 0.001)
        let cellWidth = Self.cell * pixelSize.width / longer, cellHeight = Self.cell * pixelSize.height / longer
        let grid = reading.grid(oriented: orientation)
        VStack(alignment: .leading, spacing: 4) {
            Canvas { context, _ in
                for row in 0..<n {
                    for column in 0..<n {
                        let rect = CGRect(x: CGFloat(column) * cellWidth, y: CGFloat(row) * cellHeight,
                                          width: cellWidth, height: cellHeight)
                        guard let t = grid[row * n + column] else {
                            context.fill(Path(rect), with: .color(.gray.opacity(0.25)))
                            continue
                        }
                        context.fill(Path(rect), with: .color(Color(.sRGBLinear, red: t[0], green: t[1], blue: t[2])))
                    }
                }
                // The measured area, framed twice so that it shows on any colour.
                let a = CGFloat(LoupeReading.areaSide), m = CGFloat(n - LoupeReading.areaSide) / 2
                let frame = CGRect(x: m * cellWidth, y: m * cellHeight, width: a * cellWidth, height: a * cellHeight)
                context.stroke(Path(frame.insetBy(dx: -1, dy: -1)), with: .color(.black), lineWidth: 1)
                context.stroke(Path(frame), with: .color(.white), lineWidth: 1)
            }
            .frame(width: CGFloat(n) * cellWidth, height: CGFloat(n) * cellHeight)
            .frame(maxWidth: .infinity, alignment: .center)
            .accessibilityHidden(true)
            Text(Strings.loupeDensities(reading.densities))
                .font(.caption)
                .monospacedDigit()
            if printed {
                let t = reading.transmission
                Text(Strings.loupeCast(NeutralPipette.cast((t[0], t[1], t[2]))))
                    .font(.caption)
                    .monospacedDigit()
            }
            if !reading.isUniform {
                // What varies, what to do, and that the click still applies (user's tests of 2026-12-04).
                Label(printed ? Strings.loupeNotUniformGrey : Strings.loupeNotUniform, systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(width: Self.width, alignment: .leading)
        .padding(6)
        .background(.regularMaterial, in: .rect(cornerRadius: 8))
        .accessibilityElement(children: .combine)
    }
}

/// Over the image while a pipette is active (base, lot 3a; grey, lot 3b): the
/// contextual banner at the top, the loupe next to the pointer. Lets every
/// click through to the image.
struct PipetteOverlay: View {
    @Bindable var model: AppModel
    let pointer: CanvasPointer
    /// The part shown: the banner keeps clear of the navigator (lot 3c).
    let area: CanvasVisibleArea
    /// The loupe's measured size, to keep it inside the image area.
    @State private var loupeSize = CGSize(width: 150, height: 170)

    var body: some View {
        GeometryReader { proxy in
            if model.tools.effective.isPipette {
                let grey = model.tools.effective == .greyPipette
                ZStack(alignment: .topLeading) {
                    VStack(spacing: 4) {
                        // Each pipette its own banner: its icon and its name first (user's tests of 2026-12-04).
                        Label(grey ? Strings.greyPipetteBanner : Strings.basePipetteBanner,
                              systemImage: (grey ? AppIcon.greyPipette : AppIcon.basePipette).symbolName ?? "eyedropper")
                            .labelStyle(PipetteBannerLabelStyle())
                            .font(.callout)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(.regularMaterial, in: .capsule)
                        if grey, let failure = model.greyPipetteFailure {
                            GreyPipetteFailureLabel(failure: failure)
                        }
                    }
                    // Centred, clear of the navigator at the top right when it shows (lot 3c).
                    .padding(.horizontal, Navigator.isNeeded(document: model.viewport.documentSize, visible: area.rect)
                             && model.showsNavigator ? Navigator.thumbnailSide + 2 * Navigator.margin : 0)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                    if let location = pointer.location, let pixel = model.pointer,
                       let reading = grey ? model.printedLoupeReading(at: pixel) : model.loupeReading(at: pixel) {
                        let size = loupeSize
                        // Below right of the pointer, moved to the other side near the edges.
                        let flippedX = location.x + 24 + size.width > proxy.size.width ? location.x - 24 - size.width : location.x + 24
                        let flippedY = location.y + 24 + size.height > proxy.size.height ? location.y - 24 - size.height : location.y + 24
                        // Never out of the image area (lot 3c, step E), whichever side it is on.
                        let x = min(flippedX, proxy.size.width - size.width - 4)
                        let y = min(flippedY, proxy.size.height - size.height - 4)
                        PixelLoupeView(reading: reading, printed: grey, orientation: model.recipe.orientation,
                                       pixelSize: RecipeRenderer.orientedPixelSize(pixelAspectRatio: model.viewport.pixelAspectRatio,
                                                                                   orientation: model.recipe.orientation))
                            .fixedSize()
                            .onGeometryChange(for: CGSize.self) { $0.size } action: { loupeSize = $0 }
                            .offset(x: max(x, 4), y: max(y, 4))
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .onChange(of: model.greyPipetteFailures) { _, _ in
            // VoiceOver hears why a click did nothing, each time.
            guard let failure = model.greyPipetteFailure else { return }
            NSAccessibility.post(element: NSApp.mainWindow as Any, notification: .announcementRequested,
                                 userInfo: [.announcement: Strings.greyPipetteFailure(failure),
                                            .priority: NSAccessibilityPriorityLevel.high.rawValue])
        }
        .onChange(of: model.tools.effective) { _, tool in
            // VoiceOver hears what the banner says, also from one pipette to the other.
            guard tool.isPipette else { return }
            let banner = model.tools.effective == .greyPipette ? Strings.greyPipetteBanner : Strings.basePipetteBanner
            NSAccessibility.post(element: NSApp.mainWindow as Any, notification: .announcementRequested,
                                 userInfo: [.announcement: banner,
                                            .priority: NSAccessibilityPriorityLevel.high.rawValue])
        }
    }
}

/// A hosting view that never takes a click nor sets the cursor: the overlay
/// is only drawn, the canvas under it keeps its tool's cursor (user's tests of
/// 2026-11-29: the arrow showed instead of the tool's cursor).
final class PassThroughHostingView<Content: View>: NSHostingView<Content> {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func resetCursorRects() {}
    override func cursorUpdate(with event: NSEvent) {}
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas { removeTrackingArea(area) }
    }
}

/// The banner's icon in the accent colour, before its text.
private struct PipetteBannerLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon.foregroundStyle(Color.accentColor)
            configuration.title
        }
    }
}

/// Why the grey pipette's click did nothing, under its banner: the box
/// hugs a short message and wraps a long one at 360 pt (lot 3c, step E).
struct GreyPipetteFailureLabel: View {
    let failure: NeutralPipette.Failure

    var body: some View {
        let label = Label(Strings.greyPipetteFailure(failure), systemImage: "exclamationmark.triangle")
            .font(.caption)
            .multilineTextAlignment(.leading)
        ViewThatFits(in: .horizontal) {
            label.fixedSize()
            label.fixedSize(horizontal: false, vertical: true).frame(width: 360, alignment: .leading)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(.regularMaterial, in: .rect(cornerRadius: 8))
    }
}

