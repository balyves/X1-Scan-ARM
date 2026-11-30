// SPDX-License-Identifier: MIT
import SwiftUI
import X1ScanCore

/// Develop › Tones (lot 3b, step B2): exposure, the named rendering, density,
/// contrast, highlights, shadows, whites, blacks, midtones. Applied after
/// the conversion, on the GPU, for the screen and the export; every change
/// is undone by ⌘Z, a slider drag in one step.
struct ToneSection: View {
    @Bindable var model: AppModel

    private static let exposureFormat = CompactValueFormat(range: DevelopRanges.exposure, defaultValue: 0,
                                                           step: 0.05, fractionDigits: 2)
    private static let densityFormat = CompactValueFormat(range: DevelopRanges.density, defaultValue: 0,
                                                          step: 0.01, fractionDigits: 2)
    private static let sliderFormat = CompactValueFormat(range: DevelopRanges.slider, defaultValue: 0, step: 1)

    var body: some View {
        let tones = model.toneSettings
        VStack(alignment: .leading, spacing: CompactPanelMetrics.rowSpacing) {
            if model.activeConversion == nil {
                CompactDetailRow {
                    Text(Strings.tonesNeedConversion)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Group {
                slider(\.exposure, format: Self.exposureFormat, label: Strings.toneExposure, unit: Strings.stopsUnit,
                       help: Strings.toneExposureHelp)
                RenderingRow(model: model, rendering: tones.rendering)
                slider(\.density, format: Self.densityFormat, label: Strings.toneDensity, unit: "D",
                       help: Strings.toneDensityHelp)
                slider(\.contrast, format: Self.sliderFormat, label: Strings.toneContrast, unit: "",
                       help: Strings.toneContrastHelp)
                slider(\.highlights, format: Self.sliderFormat, label: Strings.toneHighlights, unit: "",
                       help: Strings.toneHighlightsHelp)
                slider(\.shadows, format: Self.sliderFormat, label: Strings.toneShadows, unit: "",
                       help: Strings.toneShadowsHelp)
                slider(\.whites, format: Self.sliderFormat, label: Strings.toneWhites, unit: "",
                       help: Strings.toneWhitesHelp)
                slider(\.blacks, format: Self.sliderFormat, label: Strings.toneBlacks, unit: "",
                       help: Strings.toneBlacksHelp)
                slider(\.midtones, format: Self.sliderFormat, label: Strings.toneMidtones, unit: "",
                       help: Strings.toneMidtonesHelp(gamma: pow(2, tones.midtones / 100)))
            }
            .disabled(model.activeConversion == nil)
        }
    }

    /// A tone slider: each change undone by ⌘Z, a drag in one step, named after the row.
    private func slider(_ key: WritableKeyPath<ToneSettings, Double>, format: CompactValueFormat,
                        label: String, unit: String, help: String) -> some View {
        let action = Strings.toneChangeAction(label)
        return CompactSliderRow(
            value: Binding {
                model.toneSettings[keyPath: key]
            } set: { value in
                var tones = model.toneSettings
                tones[keyPath: key] = value
                model.setTones(tones, actionName: action)
            },
            format: format,
            texts: Strings.sliderRow(label: label, unit: unit, format: format, help: help),
            onEditingChanged: { editing in
                if editing { model.beginDevelopGesture() } else { model.endDevelopGesture(actionName: action) }
            })
    }
}

/// The named rendering: a menu, and ‹ › to go to the previous or next one
/// without opening it (user's brief of lot 3b).
private struct RenderingRow: View {
    @Bindable var model: AppModel
    let rendering: ToneRendering

    var body: some View {
        let label = Strings.toneRendering
        CompactControlRow(label, help: Strings.toneRenderingHelp) {
            HStack(spacing: CompactPanelMetrics.columnSpacing) {
                CompactPopUp(label, help: Strings.toneRenderingHelp,
                             selection: Binding { model.toneSettings.rendering } set: { set($0) },
                             items: ToneRendering.allCases.map { .init(Strings.toneRenderingName($0), $0) })
                Button { set(rendering.previous) } label: { Image(systemName: "chevron.left") }
                    .buttonStyle(.bordered)
                    .help(Strings.toneRenderingPreviousHelp)
                    .accessibilityLabel(Strings.toneRenderingPrevious)
                Button { set(rendering.next) } label: { Image(systemName: "chevron.right") }
                    .buttonStyle(.bordered)
                    .help(Strings.toneRenderingNextHelp)
                    .accessibilityLabel(Strings.toneRenderingNext)
            }
        }
    }

    private func set(_ value: ToneRendering) {
        var tones = model.toneSettings
        tones.rendering = value
        model.setTones(tones, actionName: Strings.toneChangeAction(Strings.toneRendering))
    }
}

/// The Tones title row: Auto, and Reset (the section's settings back to
/// neutral); both undone by ⌘Z in one step.
struct ToneHeaderButtons: View {
    @Bindable var model: AppModel

    var body: some View {
        Button(Strings.toneAuto) { model.autoTones(actionName: Strings.toneAutoAction) }
            .buttonStyle(.bordered)
            .disabled(model.activeConversion == nil)
            .help(Strings.toneAutoHelp)
        Button { model.setTones(.neutral, actionName: Strings.toneResetAction) } label: { Image(AppIcon.reset) }
            .buttonStyle(.bordered)
            .disabled(model.toneSettings.isNeutral || model.activeConversion == nil)
            .help(Strings.toneResetHelp)
            .accessibilityLabel(Strings.toneReset)
    }
}
