// SPDX-License-Identifier: MIT
import SwiftUI
import X1ScanCore

/// Develop › Colour (lot 3b, step D2): the C/M/Y balance of the range
/// chosen (Global, Highlights, Midtones, Shadows), in printer points, and
/// the saturation. Applied after the tones, on the GPU, for the screen and
/// the export; every change undone by ⌘Z, a slider drag in one step.
struct ColorSection: View {
    @Bindable var model: AppModel

    /// ±20 points by whole points; a tenth set elsewhere is shown.
    private static let pointsFormat = CompactValueFormat(range: DevelopRanges.points, defaultValue: 0, step: 1,
                                                         fractionDigits: 0, finerFractionDigits: 1)
    private static let saturationFormat = CompactValueFormat(range: DevelopRanges.slider, defaultValue: 0, step: 1)

    var body: some View {
        let range = model.colorRange
        VStack(alignment: .leading, spacing: CompactPanelMetrics.rowSpacing) {
            if model.activeConversion == nil {
                CompactDetailRow {
                    Text(Strings.colorNeedsConversion)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Group {
                let label = Strings.colorBalance
                CompactControlRow(label, help: Strings.colorBalanceHelp) {
                    CompactPopUp(label, help: Strings.colorBalanceHelp,
                                 selection: Binding { model.colorRange } set: { model.colorRange = $0 },
                                 items: ColorRange.allCases.map { .init(Strings.colorRangeName($0), $0) })
                }
                points(\.cyan, range: range, label: Strings.colorCyan, help: Strings.colorCyanHelp)
                points(\.magenta, range: range, label: Strings.colorMagenta, help: Strings.colorMagentaHelp)
                points(\.yellow, range: range, label: Strings.colorYellow, help: Strings.colorYellowHelp)
                slider(label: Strings.colorSaturation, help: Strings.colorSaturationHelp)
            }
            .disabled(model.activeConversion == nil)
        }
    }

    /// One printer colour of the range shown, named after the range in Undo ("Cyan (Shadows)").
    private func points(_ key: WritableKeyPath<PrinterPoints, Double>, range: ColorRange, label: String,
                        help: String) -> some View {
        let action = Strings.colorChangeAction(label, range: range)
        return CompactSliderRow(
            value: Binding {
                model.colorSettings[range][keyPath: key]
            } set: { value in
                var color = model.colorSettings
                color[range][keyPath: key] = value
                color[range].clampValues()
                model.setColor(color, actionName: action)
            },
            format: Self.pointsFormat,
            texts: Strings.sliderRow(label: label, unit: Strings.pointsUnit, format: Self.pointsFormat, help: help),
            // Another range chosen: a value typed and not confirmed is dropped, never applied to it.
            typingResetToken: ColorRange.allCases.firstIndex(of: range) ?? 0,
            onEditingChanged: { editing in
                if editing { model.beginDevelopGesture() } else { model.endDevelopGesture(actionName: action) }
            })
    }

    private func slider(label: String, help: String) -> some View {
        let action = Strings.toneChangeAction(label)
        return CompactSliderRow(
            value: Binding {
                model.colorSettings.saturation
            } set: { value in
                var color = model.colorSettings
                color.saturation = value
                model.setColor(color, actionName: action)
            },
            format: Self.saturationFormat,
            texts: Strings.sliderRow(label: label, unit: "", format: Self.saturationFormat, help: help),
            onEditingChanged: { editing in
                if editing { model.beginDevelopGesture() } else { model.endDevelopGesture(actionName: action) }
            })
    }
}

/// The Colour title row: the grey pipette (the tool, as in the tool column;
/// lot 3b, step D3), and Reset (every colour setting to neutral), undone by ⌘Z.
struct ColorHeaderButtons: View {
    @Bindable var model: AppModel

    var body: some View {
        Button { model.tools.selected = .greyPipette } label: { Image(AppIcon.greyPipette) }
            .buttonStyle(.bordered)
            .disabled(!model.greyPipetteAvailable || model.tools.selected == .greyPipette)
            .help(Strings.tooltip(.greyPipetteTool))
            .accessibilityLabel(Strings.toolName(.greyPipette))
        Button { model.setColor(.neutral, actionName: Strings.colorResetAction) } label: { Image(AppIcon.reset) }
            .buttonStyle(.bordered)
            .disabled(model.colorSettings.isNeutral || model.activeConversion == nil)
            .help(Strings.colorResetHelp)
            .accessibilityLabel(Strings.colorReset)
    }
}
