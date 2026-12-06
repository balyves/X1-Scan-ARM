// SPDX-License-Identifier: MIT
import SwiftUI
import X1ScanCore

/// Bottom bar: scanner state ("Virtual X1 · Ready"), preview progress,
/// estimated size of the exported file, R G B under the pointer, zoom menu.
struct StatusBarView: View {
    @Bindable var model: AppModel

    var body: some View {
        let session = model.session
        HStack(spacing: 12) {
            if session.state == .stopping || model.isOpening {
                ProgressView().controlSize(.small)  // a file being read (lot 3a): no size known in advance
                    .accessibilityLabel(Text("status.busy", comment: "VoiceOver label of the activity indicator of the status bar (stopping, or a file being read)"))
            }
            Text(statusText)
                .lineLimit(1)
                .truncationMode(.middle)  // keeps the end of a saved file's name
                .foregroundStyle(statusColor(session.state))
            if let failure = model.lastJournalFailure {
                // Lot 2: the scan journal (X1Scan-journal.csv) could not be written.
                Label {
                    Text("Journal not written", comment: "Status bar warning: the scan journal X1Scan-journal.csv could not be written")
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill").symbolRenderingMode(.multicolor)
                }
                .lineLimit(1)
                .fixedSize()  // the status text gives way (truncated in the middle), not the warning
                .foregroundStyle(.secondary)
                .help(Strings.journalFailure(failure))
                .accessibilityElement(children: .combine)
                .accessibilityValue(Strings.journalFailure(failure))
            }
            if session.state == .running {
                ProgressView(value: session.progress.fraction)
                    .frame(maxWidth: 160)
            }
            exportStatus
            if model.exportProgress == nil, model.exportDone == nil, let report = model.autoReport {
                // What Auto did (user's request of 2026-12-02), even when nothing changed.
                Label(Strings.autoReport(report), systemImage: "checkmark.circle")
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .layoutPriority(-1)
            }
            Spacer(minLength: 8)
            if let bytes = model.estimatedExportBytes {
                Text(Strings.estimatedSize(bytes))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .help(Text("Uncompressed size of the file an export would write now", comment: "Tooltip"))
            }
            if model.currentImage != nil { Densitometer(model: model).fixedSize() }  // never truncated: the other texts give way
            CompareMenu(model: model)
            ZoomComboBox(model: model, magnification: model.viewport.magnification, enabled: model.currentImage != nil)
                .frame(width: 118)
        }
        .onChange(of: model.autoReport?.serial) { _, serial in
            // Announced once per report, whatever the bar shows meanwhile.
            if serial != nil, let report = model.autoReport {
                AccessibilityNotification.Announcement(Strings.autoReport(report)).post()
            }
        }
        .font(.callout)
        .controlSize(.small)
        .padding(.horizontal, 12)
        .frame(height: 26)
        .background(.bar)
    }

    /// An export in progress (its file and a bar), then "Export done" for a
    /// few seconds with Show in Finder (lot 3a+).
    @ViewBuilder private var exportStatus: some View {
        if let progress = model.exportProgress {
            HStack(spacing: 6) {
                Text(Strings.exportingStatus(Strings.flexColorBatchFile(progress.fileName, model.flexColorBatch)))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .accessibilityHidden(true)  // the bar carries it, with its value
                ProgressView(value: progress.fraction)
                    .frame(width: 120)
                    .accessibilityLabel(Strings.exportingStatus(Strings.flexColorBatchFile(progress.fileName, model.flexColorBatch)))
            }
            .layoutPriority(-1)
        } else if let done = model.exportDone {
            HStack(spacing: 6) {
                Label(Strings.exportDoneStatus, systemImage: "checkmark.circle")
                    .lineLimit(1)
                Button(Strings.showInFinder) {
                    NSWorkspace.shared.activateFileViewerSelecting([done])
                }
                .buttonStyle(.link)
                .help(Strings.showInFinderHelp)
            }
            .fixedSize()
            .accessibilityElement(children: .contain)
            .onAppear {
                // VoiceOver hears the end of the export: the link goes after a few seconds.
                AccessibilityNotification.Announcement(Strings.exportDoneAnnouncement(done.lastPathComponent)).post()
            }
        }
    }

    /// The scanner's state, or the opened file's name while one is shown (lot 3a).
    private var statusText: String {
        if let name = model.openingName { return Strings.openingStatus(name) }
        if let opened = model.openedImage {
            let name = opened.url.lastPathComponent
            return opened.recipeProblem == nil ? Strings.openedStatus(name) : Strings.openedWithoutRecipeStatus(name)
        }
        return Strings.statusLine(model.statusLine, session: model.session, scanSave: model.lastScanSave,
                                  master: model.lastMasterSave)
    }

    private func statusColor(_ state: PreviewSession.State) -> Color {
        if model.openedImage != nil { return .primary }
        if model.statusLine.detail == .failed || model.statusLine.detail == .unavailable { return .red }
        guard model.statusLine.detail == .session else { return .primary }
        switch state {
        case .failed: return .red
        case .stopped(let outcome?) where outcome != .stoppedAndReady: return .red
        default: return .primary
        }
    }
}

/// The densitometer (lot 3c, step B; the RGB readout before): R G B under
/// the pointer as exported (the conversion, the tones and the colour), in
/// the unit of Settings > Display, then D and the film's densities. The
/// area measured is the grey pipette's (Information › Measures shows the
/// same row); the raw sensor values of the pixel are in the tooltip.
private struct Densitometer: View {
    @Bindable var model: AppModel

    var body: some View {
        let unit = model.settings.rgbUnit
        let reading = model.pointerReading
        HStack(spacing: 6) {
            if let reading {
                ForEach(0..<3, id: \.self) { channel in
                    let value = Strings.rgbValue(reading.rendered[channel], unit: unit)
                    HStack(spacing: 2) {
                        Text(Strings.channelLetter(channel))
                            .foregroundStyle([Color.red, .green, .blue][channel])
                            .font(.caption.weight(.semibold))
                        Text(value)
                            .monospacedDigit()
                            .frame(minWidth: unit == .sixteenBit ? 40 : 30, alignment: .trailing)
                    }
                    // One element per channel: "Red 149", not "R" then "149".
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Strings.channelSpoken(channel, value: value))
                }
                let densities = reading.densities.map(Strings.densityValue)
                HStack(spacing: 3) {
                    Text(Strings.densityLetter)
                        .foregroundStyle(.secondary)
                        .font(.caption.weight(.semibold))
                    Text(densities.joined(separator: " "))
                        .monospacedDigit()
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Strings.densitiesSpoken(densities))
            } else {
                Text(Strings.noPixelReading).foregroundStyle(.tertiary)
                    .accessibilityLabel(Strings.noPixelSpoken)
            }
        }
        .help(reading.map { Strings.densitometerHelp($0, unit: unit, raw: model.pixelReading?.raw) } ?? "")
    }
}

/// Before / after (lot 3c, step D), next to the zoom: the mode, Swap Sides
/// (Side by Side) and what the before shows; the same as View › Before and After.
private struct CompareMenu: View {
    @Bindable var model: AppModel

    var body: some View {
        Menu {
            // Y, shown as in View › Before and After.
            Button {
                model.cycleCompareMode()
                announceCompareMode(model.compareMode)
            } label: {
                Text(verbatim: Strings.compareNextWithKey)
            }
            Divider()
            Picker(Strings.compareMenuTitle, selection: $model.compareMode) {
                ForEach(CompareMode.allCases, id: \.self) { Text(Strings.compareModeName($0)).tag($0) }
            }
            .pickerStyle(.inline)
            .labelsHidden()
            Divider()
            Toggle(Strings.compareSwap, isOn: $model.compareSwapped)
                .disabled(model.compareMode != .sideBySide)
            Divider()
            // Buttons, not a picker: the check follows what the before shows (without a
            // conversion, the image as scanned), and the base conversion is disabled there.
            ForEach(BeforeSource.allCases, id: \.self) { source in
                Button {
                    model.beforeSource = source
                } label: {
                    let name = source == .original
                        ? Strings.beforeOriginalItem(negativeConverted: model.baseConversionAvailable)
                        : Strings.beforeSourceName(source)
                    if model.beforeShown == source {
                        Label(name, systemImage: "checkmark")
                    } else {
                        Text(name)
                    }
                }
                .disabled(source == .baseConversion && !model.baseConversionAvailable)
                .help(source == .baseConversion && !model.baseConversionAvailable ? Strings.baseConversionNeedsConversion : "")
            }
        } label: {
            Label(Strings.compareModeName(model.compareMode), systemImage: "rectangle.split.2x1")
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .disabled(model.currentImage == nil)
        .help(Strings.tooltip(.compareMenu))
        .accessibilityLabel(Strings.compareMenuTitle)
        .accessibilityValue(Strings.compareModeName(model.compareMode))
    }
}

