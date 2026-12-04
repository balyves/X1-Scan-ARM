// SPDX-License-Identifier: MIT
import SwiftUI

// Reusable views of the compact settings panel (conventions in
// .claude/skills/compact-settings-panel/SKILL.md). They hold no setting of
// their own and produce no interface text: every label comes already
// translated from the application's String Catalog.

/// Shared grid of the compact panel, in points.
public enum CompactPanelMetrics {
    /// Label column, the same in every row so that controls line up.
    public static let labelWidth: CGFloat = 78
    /// Numeric field of a slider row: room for five digits ("10000").
    public static let fieldWidth: CGFloat = 58
    /// Unit after the field.
    public static let unitWidth: CGFloat = 24
    /// Between the columns of a row.
    public static let columnSpacing: CGFloat = 6
    /// Between rows.
    public static let rowSpacing: CGFloat = 4
    /// Between groups inside a section (tabs and their rows, a sub-group).
    public static let groupSpacing: CGFloat = 8
    /// Between a disclosure title and its content.
    public static let contentTopInset: CGFloat = 4
    /// Height of a gauge bar (exposure).
    public static let gaugeHeight: CGFloat = 10
    /// The histogram (lot 3c): side of a clipped-end triangle, width of the
    /// luminance line, dashes of the rendering curve.
    public static let histogramClipMarkerSize: CGFloat = 7
    public static let histogramLuminanceWidth: CGFloat = 2
    public static let histogramCurveDash: [CGFloat] = [3, 2]
    /// Information › Measures (lot 3c): a table of seven numbers per row in
    /// `.caption`, its columns measured on their widest text, narrower than
    /// `labelWidth` so that it fits at 280 pt: between the columns, between the
    /// values and the densities, between the rows.
    public static let measureColumnSpacing: CGFloat = 4
    public static let measureGroupSpacing: CGFloat = 8
    public static let measureRowSpacing: CGFloat = 2
    /// A handle of a two-handle slider (`CompactRangeRow`), and its track's height.
    public static let rangeThumbSize: CGFloat = 14
    public static let rangeTrackHeight: CGFloat = 4
    /// The inset of the digits inside a rounded field: a read-only number
    /// in the field column ends where the fields' digits do.
    public static let fieldTextInset: CGFloat = 5
    /// Around the panel's tab bar: the sections' side insets, so that it lines up with their rows.
    public static let tabBarInsets = EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12)
    /// The tab's content keeps at least this height when the window is low
    /// (the Information area and the buttons below it do not shrink).
    public static let minimumTabContentHeight: CGFloat = 120
    /// Width of a small state indicator at the start of a row (Framing's
    /// orientation "F"); its height follows the row's buttons.
    public static let indicatorWidth: CGFloat = 20
    /// Corner radius of that indicator's thin outline.
    public static let indicatorCornerRadius: CGFloat = 3
    /// Height of a section's title row (callout semibold), to centre what sits on it.
    public static let titleRowHeight: CGFloat = 16
    /// Inside a section, around its rows.
    public static let sectionInsets = EdgeInsets(top: 4, leading: 12, bottom: 8, trailing: 12)
}

/// VoiceOver values of a foldable title, already translated.
public struct CompactFoldTexts: Sendable, Hashable {
    public var expanded: String
    public var collapsed: String

    public init(expanded: String, collapsed: String) {
        self.expanded = expanded
        self.collapsed = collapsed
    }
}

/// Disclosure style of the panel: the whole title row is one button (chevron
/// and title), content without indentation, so that rows keep the panel grid.
public struct CompactDisclosureStyle: DisclosureGroupStyle {
    let texts: CompactFoldTexts
    let isHeader: Bool

    public init(texts: CompactFoldTexts, isHeader: Bool = false) {
        self.texts = texts
        self.isHeader = isHeader
    }

    public func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.snappy(duration: 0.15)) { configuration.$isExpanded.wrappedValue.toggle() }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(configuration.isExpanded ? 90 : 0))
                        .accessibilityHidden(true)
                    configuration.label
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityValue(configuration.isExpanded ? texts.expanded : texts.collapsed)
            .accessibilityAddTraits(isHeader ? .isHeader : [])
            if configuration.isExpanded {
                configuration.content
                    .padding(.top, CompactPanelMetrics.contentTopInset)
            }
        }
    }
}

/// A foldable section: short title, thin separator below, folded state kept
/// by the caller (the panel layout, saved between launches). When folded,
/// `summary` (already translated, may be empty) shows the section's main
/// values on the right of the title, in the secondary colour. `accessory`
/// (buttons such as Framing's Reset, and Done while cropping) sits at the
/// right end of the title row, outside the fold button; the summary stops
/// before it.
public struct CompactSection<Content: View, Accessory: View>: View {
    let title: String
    let summary: String
    let foldTexts: CompactFoldTexts
    @Binding var isExpanded: Bool
    @ViewBuilder var content: () -> Content
    @ViewBuilder var accessory: () -> Accessory
    /// Width of the accessory, measured: the title row leaves it the room.
    @State private var accessoryWidth: CGFloat = 0

    public init(_ title: String, summary: String = "", foldTexts: CompactFoldTexts, isExpanded: Binding<Bool>,
                @ViewBuilder content: @escaping () -> Content, @ViewBuilder accessory: @escaping () -> Accessory) {
        self.title = title
        self.summary = summary
        self.foldTexts = foldTexts
        _isExpanded = isExpanded
        self.content = content
        self.accessory = accessory
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            DisclosureGroup(isExpanded: $isExpanded) {
                VStack(alignment: .leading, spacing: CompactPanelMetrics.rowSpacing) {
                    content()
                }
                // Sub-groups inside the section: the same style, without the header trait.
                .disclosureGroupStyle(CompactDisclosureStyle(texts: foldTexts))
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: CompactPanelMetrics.columnSpacing) {
                    Text(title).font(.callout.weight(.semibold))
                        .layoutPriority(1)
                    if !isExpanded && !summary.isEmpty {
                        Spacer(minLength: 0)
                        Text(summary)
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                .accessibilityElement(children: .combine)
                .padding(.trailing, accessoryWidth > 0 ? accessoryWidth + CompactPanelMetrics.columnSpacing : 0)
            }
            .disclosureGroupStyle(CompactDisclosureStyle(texts: foldTexts, isHeader: true))
            // The accessory's buttons are not inside the fold button (a button in a button
            // would not take the click): laid over the title row, on its right.
            .overlay(alignment: .topTrailing) {
                HStack(spacing: CompactPanelMetrics.columnSpacing) { accessory() }
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { accessoryWidth = $0 }
                    .alignmentGuide(.top) { $0[VerticalAlignment.center] - CompactPanelMetrics.titleRowHeight / 2 }
            }
            .padding(CompactPanelMetrics.sectionInsets)
            Divider()
        }
    }
}

extension CompactSection where Accessory == EmptyView {
    public init(_ title: String, summary: String = "", foldTexts: CompactFoldTexts, isExpanded: Binding<Bool>,
                @ViewBuilder content: @escaping () -> Content) {
        self.init(title, summary: summary, foldTexts: foldTexts, isExpanded: isExpanded, content: content,
                  accessory: { EmptyView() })
    }
}

/// A choice or an action on one row: label column, then the control across
/// the remaining width, so that every menu of the panel starts at the same x
/// and ends at the same edge. The control carries its own accessibility label
/// (`CompactPopUp(label:)`); the visible label is hidden from VoiceOver to
/// avoid reading it twice. `help` is the label's tooltip only: give the
/// control its own (`CompactPopUp(help:)`), which also reaches VoiceOver.
public struct CompactControlRow<Control: View>: View {
    let label: String
    let help: String?
    @ViewBuilder var control: () -> Control

    public init(_ label: String, help: String? = nil, @ViewBuilder control: @escaping () -> Control) {
        self.label = label
        self.help = help
        self.control = control
    }

    public var body: some View {
        HStack(alignment: .center, spacing: CompactPanelMetrics.columnSpacing) {
            Text(label)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(width: CompactPanelMetrics.labelWidth, alignment: .leading)
                .help(help ?? "")
                .accessibilityHidden(true)
            control()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Content in the control column, without a label: what completes the row
/// above (the name a template gives), a warning, an action button, the
/// result of an action.
public struct CompactDetailRow<Content: View>: View {
    @ViewBuilder var content: () -> Content

    public init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    public var body: some View {
        content()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, CompactPanelMetrics.labelWidth + CompactPanelMetrics.columnSpacing)
    }
}

/// A read-only value on one row: label column, then the value. An
/// explanation goes in the tooltip, not under the row.
public struct CompactInfoRow: View {
    let label: String
    let value: String
    let help: String?

    public init(_ label: String, value: String, help: String? = nil) {
        self.label = label
        self.value = value
        self.help = help
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CompactPanelMetrics.columnSpacing) {
            Text(label)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(width: CompactPanelMetrics.labelWidth, alignment: .leading)
            Text(value)
                .monospacedDigit()
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
        .modifier(OptionalHelp(text: help))
    }
}

/// Tooltip and VoiceOver hint, only when there is a text (also `CompactRangeRow`).
struct OptionalHelp: ViewModifier {
    let text: String?

    func body(content: Content) -> some View {
        if let text {
            content.help(text).accessibilityHint(text)
        } else {
            content
        }
    }
}

/// A number on one row: label, slider, editable field, unit. A double-click
/// on the label, or the VoiceOver action, restores the default value.
public struct CompactSliderRow: View {
    /// Already translated texts.
    public struct Texts: Sendable, Hashable {
        public var label: String
        public var unit: String
        /// Name of the VoiceOver action that restores the default value.
        public var resetAction: String
        /// Tooltip of the label; it says what the double-click restores.
        public var resetHelp: String
        /// Tooltip (and VoiceOver hint) of the slider and the field: what the number is.
        public var help: String?

        public init(label: String, unit: String, resetAction: String, resetHelp: String, help: String? = nil) {
            self.label = label
            self.unit = unit
            self.resetAction = resetAction
            self.resetHelp = resetHelp
            self.help = help
        }
    }

    @Binding var value: Double
    let format: CompactValueFormat
    let texts: Texts
    /// When it changes, a value typed and not confirmed is dropped and the
    /// field shows the value again (Reset, Esc; session of 2026-11-25).
    let typingResetToken: Int
    /// Called after Return (or Enter) applied the value, once the field has
    /// let go of the keyboard; nil: the field keeps it, as before. A plain
    /// `.onSubmit` around the row cannot move the keyboard away: the field's
    /// focus state takes it back (session of 2026-11-25).
    let afterSubmit: (@MainActor () -> Void)?
    /// Called with true when a drag of the slider begins and false when it
    /// ends (lot 3b: one Undo step per drag); nil: nothing to tell.
    let onEditingChanged: (@MainActor (Bool) -> Void)?

    @State private var field = CompactFieldState()
    @FocusState private var isEditing: Bool
    @Environment(\.locale) private var locale

    public init(value: Binding<Double>, format: CompactValueFormat, texts: Texts, typingResetToken: Int = 0,
                afterSubmit: (@MainActor () -> Void)? = nil, onEditingChanged: (@MainActor (Bool) -> Void)? = nil) {
        _value = value
        self.format = format
        self.texts = texts
        self.typingResetToken = typingResetToken
        self.afterSubmit = afterSubmit
        self.onEditingChanged = onEditingChanged
    }

    public var body: some View {
        HStack(alignment: .center, spacing: CompactPanelMetrics.columnSpacing) {
            Text(texts.label)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(width: CompactPanelMetrics.labelWidth, alignment: .leading)
                .contentShape(.rect)
                .onTapGesture(count: 2, perform: reset)
                .help(texts.resetHelp)
                .accessibilityHidden(true)  // the slider and the field carry the label
            // The slider moves a position (0...1), linear or logarithmic; the field keeps the exact value.
            // A click on the knob without moving it sends its own position: ignored, so that a value
            // finer than the step (set elsewhere, finer than the step) is kept.
            Slider(value: Binding(get: { format.sliderPosition(for: value) },
                                  set: { position in
                                      guard abs(position - format.sliderPosition(for: value)) > 1e-9 else { return }
                                      value = format.value(forSliderPosition: position)
                                  }), in: 0...1) {
                Text(texts.label)
            } onEditingChanged: { editing in
                onEditingChanged?(editing)
            }
            .labelsHidden()
            .accessibilityValue(spokenValue)
            .accessibilityAction(named: texts.resetAction, reset)
            .modifier(OptionalHelp(text: texts.help))
            TextField(text: Binding(get: { field.text }, set: { field.edit($0) }), prompt: nil) {
                Text(texts.label)
            }
            .labelsHidden()
            .textFieldStyle(.roundedBorder)
            .multilineTextAlignment(.trailing)
            .monospacedDigit()
            .frame(width: CompactPanelMetrics.fieldWidth)
            .focused($isEditing)
            .onSubmit(submit)
            .accessibilityValue(spokenValue)
            .accessibilityAction(named: texts.resetAction, reset)
            .modifier(OptionalHelp(text: texts.help))
            Text(texts.unit)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(width: CompactPanelMetrics.unitWidth, alignment: .leading)
                .accessibilityHidden(true)
        }
        .onAppear { field.show(format.text(for: value, locale: locale)) }
        .onChange(of: value) { field.show(format.text(for: value, locale: locale)) }
        .onChange(of: typingResetToken) { field.show(format.text(for: value, locale: locale)) }
        .onChange(of: isEditing) { _, editing in if !editing { commit() } }
        .onDisappear(perform: commit)  // section folded or tab changed while typing
    }

    private var spokenValue: String {
        let number = format.text(for: value, locale: locale)
        return texts.unit.isEmpty ? number : number + " " + texts.unit
    }

    private func submit() {
        let wasEdited = field.isEdited
        let typed = field.commit(format: format, current: value, locale: locale, unit: texts.unit)
        if let typed { value = typed }
        guard let afterSubmit else { return }
        // Not a number: the field shows the value again and keeps the keyboard, with a beep.
        if wasEdited && typed == nil {
            NSSound.beep()
            return
        }
        isEditing = false
        DispatchQueue.main.async { afterSubmit() }
    }

    private func commit() {
        if let typed = field.commit(format: format, current: value, locale: locale, unit: texts.unit) { value = typed }
    }

    private func reset() {
        value = format.defaultValue
        field.show(format.text(for: value, locale: locale))
    }
}

extension Binding where Value == Double {
    /// An integer setting seen as a Double by a slider row; written back
    /// rounded, and only when the integer changes (a slider sends many values).
    public init(rounding source: Binding<Int>) {
        self.init(
            get: { Double(source.wrappedValue) },
            set: { newValue in
                guard newValue.isFinite, let rounded = Int(exactly: newValue.rounded()),
                      rounded != source.wrappedValue else { return }
                source.wrappedValue = rounded
            })
    }
}

extension PanelController {
    /// Expanded state of a section or sub-group, for a DisclosureGroup; saved
    /// with the panel layout.
    public func expansion(of section: PanelSection) -> Binding<Bool> {
        Binding(get: { !self.layout.isFolded(section) }, set: { self.setFolded(section, !$0) })
    }
}
