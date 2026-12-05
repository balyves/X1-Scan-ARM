// SPDX-License-Identifier: MIT
import Foundation
import X1ScanCore

/// Texts of the densitometer (lot 3c, step B): Information › Measures and
/// the status bar, in the String Catalog with their French translation.
extension Strings {
    /// Folded Measures section: how many points are frozen; nothing without one.
    static func measuresSummary(_ count: Int) -> String {
        guard count > 0 else { return "" }
        return String(localized: "measures.summary", defaultValue: "Points: \(count)/\(MeasurePoint.maximumCount)",
                      comment: "Folded Measures section: frozen points out of the maximum, e.g. Points: 2/4")
    }
    static var measuresPointer: String {
        String(localized: "measures.pointer", defaultValue: "Pointer", comment: "Measures row: the values under the pointer")
    }
    static var measuresDensities: String {
        String(localized: "measures.densities", defaultValue: "Densities", comment: "Measures column header: the film's densities R G B")
    }
    static func measuresPointSpoken(_ number: Int) -> String {
        String(localized: "measures.point.spoken", defaultValue: "Point \(number)", comment: "VoiceOver: a frozen point of Measures, by its number")
    }
    static var measuresHint: String {
        String(localized: "measures.hint", defaultValue: "⌥-click with the hand to freeze a point (\(MeasurePoint.maximumCount) at most).",
               comment: "Measures section without a frozen point: how to freeze one")
    }
    static var measuresFull: String {
        String(localized: "measures.full", defaultValue: "\(MeasurePoint.maximumCount) points: ⌥-click one to remove it.",
               comment: "Measures section with every point taken: how to free one")
    }
    static var freezePointAction: String {
        String(localized: "measures.freeze.action", defaultValue: "Freeze or remove a point under the pointer",
               comment: "VoiceOver action of the image with the hand: the ⌥-click of Measures")
    }
    static var clearPointsAction: String {
        String(localized: "measures.clear.action", defaultValue: "Clear the frozen points",
               comment: "VoiceOver action of the image with the hand: removes the frozen points of Measures")
    }
    static var measuresClear: String {
        String(localized: "measures.clear", defaultValue: "Clear", comment: "Measures button: removes the frozen points")
    }
    static var measuresClearHelp: String {
        String(localized: "measures.clear.help", defaultValue: "Removes the frozen points.",
               comment: "Tooltip of the Clear button of Measures")
    }
    static var measuresHelp: String {
        String(localized: "measures.help",
               defaultValue: "Values as exported (conversion, tones, colour), in the unit of Settings › Display, and the film's densities. Measured on an area of about 10 screen points, the grain averaged out, as the grey pipette does; a frozen point keeps the area of the zoom it was frozen at.",
               comment: "Tooltip of Information › Measures")
    }
    /// One row for VoiceOver: "Pointer: red 149, green 120, blue 98; densities 0.42, 0.61, 0.88".
    static func measuresRowSpoken(_ label: String, values: [String], densities: [String]) -> String {
        String(localized: "measures.row.spoken",
               defaultValue: "\(label): red \(values[0]), green \(values[1]), blue \(values[2]); densities \(densities[0]), \(densities[1]), \(densities[2])",
               comment: "VoiceOver: one row of Measures, the label then the values and the densities")
    }
    static func measuresRowEmptySpoken(_ label: String) -> String {
        String(localized: "measures.row.empty.spoken", defaultValue: "\(label): no value", comment: "VoiceOver: a row of Measures without a value")
    }
    /// A film density, two decimals.
    static func densityValue(_ density: Double) -> String {
        // A clear area reads −log10(1) = −0: never "-0.00".
        (density > 0 ? density : 0).formatted(.number.precision(.fractionLength(2)))
    }
    /// The status bar's letter before the densities.
    static var densityLetter: String {
        String(localized: "densitometer.letter", defaultValue: "D", comment: "Status bar: letter before the film's densities (D in both languages)")
    }
    static func densitiesSpoken(_ densities: [String]) -> String {
        String(localized: "densitometer.densities.spoken", defaultValue: "Densities \(densities[0]), \(densities[1]), \(densities[2])",
               comment: "VoiceOver: the film's densities under the pointer")
    }
    /// The status bar's tooltip.
    static func densitometerHelp(_ reading: RenderedReading, unit: RGBUnit, raw: [UInt16]?) -> String {
        let shown = unit.isSRGBEncoded
            ? String(localized: "Values encoded in sRGB, as in an 8-bit export.", comment: "Tooltip of the RGB values")
            : String(localized: "densitometer.linear", defaultValue: "Linear values, as exported in 16 bits.", comment: "Tooltip of the RGB values")
        let x = reading.center.x, y = reading.center.y, side = reading.side
        let place = String(localized: "densitometer.place", defaultValue: "x \(x), y \(y), area \(side) × \(side) px.",
                           comment: "Tooltip of the status bar values: the pixel and the side of the area measured")
        var text = "\(place) \(shown) " + String(localized: "densitometer.densities.help", defaultValue: "D: the film's densities.",
                                                   comment: "Tooltip of the status bar values: what D means")
        if let raw, raw.count == 3 {
            text += " " + String(localized: "densitometer.raw", defaultValue: "Raw sensor values of the pixel: \(raw[0]), \(raw[1]), \(raw[2]).",
                                 comment: "Tooltip of the status bar values: the CCD samples behind the pixel")
        }
        return text
    }

    // MARK: Navigator (lot 3c, step C)

    static var showNavigator: String {
        String(localized: "navigator.show", defaultValue: "Show Navigator", comment: "Menu item (View menu)")
    }
    static var hideNavigator: String {
        String(localized: "navigator.hide", defaultValue: "Hide Navigator", comment: "Menu item (View menu)")
    }
    static var navigatorLabel: String {
        String(localized: "navigator.label", defaultValue: "Navigator", comment: "VoiceOver: the thumbnail of the image at the top right of the image area")
    }
    static func navigatorMove(_ dx: Int, _ dy: Int) -> String {
        switch (dx, dy) {
        case (-1, _): String(localized: "navigator.left", defaultValue: "Move the view left", comment: "VoiceOver action of the navigator")
        case (1, _): String(localized: "navigator.right", defaultValue: "Move the view right", comment: "VoiceOver action of the navigator")
        case (_, -1): String(localized: "navigator.up", defaultValue: "Move the view up", comment: "VoiceOver action of the navigator")
        default: String(localized: "navigator.down", defaultValue: "Move the view down", comment: "VoiceOver action of the navigator")
        }
    }
    static var navigatorHelp: String {
        String(localized: "navigator.help",
               defaultValue: "The whole image, the part shown framed: drag the frame or click elsewhere to move the view.",
               comment: "Tooltip of the navigator")
    }
    /// VoiceOver value: the part shown, in percent of the image across and down.
    static func navigatorValue(_ frame: CGRect, thumbnail: CGSize) -> String {
        guard thumbnail.width > 0, thumbnail.height > 0 else { return "" }
        let style = FloatingPointFormatStyle<Double>.Percent().precision(.fractionLength(0))
        func share(_ value: CGFloat, _ total: CGFloat) -> String { Double(value / total).formatted(style) }
        let left = share(frame.minX, thumbnail.width), right = share(frame.maxX, thumbnail.width)
        let top = share(frame.minY, thumbnail.height), bottom = share(frame.maxY, thumbnail.height)
        return String(localized: "navigator.value", defaultValue: "Shown: \(left) to \(right) across, \(top) to \(bottom) down",
                      comment: "VoiceOver value of the navigator: the part of the image shown, in percent")
    }

    // MARK: The Straightening Rule's diagnostic journal (lot 3c)

    static var ruleTraceSetting: String {
        String(localized: "settings.ruleTrace", defaultValue: "Diagnostic journal of the Straightening Rule",
               comment: "Settings › Display: records the rule's drag (pointer, edge, scrolling) to a file")
    }
    static var ruleTraceNote: String {
        String(localized: "settings.ruleTrace.note",
               defaultValue: "Records each line drawn with the rule (pointer, edge, scrolling), coordinates only, in rule-trace.log, in the Logs › X1 Scan folder of your Library. Emptied each time it is turned on.",
               comment: "Settings › Display: under the rule's diagnostic journal switch")
    }
    static var ruleTraceShow: String {
        String(localized: "settings.ruleTrace.show", defaultValue: "Show in Finder",
               comment: "Settings › Display: button revealing the rule's diagnostic journal")
    }
}
