// SPDX-License-Identifier: MIT
import AppKit
import SwiftUI
import X1ScanCore

/// Settings › Develop (lot 3b): Auto's percentiles, an advanced setting.
/// Auto (Develop › Tones) and every first conversion take them; a change
/// measures the image shown again at once (user's request of 2026-12-02),
/// other recipes keep the values they were rendered with.
struct DevelopSettingsForm: View {
    @Bindable var model: AppModel
    private var settings: AppSettings { model.settings }

    /// Each field goes through the model: the image shown is measured again.
    private var black: Binding<Double> {
        Binding(get: { model.settings.autoBlackPercentile },
                set: { model.setAutoPercentiles(black: $0, white: model.settings.autoWhitePercentile,
                                                actionName: Strings.settingsAutoAction) })
    }
    private var white: Binding<Double> {
        Binding(get: { model.settings.autoWhitePercentile },
                set: { model.setAutoPercentiles(black: model.settings.autoBlackPercentile, white: $0,
                                                actionName: Strings.settingsAutoAction) })
    }

    var body: some View {
        Form {
            Section {
                percentField(Strings.settingsAutoBlack, value: black,
                             range: AppSettings.blackPercentileRange)
                percentField(Strings.settingsAutoWhite, value: white,
                             range: AppSettings.whitePercentileRange)
                HStack {
                    Spacer()
                    Button(Strings.settingsAutoDefaults) {
                        model.setAutoPercentiles(black: ConversionSettings.defaultBlackPercentile,
                                                 white: ConversionSettings.defaultWhitePercentile,
                                                 actionName: Strings.settingsAutoAction)
                    }
                    .disabled(settings.autoBlackPercentile == ConversionSettings.defaultBlackPercentile
                              && settings.autoWhitePercentile == ConversionSettings.defaultWhitePercentile)
                }
            } header: {
                Text(Strings.settingsAutoSection)
            } footer: {
                Text(Strings.settingsAutoNote)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // Lot 4: an old 3F's FlexColor settings, taken when it is opened.
            Section {
                Picker(Strings.settingsFlexColorReprise, selection: Binding {
                    model.settings.flexColorReprise
                } set: { model.settings.flexColorReprise = $0 }) {
                    ForEach(FlexColorRepriseSetting.allCases, id: \.self) { choice in
                        Text(Strings.settingsFlexColorChoice(choice)).tag(choice)
                    }
                }
                .help(Strings.settingsFlexColorNote)
            } header: {
                Text(Strings.settingsFlexColorSection)
            } footer: {
                Text(Strings.settingsFlexColorNote)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .formStyle(.grouped)
    }

    /// A share of pixels typed in percent, kept as a fraction.
    private func percentField(_ label: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        PercentField(label: label, value: value, range: range)
    }
}

/// A percentage read with the panel's rule (`CompactValueFormat`): comma or
/// full stop, spaces ignored, "%" accepted at the end; clamped to its range
/// and shown again as applied: Return, leaving the field, or leaving the
/// window (user's tests of 2026-12-02: a value typed, then Auto clicked in
/// the main window, was never applied, the field keeping its focus).
private struct PercentField: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>

    @State private var text = ""
    @FocusState private var isEditing: Bool
    @Environment(\.locale) private var locale

    private var format: CompactValueFormat {
        CompactValueFormat(range: range.lowerBound * 100...range.upperBound * 100,
                           defaultValue: min(max(value * 100, range.lowerBound * 100), range.upperBound * 100),
                           step: 0.001, fractionDigits: 3)
    }

    /// The value as shown: up to three decimals, no trailing zeros.
    private func shown() -> String {
        (value * 100).formatted(.number.precision(.fractionLength(0...3)).grouping(.never).locale(locale))
    }

    var body: some View {
        let low = "\((range.lowerBound * 100).formatted(.number.grouping(.never).locale(locale)))\u{00A0}%"
        let high = "\((range.upperBound * 100).formatted(.number.grouping(.never).locale(locale)))\u{00A0}%"
        LabeledContent(label) {
            HStack(spacing: 4) {
                TextField(label, text: $text)
                    .labelsHidden()
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                    .frame(width: 70)
                    .focused($isEditing)
                    .onSubmit(apply)
                    .accessibilityValue(Text(verbatim: "\(shown())\u{00A0}%"))
                Text(verbatim: "%")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
        }
        .help(Strings.settingsPercentRange(low, high))
        .onAppear { text = shown() }
        .onChange(of: value) { text = shown() }
        .onChange(of: isEditing) { _, editing in if !editing { apply() } }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in
            if isEditing { apply() }
        }
    }

    private func apply() {
        // Only a value typed: leaving the field untouched changes nothing (x1-ui, 2026-12-02).
        if text != shown(), let typed = format.value(parsing: text, unit: "%"), typed / 100 != value { value = typed / 100 }
        text = shown()  // the value applied, or again the value when the text is not a number
    }
}
