// SPDX-License-Identifier: MIT
import SwiftUI
import X1ScanCore

/// The film fields (lot 2c, step B), 280 pt wide: film, ISO, developer and
/// push/pull, camera, lens, roll and frame, the day of the shot. Used by the
/// Metadata tool, Settings › Metadata and File › Edit Metadata of Files….
struct FilmFieldsSection: View {
    @Binding var film: FilmFields
    /// The frame field; off in the batch, which numbers the frames itself.
    var showsFrame = true

    static let width: CGFloat = 280
    static let labelWidth: CGFloat = 84
    static let shortField: CGFloat = 72

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 6, verticalSpacing: 6) {
            row(Strings.filmFieldFilm, help: Strings.filmFieldFilmHelp) {
                TextField(Strings.filmFieldBrand, text: $film.brand, prompt: Text(Strings.filmFieldBrand))
                    .frame(width: 84)
                    .accessibilityLabel(Strings.filmFieldFilmBrandAccessibility)
                TextField(Strings.filmFieldStock, text: $film.stock, prompt: Text(Strings.filmFieldStock))
                    .accessibilityLabel(Strings.filmFieldStockAccessibility)
            }
            row(Strings.filmFieldISO, help: Strings.filmFieldISOHelp) {
                numberField(Strings.filmFieldBoxSpeed, accessibility: Strings.filmFieldBoxSpeedAccessibility,
                            value: $film.boxSpeed, range: FilmFields.speedRange)
                numberField(Strings.filmFieldExposureIndex, accessibility: Strings.filmFieldExposureIndexAccessibility,
                            value: $film.exposureIndex, range: FilmFields.speedRange)
                Spacer(minLength: 0)
            }
            row(Strings.filmFieldDeveloper, help: Strings.filmFieldDeveloperHelp) {
                TextField(Strings.filmFieldDeveloper, text: $film.developer, prompt: Text(Strings.filmFieldDeveloperPrompt))
                    .accessibilityLabel(Strings.filmFieldDeveloper)
                Picker(Strings.filmFieldPushPull, selection: $film.pushPull) {
                    Text(verbatim: "—").tag(Int?.none).accessibilityLabel(Strings.filmFieldNotGiven)
                    ForEach(Array(FilmFields.pushPullRange.reversed()), id: \.self) { stops in
                        Text(Strings.filmFieldStops(stops)).tag(Optional(stops))
                    }
                }
                .labelsHidden()
                .frame(width: 64)
                .help(Strings.filmFieldPushPullHelp)
                .accessibilityLabel(Strings.filmFieldPushPull)
            }
            row(Strings.filmFieldCamera, help: Strings.filmFieldCameraHelp) {
                TextField(Strings.filmFieldMake, text: $film.cameraMake, prompt: Text(Strings.filmFieldMake))
                    .frame(width: 84)
                    .accessibilityLabel(Strings.filmFieldCameraMakeAccessibility)
                TextField(Strings.filmFieldModel, text: $film.cameraModel, prompt: Text(Strings.filmFieldModel))
                    .accessibilityLabel(Strings.filmFieldCameraModelAccessibility)
            }
            row(Strings.filmFieldLens, help: Strings.filmFieldLensHelp) {
                TextField(Strings.filmFieldLens, text: $film.lens).accessibilityLabel(Strings.filmFieldLens)
            }
            row(Strings.filmFieldRoll, help: Strings.filmFieldRollHelp) {
                TextField(Strings.filmFieldRoll, text: $film.roll).accessibilityLabel(Strings.filmFieldRoll)
                if showsFrame {
                    Text(Strings.filmFieldFrame).foregroundStyle(.secondary).accessibilityHidden(true)
                    TextField(Strings.filmFieldFrame, text: $film.frame)
                        .frame(width: 44)
                        .help(Strings.filmFieldFrameHelp)
                        .accessibilityLabel(Strings.filmFieldFrame)
                }
            }
            row(Strings.filmFieldShotDate, help: Strings.filmFieldShotDateHelp) {
                shotDate
                Spacer(minLength: 0)
            }
        }
        .textFieldStyle(.roundedBorder)
        .frame(width: Self.width, alignment: .leading)
    }

    private func row(_ label: String, help: String, @ViewBuilder content: () -> some View) -> some View {
        GridRow {
            Text(label)
                .lineLimit(1)
                .frame(width: Self.labelWidth, alignment: .leading)
                .help(help)
                .accessibilityHidden(true)  // each field says its own name
            HStack(spacing: 6) { content() }
                .help(help)
        }
    }

    /// A whole number within `range`, or empty; applied at each keystroke.
    private func numberField(_ label: String, accessibility: String, value: Binding<Int?>,
                             range: ClosedRange<Int>) -> some View {
        TextField(label, text: Binding {
            value.wrappedValue.map(String.init) ?? ""
        } set: { text in
            let digits: String = text.filter(\.isNumber)
            guard let typed: Int = Int(digits.prefix(6)) else {
                value.wrappedValue = nil
                return
            }
            let bounded: Int = min(max(typed, range.lowerBound), range.upperBound)
            value.wrappedValue = bounded
        }, prompt: Text(label))
        .monospacedDigit()
        .frame(width: Self.shortField)
        .accessibilityLabel(accessibility)
    }

    /// The day of the shot (UTC, as written), or a button to give it; × removes it.
    @ViewBuilder private var shotDate: some View {
        if let day = FilmFields.day(from: film.shotDate) {
            DatePicker(Strings.filmFieldShotDate, selection: Binding { day } set: { film.shotDate = FilmFields.text(of: $0) },
                       displayedComponents: .date)
                .labelsHidden()
                .datePickerStyle(.field)
                .environment(\.timeZone, TimeZone(identifier: "UTC") ?? .current)
                .accessibilityLabel(Strings.filmFieldShotDate)
            Button {
                film.shotDate = ""
            } label: {
                Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
            }
            .buttonStyle(.plain)
            .help(Strings.filmFieldShotDateClear)
            .accessibilityLabel(Strings.filmFieldShotDateClear)
        } else {
            Button(Strings.filmFieldShotDateAdd) {
                film.shotDate = FilmFields.text(of: Self.today)
            }
            .help(Strings.filmFieldShotDateAddHelp)
        }
    }

    /// Today as a UTC day: the local calendar day, written as such.
    private static var today: Date {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC") ?? .current
        return utc.date(from: parts) ?? Date()
    }
}
