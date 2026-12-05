// SPDX-License-Identifier: MIT
import CoreGraphics
import Foundation
import Testing
@testable import X1ScanCore

/// Lot 3c, step C: the navigator's geometry and the rule's edge scrolling.
struct NavigatorTests {
    let document = CGSize(width: 2000, height: 1000)

    @Test func thumbnailKeepsTheProportions() {
        #expect(Navigator.thumbnailSize(document: document) == CGSize(width: 180, height: 90))
        #expect(Navigator.thumbnailSize(document: CGSize(width: 500, height: 1500)) == CGSize(width: 60, height: 180))
        #expect(Navigator.thumbnailSize(document: .zero) == .zero)
    }

    /// Only when part of the image is out of sight: never at Fit.
    @Test func neededOnlyWhenZoomedIn() {
        #expect(!Navigator.isNeeded(document: document, visible: CGRect(x: -100, y: -50, width: 2200, height: 1100)))
        #expect(!Navigator.isNeeded(document: document, visible: CGRect(x: 0, y: 0, width: 2000, height: 1000)))
        #expect(Navigator.isNeeded(document: document, visible: CGRect(x: 500, y: 0, width: 800, height: 1000)))
        #expect(Navigator.isNeeded(document: document, visible: CGRect(x: -10, y: 200, width: 2020, height: 300)))
        #expect(!Navigator.isNeeded(document: .zero, visible: CGRect(x: 0, y: 0, width: 10, height: 10)))
    }

    @Test func frameOfThePartShown() {
        let thumbnail = CGSize(width: 180, height: 90)
        let frame = Navigator.frame(visible: CGRect(x: 500, y: 250, width: 1000, height: 500), document: document,
                                    thumbnail: thumbnail)
        #expect(frame == CGRect(x: 45, y: 22.5, width: 90, height: 45))
        // Beyond the image (centred, smaller in one direction): clipped to it.
        let wide = Navigator.frame(visible: CGRect(x: 1000, y: -100, width: 1000, height: 1200), document: document,
                                   thumbnail: thumbnail)
        #expect(wide == CGRect(x: 90, y: 0, width: 90, height: 90))
    }

    /// A click centres the view there, never past the image's edges.
    @Test func originOfAClick() {
        let thumbnail = CGSize(width: 180, height: 90)
        let visible = CGSize(width: 400, height: 200)
        #expect(Navigator.origin(centeredAt: CGPoint(x: 90, y: 45), thumbnail: thumbnail, document: document, visible: visible)
                == CGPoint(x: 800, y: 400))
        #expect(Navigator.origin(centeredAt: CGPoint(x: 0, y: 0), thumbnail: thumbnail, document: document, visible: visible)
                == CGPoint(x: 0, y: 0))
        #expect(Navigator.origin(centeredAt: CGPoint(x: 180, y: 90), thumbnail: thumbnail, document: document, visible: visible)
                == CGPoint(x: 1600, y: 800))
        // Wider than the image: centred, as the canvas centres it.
        let tall = Navigator.origin(centeredAt: CGPoint(x: 90, y: 0), thumbnail: thumbnail, document: document,
                                    visible: CGSize(width: 2400, height: 200))
        #expect(tall == CGPoint(x: -200, y: 0))
    }

    @Test func edgeScrollingSpeeds() {
        let visible = CGRect(x: 500, y: 300, width: 400, height: 200)
        // At 400 %: zone 8 document points, fastest 6 per tick.
        let middle = EdgeAutoscroll.offset(pointer: CGPoint(x: 700, y: 400), visible: visible, document: document, magnification: 4)
        #expect(middle == .zero)
        let right = EdgeAutoscroll.offset(pointer: CGPoint(x: 896, y: 400), visible: visible, document: document, magnification: 4)
        #expect(right.width == 3 && right.height == 0, "half way into the zone: half the speed")
        let beyond = EdgeAutoscroll.offset(pointer: CGPoint(x: 1200, y: 290), visible: visible, document: document, magnification: 4)
        #expect(beyond.width == 6 && beyond.height == -6)
    }

    /// At the image's end in one direction, the other keeps scrolling
    /// (lot 3a's version stopped altogether).
    @Test func edgeScrollingAtTheImagesEnd() {
        let atRight = CGRect(x: 1600, y: 300, width: 400, height: 200)
        let corner = EdgeAutoscroll.offset(pointer: CGPoint(x: 2100, y: 600), visible: atRight, document: document,
                                           magnification: 2)
        #expect(corner.width == 0 && corner.height == 12)
        // Smaller than the view in one direction (centred, negative origin): never scrolled that way.
        let centred = CGRect(x: 300, y: -100, width: 400, height: 1200)
        let down = EdgeAutoscroll.offset(pointer: CGPoint(x: 400, y: 1150), visible: centred, document: document,
                                         magnification: 1)
        #expect(down.height == 0)
    }
}
