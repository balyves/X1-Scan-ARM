// SPDX-License-Identifier: MIT
import SwiftUI
import X1ScanCore

/// Develop › Conversion (lot 3a): the film type, the base used, the input
/// profile (neutral until lot 2b) and Undo Conversion. The image shown is
/// converted on the GPU; the master is never changed.
struct ConversionSection: View {
    @Bindable var model: AppModel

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
                             selection: Binding { settings.filmType } set: { model.setFilmType($0) },
                             items: FilmType.allCases.map { .init(Strings.filmType($0), $0) })
            }
            if settings.filmType.isNegative {
                CompactInfoRow(String(localized: "conversion.base", defaultValue: "Base", comment: "Develop panel label: the clear film base of a negative"),
                               value: Strings.conversionBase(settings.base?.origin, resolved: model.resolvedBase,
                                                             applied: model.activeConversion != nil),
                               help: Strings.conversionBaseHelp)
            }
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
