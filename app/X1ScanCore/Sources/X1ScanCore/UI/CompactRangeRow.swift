// SPDX-License-Identifier: MIT
import AppKit
import SwiftUI

/// A range on one row (lot 3b, step C: the density window), on the grid of
/// a slider row: label, a slider with two handles, the range's width where
/// a slider row has its field (read only: the ends are set by the
/// handles), the unit. A double-click on the label, or the VoiceOver
/// action, restores the default range. A press on the track takes the
/// nearer handle (`CompactRangeGeometry`); each handle takes the keyboard
/// focus (← →) and is a VoiceOver adjustable element of its own, its value
/// spoken with the width. Holds no setting and no interface text.
public struct CompactRangeRow: View {
    /// Already translated texts.
    public struct Texts: Sendable, Hashable {
        public var label: String
        public var unit: String
        /// VoiceOver names of the two handles.
        public var lowerName: String
        public var upperName: String
        /// Spoken after a handle's value, before the width ("width").
        public var widthName: String
        /// Name of the VoiceOver action that restores the default range.
        public var resetAction: String
        /// Tooltip of the label; it says what the double-click restores.
        public var resetHelp: String
        /// Tooltip (and VoiceOver hint) of the slider: what the range is.
        public var help: String?

        public init(label: String, unit: String, lowerName: String, upperName: String, widthName: String,
                    resetAction: String, resetHelp: String, help: String? = nil) {
            self.label = label
            self.unit = unit
            self.lowerName = lowerName
            self.upperName = upperName
            self.widthName = widthName
            self.resetAction = resetAction
            self.resetHelp = resetHelp
            self.help = help
        }
    }

    public typealias Handle = CompactRangeGeometry.Handle

    /// The range shown; nil: not known yet (a dash, no handles).
    let range: ClosedRange<Double>?
    let geometry: CompactRangeGeometry
    /// The move of an arrow key or a VoiceOver increment.
    let keyStep: Double
    let format: CompactValueFormat
    let texts: Texts
    let onChange: @MainActor (ClosedRange<Double>) -> Void
    let onEditingChanged: @MainActor (Bool) -> Void
    let onReset: @MainActor () -> Void

    @Environment(\.locale) private var locale
    @Environment(\.isEnabled) private var isEnabled
    /// The handle being dragged, and where the pointer took it (its offset from the handle's centre).
    @State private var drag: (handle: Handle, offset: CGFloat)?
    @FocusState private var focused: Handle?

    private static let space = "CompactRangeRow.track"

    public init(range: ClosedRange<Double>?, geometry: CompactRangeGeometry, keyStep: Double,
                format: CompactValueFormat, texts: Texts,
                onChange: @escaping @MainActor (ClosedRange<Double>) -> Void,
                onEditingChanged: @escaping @MainActor (Bool) -> Void,
                onReset: @escaping @MainActor () -> Void) {
        self.range = range
        self.geometry = geometry
        self.keyStep = keyStep
        self.format = format
        self.texts = texts
        self.onChange = onChange
        self.onEditingChanged = onEditingChanged
        self.onReset = onReset
    }

    public var body: some View {
        HStack(alignment: .center, spacing: CompactPanelMetrics.columnSpacing) {
            Text(texts.label)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(width: CompactPanelMetrics.labelWidth, alignment: .leading)
                .contentShape(.rect)
                .onTapGesture(count: 2) { if range != nil { onReset() } }
                .help(texts.resetHelp)
                .accessibilityHidden(true)  // the handles carry the label
            slider
                .frame(height: CompactPanelMetrics.rangeThumbSize + 4)
                .modifier(OptionalHelp(text: texts.help))
            Text(range.map { format.text(for: $0.upperBound - $0.lowerBound, locale: locale) } ?? "—")
                .monospacedDigit()
                .lineLimit(1)
                .padding(.trailing, CompactPanelMetrics.fieldTextInset)  // the digits of the fields above
                .frame(width: CompactPanelMetrics.fieldWidth, alignment: .trailing)
                .accessibilityHidden(true)  // spoken with each handle
            Text(texts.unit)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(width: CompactPanelMetrics.unitWidth, alignment: .leading)
                .accessibilityHidden(true)
        }
    }

    private var slider: some View {
        GeometryReader { proxy in
            let thumb = CompactPanelMetrics.rangeThumbSize
            let width = max(proxy.size.width - thumb, 1)
            let y = proxy.size.height / 2
            ZStack(alignment: .topLeading) {
                Capsule()
                    .fill(.quaternary)
                    .frame(width: proxy.size.width, height: CompactPanelMetrics.rangeTrackHeight)
                    .position(x: proxy.size.width / 2, y: y)
                if let range {
                    let x0 = thumb / 2 + CGFloat(geometry.position(range.lowerBound)) * width
                    let x1 = thumb / 2 + CGFloat(geometry.position(range.upperBound)) * width
                    Capsule()
                        .fill(isEnabled ? Color.accentColor : Color.secondary)
                        .frame(width: max(x1 - x0, 0), height: CompactPanelMetrics.rangeTrackHeight)
                        .position(x: (x0 + x1) / 2, y: y)
                    handle(.lower, range: range, x: x0, y: y)
                    handle(.upper, range: range, x: x1, y: y)
                }
            }
            .contentShape(.rect)
            .coordinateSpace(.named(Self.space))
            .gesture(trackDrag(width: width))
        }
    }

    /// A press anywhere on the track takes the nearer handle (the lower one
    /// left of overlapping handles); on a handle, it keeps where it was taken.
    private func trackDrag(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space))
            .onChanged { gesture in
                guard let range else { return }
                let thumb = CompactPanelMetrics.rangeThumbSize
                func x(_ value: Double) -> CGFloat { thumb / 2 + CGFloat(geometry.position(value)) * width }
                if drag == nil {
                    let start = Double((gesture.startLocation.x - thumb / 2) / width)
                    let which = geometry.handle(at: start, in: range)
                    let centre = x(which == .lower ? range.lowerBound : range.upperBound)
                    let offset = abs(gesture.startLocation.x - centre) <= thumb / 2 ? gesture.startLocation.x - centre : 0
                    drag = (which, offset)
                    focused = which
                    onEditingChanged(true)
                }
                guard let drag else { return }
                let fraction = Double((gesture.location.x - drag.offset - thumb / 2) / width)
                change(geometry.moved(range, drag.handle, to: geometry.value(atPosition: fraction)), from: range)
            }
            .onEnded { _ in
                guard drag != nil else { return }
                drag = nil
                onEditingChanged(false)
            }
    }

    private func handle(_ which: Handle, range: ClosedRange<Double>, x: CGFloat, y: CGFloat) -> some View {
        let current = which == .lower ? range.lowerBound : range.upperBound
        let thumb = CompactPanelMetrics.rangeThumbSize
        return ZStack {
            // Opaque under the control colour, translucent in dark mode: the track does not show through.
            Circle().fill(Color(nsColor: .windowBackgroundColor))
            Circle().fill(Color(nsColor: .controlColor))
            Circle().strokeBorder(focused == which ? Color.accentColor : Color.secondary.opacity(0.6),
                                  lineWidth: focused == which ? 2 : 0.5)
        }
        .frame(width: thumb, height: thumb)
        .position(x: x, y: y)
        .focusable()
        .focusEffectDisabled()  // the ring is the handle's own outline
        .focused($focused, equals: which)
        .onMoveCommand { direction in
            switch direction {
            case .left, .down: step(which, by: -keyStep, in: range)
            case .right, .up: step(which, by: keyStep, in: range)
            @unknown default: break
            }
        }
        .accessibilityElement()
        .accessibilityLabel(which == .lower ? texts.lowerName : texts.upperName)
        .accessibilityValue(spoken(current, width: range.upperBound - range.lowerBound))
        .accessibilityAdjustableAction { direction in
            step(which, by: direction == .increment ? keyStep : -keyStep, in: range)
        }
        .accessibilityAction(named: texts.resetAction) { onReset() }
    }

    private func step(_ which: Handle, by delta: Double, in range: ClosedRange<Double>) {
        let current = which == .lower ? range.lowerBound : range.upperBound
        change(geometry.moved(range, which, to: current + delta), from: range)
    }

    private func change(_ new: ClosedRange<Double>, from range: ClosedRange<Double>) {
        if new != range { onChange(new) }
    }

    /// "0.32 D, width 2.29 D".
    private func spoken(_ value: Double, width: Double) -> String {
        func number(_ v: Double) -> String {
            let text = format.text(for: v, locale: locale)
            return texts.unit.isEmpty ? text : text + " " + texts.unit
        }
        return number(value) + ", " + texts.widthName + " " + number(width)
    }
}
