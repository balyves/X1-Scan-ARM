// SPDX-License-Identifier: MIT
import SwiftUI
import X1ScanCore

/// Develop › Conversion (lot 3a): the film type, the base used, the input
/// profile (neutral until lot 2b) and Undo Conversion. The image shown is
/// converted on the GPU; the master is never changed.
struct ConversionSection: View {
    @Bindable var model: AppModel

    /// The analysis margin, in percent of the frame (lot 3a, step E).
    private static let marginFormat = CompactValueFormat(
        range: ConversionSettings.marginRange.lowerBound * 100...ConversionSettings.marginRange.upperBound * 100,
        defaultValue: ConversionSettings.defaultMargin * 100, step: 0.5, fractionDigits: 1)

    /// The roll button's tooltip: what it does, or why it is disabled.
    private var rollHelp: String {
        if model.currentRoll.isEmpty { return Strings.applyBaseToRollNoRollHelp }
        if model.activeConversion == nil || model.resolvedBase == nil { return Strings.applyBaseToRollNoConversionHelp }
        return Strings.applyBaseToRollHelp(model.currentRoll)
    }

    var body: some View {
        let settings = model.conversionSettings
        let film = String(localized: "conversion.film", defaultValue: "Film", comment: "Develop panel label: film type of the conversion")
        VStack(alignment: .leading, spacing: CompactPanelMetrics.rowSpacing) {
            if model.currentImage == nil {
                CompactDetailRow {
                    Text(Strings.conversionEmpty)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            CompactControlRow(film, help: Strings.conversionFilmHelp) {
                CompactPopUp(film, help: Strings.conversionFilmHelp,
                             selection: Binding { model.filmType } set: { model.setFilmType($0) },
                             items: FilmType.allCases.map { .init(Strings.filmType($0), $0) })
            }
            // FlexColor's levels use no base (lot 4): its row and the roll's button hidden then.
            if model.filmType.isNegative && !model.usesFlexColorLevels {
                CompactInfoRow(String(localized: "conversion.base", defaultValue: "Base", comment: "Develop panel label: the clear film base of a negative"),
                               value: Strings.conversionBase(settings.base?.origin, resolved: model.resolvedBase,
                                                             applied: model.activeConversion != nil),
                               help: Strings.conversionBaseHelp)
                CompactDetailRow {
                    Button(Strings.applyBaseToRoll) { model.applyBaseToRoll() }
                        .disabled(!model.canApplyBaseToRoll)
                        .help(rollHelp)  // also on a disabled button: why it is disabled
                }
            }
            FlexColorRows(model: model)
            CompactSliderRow(
                value: Binding { settings.analysisMargin * 100 } set: { model.setAnalysisMargin($0 / 100) },
                format: Self.marginFormat,
                texts: Strings.sliderRow(label: String(localized: "conversion.margin", defaultValue: "Margin",
                                                       comment: "Develop panel label: analysis margin of the automatic measures"),
                                         unit: "%", format: Self.marginFormat, help: Strings.conversionMarginHelp))
            CompactInfoRow(String(localized: "conversion.profile", defaultValue: "Profile", comment: "Develop panel label: input profile of the scanner"),
                           value: Strings.conversionNeutralProfile, help: Strings.conversionProfileHelp)
            CompactDetailRow {
                Button(settings.enabled && model.recipe.conversion != nil ? Strings.undoConversion : Strings.applyConversion) {
                    model.setConversionEnabled(!(settings.enabled && model.recipe.conversion != nil))
                }
                .help(settings.enabled && model.recipe.conversion != nil ? Strings.undoConversionHelp : Strings.applyConversionHelp)
                .disabled(model.currentImage == nil)
            }
        }
    }
}

/// Develop › Conversion › FlexColor (lot 4, step B): the levels taken from a
/// 3F, their switch and Reset, and the settings not reproduced. Shown only
/// when the recipe holds something from FlexColor.
private struct FlexColorRows: View {
    @Bindable var model: AppModel

    var body: some View {
        let heritage = model.flexColorHeritage
        if let levels = model.flexColorLevels {
            CompactControlRow(Strings.flexColorLabel, help: Strings.flexColorLevelsHelp) {
                HStack(spacing: CompactPanelMetrics.columnSpacing) {
                    Toggle(Strings.flexColorLevels, isOn: Binding { levels.enabled } set: { model.setFlexColorLevelsEnabled($0) })
                        .help(Strings.flexColorLevelsHelp)
                        .accessibilityLabel(Strings.flexColorLevelsName)
                    Spacer(minLength: 0)
                    Button { model.resetFlexColorLevels(actionName: Strings.flexColorReset) } label: { Image(AppIcon.reset) }
                        .buttonStyle(.bordered)
                        .help(Strings.flexColorResetHelp)
                        .accessibilityLabel(Strings.flexColorReset)
                }
            }
            let help = Strings.flexColorPointsHelp(heritage?.name)
            CompactInfoRow(Strings.flexColorBlackWhite, value: Strings.flexColorBlackWhiteValue(levels), help: help)
            CompactInfoRow(Strings.flexColorGrey, value: Strings.flexColorGreyValue(levels), help: help)
        }
        if let notes = heritage?.notApplied, !notes.isEmpty {
            CompactDetailRow {
                Text(Strings.flexColorNotApplied(notes))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .help(Strings.flexColorNotAppliedHelp(notes))
            }
        }
    }
}
