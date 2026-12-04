// SPDX-License-Identifier: MIT
import AppKit
import SwiftUI
import X1ScanCore

/// Information › Measures (lot 3c, step B): the values as exported and the
/// film's densities under the pointer, then at each frozen point (⌥-click
/// with the hand, 4 at most), one row each. The values follow the settings
/// as they move; the unit is the one of Settings › Display. Esc (once
/// nothing else uses it) or Clear removes the points.
struct MeasuresView: View {
    @Bindable var model: AppModel

    var body: some View {
        let unit = model.settings.rgbUnit
        let columns = Columns(unit: unit)
        VStack(alignment: .leading, spacing: CompactPanelMetrics.rowSpacing) {
            VStack(alignment: .leading, spacing: CompactPanelMetrics.measureRowSpacing) {
                HStack(spacing: columns.spacing) {
                    Color.clear.frame(width: columns.label, height: 1)
                    ForEach(0..<3, id: \.self) { channel in
                        Text(Strings.channelLetter(channel))
                            .fontWeight(.semibold)
                            .foregroundStyle(Self.channelColors[channel])
                            .frame(width: columns.value, alignment: .trailing)
                    }
                    Text(Strings.measuresDensities)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .frame(width: columns.densities, alignment: .trailing)
                        .padding(.leading, columns.groupGap)
                }
                .accessibilityHidden(true)  // each row says what its values are
                MeasureRow(label: Strings.measuresPointer, spoken: Strings.measuresPointer,
                           reading: model.pointerReading, unit: unit, columns: columns)
                ForEach(model.measurePoints) { point in
                    MeasureRow(label: "\(point.number)", spoken: Strings.measuresPointSpoken(point.number),
                               reading: model.reading(of: point), unit: unit, columns: columns)
                }
            }
            .font(.caption)
            .monospacedDigit()
            HStack(alignment: .firstTextBaseline, spacing: CompactPanelMetrics.columnSpacing) {
                if model.measurePoints.count < MeasurePoint.maximumCount {
                    Text(Strings.measuresHint)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(Strings.measuresFull)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if !model.measurePoints.isEmpty {
                    Button(Strings.measuresClear) { model.clearMeasurePoints() }
                        .help(Strings.measuresClearHelp)
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .help(Strings.measuresHelp)
    }

    /// The same colours as the histogram and the status bar.
    static let channelColors: [Color] = [.red, .green, .blue]

    /// Column widths for the unit shown, measured on their widest text in
    /// the table's font (65535, "100.0 %", "Pointer"…), so that the rows line
    /// up in every language; the gap before the densities shrinks if the
    /// table would not fit at the panel's minimum width.
    struct Columns {
        let label: CGFloat
        let value: CGFloat
        let density: CGFloat
        let spacing = CompactPanelMetrics.measureColumnSpacing
        let groupGap: CGFloat
        var densities: CGFloat { density * 3 + spacing * 2 }

        init(unit: RGBUnit) {
            let size = NSFont.preferredFont(forTextStyle: .caption1).pointSize
            let font = NSFont.monospacedDigitSystemFont(ofSize: size, weight: .regular)
            func width(_ text: String) -> CGFloat { ((text as NSString).size(withAttributes: [.font: font]).width + 1).rounded(.up) }
            label = width(Strings.measuresPointer)
            value = max(width(Strings.rgbValue(65_535, unit: unit)), width(Strings.rgbValue(0, unit: unit)))
            density = width(Strings.densityValue(4.88))
            let insets = CompactPanelMetrics.sectionInsets
            let available = InspectorLayout.minimumWidth - insets.leading - insets.trailing
            let table = label + value * 3 + density * 3 + spacing * 6
            groupGap = max(min(CompactPanelMetrics.measureGroupSpacing, available - table), 0)
        }
    }
}

/// One row of Measures: its label, R G B as exported, the three densities.
private struct MeasureRow: View {
    let label: String
    let spoken: String
    let reading: RenderedReading?
    let unit: RGBUnit
    let columns: MeasuresView.Columns

    var body: some View {
        let values = reading.map { $0.rendered.map { Strings.rgbValue($0, unit: unit) } }
        let densities = reading.map { $0.densities.map(Strings.densityValue) }
        HStack(spacing: columns.spacing) {
            Text(label)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(width: columns.label, alignment: .leading)
            ForEach(0..<3, id: \.self) { channel in
                Text(values?[channel] ?? "–")
                    .lineLimit(1)
                    .frame(width: columns.value, alignment: .trailing)
            }
            HStack(spacing: columns.spacing) {
                ForEach(0..<3, id: \.self) { channel in
                    Text(densities?[channel] ?? "–")
                        .lineLimit(1)
                        .frame(width: columns.density, alignment: .trailing)
                }
            }
            .padding(.leading, columns.groupGap)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(values.flatMap { v in densities.map { Strings.measuresRowSpoken(spoken, values: v, densities: $0) } }
            ?? Strings.measuresRowEmptySpoken(spoken))
    }
}
