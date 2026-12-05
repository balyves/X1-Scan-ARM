// SPDX-License-Identifier: MIT
import SwiftUI
import X1ScanCore

/// The histogram of the Information area. By default the rendering (lot
/// 3c, step A): the frame's pixels as exported, on their encoded value,
/// R, G, B and the luminance, the rendering curve over them, a triangle
/// at an end where the bars pile up, the clipped shares of the analysis
/// area under them (the same values as Develop › Tones › Range). A
/// discreet choice shows the image analysed instead (the corrected values
/// before the conversion, lots 1 to 3b), to judge the scan itself.
///
/// Linear scale by default, logarithmic as an option. Drawn straight on the
/// panel background, without a box: each channel is a light translucent
/// fill with a thin outline in its colour, the same in light and dark mode.
/// Channels are not blended into each other (blending turned overlaps
/// mustard or khaki). Where the three outlines coincide (a neutral image),
/// they are drawn once in a neutral colour: otherwise the last one drawn,
/// blue, would hide the others and suggest a blue cast. Known limit: where
/// only two channels coincide, the one drawn later hides the other (green
/// over red). The luminance is a thin neutral line, the curve a dashed one.
struct HistogramView: View {
    @Bindable var model: AppModel
    @AppStorage("HistogramLogarithmic") private var logarithmic = false
    @AppStorage("HistogramSource") private var source = HistogramSource.rendered

    var body: some View {
        let rendered = source == .rendered
        let histogram = rendered ? model.renderedHistogram : model.histogram
        let clipping = rendered ? model.densityClipping : nil
        let curve = rendered ? model.renderingCurve : nil
        VStack(alignment: .leading, spacing: CompactPanelMetrics.rowSpacing) {
            // Linear: the top of the scale is the 99.5th percentile of the bins, so that a
            // few isolated peaks are cut instead of flattening the rest of the distribution.
            let bins = logarithmic ? histogram.normalized(scale: .logarithmic)
                : histogram.normalized(scale: .linear, peakPercentile: 0.995)
            Canvas { context, size in
                for (channel, color) in Self.channelColors.enumerated() {
                    context.fill(area(bins[channel], in: size), with: .color(color.opacity(0.12)))
                }
                let outlines = outlines(Array(bins.prefix(3)), in: size)
                let style = StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round)
                for (channel, color) in Self.channelColors.enumerated() {
                    context.stroke(outlines.channels[channel], with: .color(color), style: style)
                }
                context.stroke(outlines.shared, with: .color(.primary.opacity(0.7)), style: style)
                if bins.count > 3 {
                    // Thicker and lighter than the shared outline, so that the two are told apart.
                    context.stroke(line(bins[3], in: size), with: .color(.primary.opacity(0.35)),
                                   style: StrokeStyle(lineWidth: CompactPanelMetrics.histogramLuminanceWidth,
                                                      lineCap: .round, lineJoin: .round))
                }
                if let curve {
                    context.stroke(line(curve, in: size), with: .color(.secondary),
                                   style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: CompactPanelMetrics.histogramCurveDash))
                }
                // The triangles follow the bars at each end (the user's tests of 2026-12-05): a film
                // edge in the frame shows there, even outside the analysis area of the Clipped line.
                if rendered, let ends = histogram.endShares {
                    if ends.black >= Self.markerFrom { context.fill(marker(atEnd: false, in: size), with: .color(.primary)) }
                    if ends.white >= Self.markerFrom { context.fill(marker(atEnd: true, in: size), with: .color(.primary)) }
                }
            }
            .frame(height: 90)
            .overlay {
                // An empty panel says what to do (lot 3a, contextual messages).
                if histogram.pixelCount == 0 {
                    Text(Strings.histogramEmpty)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .accessibilityElement()
            .accessibilityLabel(rendered ? Strings.histogramRenderedLabel : Strings.histogramAnalysedLabel)
            .accessibilityValue(histogram.pixelCount == 0 ? Strings.histogramEmpty
                : [Strings.histogramPixels(histogram.pixelCount), endsSpoken(rendered ? histogram.endShares : nil)]
                    .filter { !$0.isEmpty }.joined(separator: ", "))
            .help(rendered ? Strings.histogramRenderedHelp : Strings.histogramHelp)

            if let clipping {
                CompactInfoRow(Strings.toneClipped, value: Strings.toneClippedValue(clipping),
                               help: Strings.histogramClippedHelp)
                    .font(.caption)
            }

            HStack(spacing: CompactPanelMetrics.columnSpacing) {
                Picker(Strings.histogramSourceLabel, selection: $source) {
                    Text(Strings.histogramSourceRendered).tag(HistogramSource.rendered)
                    Text(Strings.histogramSourceAnalysed).tag(HistogramSource.analysed)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                .help(Strings.histogramSourceHelp)
                Spacer(minLength: 0)
                Toggle(String(localized: "Logarithmic", comment: "Histogram option"), isOn: $logarithmic)
                    .toggleStyle(.checkbox)
                    .help(Strings.logarithmicHelp)
            }
            .font(.caption)

            if let line = model.scanInfoLine {
                Text(Strings.scanInfoLine(line))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(Strings.scanInfoLineHelp)
            }
        }
    }

    /// The triangles, for VoiceOver: what they show is not said elsewhere.
    private func endsSpoken(_ ends: (black: Double, white: Double)?) -> String {
        guard let ends else { return "" }
        return Strings.histogramEnds(black: ends.black >= Self.markerFrom, white: ends.white >= Self.markerFrom)
    }

    /// Which histogram is shown (saved).
    enum HistogramSource: String {
        case rendered
        case analysed
    }

    /// The smallest share of the end bin a marker shows: the first the percentage shows (0.01 %).
    static let markerFrom = 0.000_05

    /// System red, green and blue: they adapt to light and dark mode, so the
    /// outlines keep their contrast on both backgrounds.
    private static let channelColors: [Color] = [.red, .green, .blue]

    /// The top of the bins as points, half a line inside the frame on every
    /// side, so that a 1 pt outline is never cut (full bins, empty bins, the
    /// first and the last bin).
    private func points(_ values: [Double], in size: CGSize) -> [CGPoint] {
        guard values.count > 1 else { return [] }
        let step = (size.width - 1) / CGFloat(values.count - 1)
        let height = size.height - 1
        return values.enumerated().map { index, value in
            CGPoint(x: 0.5 + CGFloat(index) * step, y: 0.5 + height * (1 - CGFloat(min(max(value, 0), 1))))
        }
    }

    /// A line through `values` (0...1), for the luminance and the curve.
    private func line(_ values: [Double], in size: CGSize) -> Path {
        var path = Path()
        path.addLines(points(values, in: size))
        return path
    }

    /// A small triangle in a top corner: pixels clipped at that end.
    private func marker(atEnd: Bool, in size: CGSize) -> Path {
        let side = CompactPanelMetrics.histogramClipMarkerSize
        let x: CGFloat = atEnd ? size.width : 0
        let inward: CGFloat = atEnd ? -side : side
        var path = Path()
        path.move(to: CGPoint(x: x, y: 0))
        path.addLine(to: CGPoint(x: x + inward, y: 0))
        path.addLine(to: CGPoint(x: x, y: side))
        path.closeSubpath()
        return path
    }

    /// Outlines split by segment: where the three channels are within 1 pt of
    /// each other at both ends of a segment, it goes to `shared` (drawn once,
    /// neutral); elsewhere each channel draws its own segment.
    private func outlines(_ bins: [[Double]], in size: CGSize) -> (channels: [Path], shared: Path) {
        let all = bins.map { points($0, in: size) }
        var channels = [Path](repeating: Path(), count: all.count)
        var shared = Path()
        guard let count = all.first?.count, count > 1, all.allSatisfy({ $0.count == count }) else {
            return (channels, shared)
        }
        func together(_ index: Int) -> Bool {
            let ys = all.map { $0[index].y }
            return (ys.max() ?? 0) - (ys.min() ?? 0) <= 1
        }
        for index in 0..<(count - 1) {
            if together(index) && together(index + 1) {
                shared.move(to: all[0][index])
                shared.addLine(to: all[0][index + 1])
            } else {
                for channel in all.indices {
                    channels[channel].move(to: all[channel][index])
                    channels[channel].addLine(to: all[channel][index + 1])
                }
            }
        }
        return (channels, shared)
    }

    /// The area under a channel's outline, for the fill.
    private func area(_ values: [Double], in size: CGSize) -> Path {
        let points = points(values, in: size)
        guard let first = points.first, let last = points.last else { return Path() }
        var path = Path()
        path.move(to: CGPoint(x: first.x, y: size.height))
        for point in points { path.addLine(to: point) }
        path.addLine(to: CGPoint(x: last.x, y: size.height))
        path.closeSubpath()
        return path
    }
}
