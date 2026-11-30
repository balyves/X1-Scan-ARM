// SPDX-License-Identifier: MIT
import SwiftUI
import X1ScanCore

/// Settings › Develop (lot 3b): Auto's percentiles, an advanced setting.
/// Auto (Develop › Tones) and every first conversion take them; a recipe
/// keeps the values it was rendered with.
struct DevelopSettingsForm: View {
    @Bindable var settings: AppSettings

    var body: some View {
        Form {
            Section {
                percentField(Strings.settingsAutoBlack, value: $settings.autoBlackPercentile,
                             range: AppSettings.blackPercentileRange)
                percentField(Strings.settingsAutoWhite, value: $settings.autoWhitePercentile,
                             range: AppSettings.whitePercentileRange)
                HStack {
                    Spacer()
                    Button(Strings.settingsAutoDefaults) {
                        settings.autoBlackPercentile = ConversionSettings.defaultBlackPercentile
                        settings.autoWhitePercentile = ConversionSettings.defaultWhitePercentile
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
/// and shown again as applied, Return or leaving the field.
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
                    .accessibilityValue("\(shown()) %")
                Text(verbatim: "%")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
        }
        .help(Strings.settingsPercentRange(low, high))
        .onAppear { text = shown() }
        .onChange(of: value) { text = shown() }
        .onChange(of: isEditing) { _, editing in if !editing { apply() } }
    }

    private func apply() {
        if let typed = format.value(parsing: text, unit: "%") { value = typed / 100 }
        text = shown()  // the value applied, or again the value when the text is not a number
    }
}
