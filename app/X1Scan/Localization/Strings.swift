// SPDX-License-Identifier: MIT
import Foundation
import X1Image
import X1Preview
import X1Protocol
import X1ScanCore

/// User-facing text for the typed states of X1ScanCore. The core never
/// produces interface text; every translatable string lives in this target's
/// String Catalog (Localizable.xcstrings, English and French).
enum Strings {
    /// Texts of a compact slider row: label and unit as given, the reset
    /// action, and a tooltip with the default value and its unit.
    static func sliderRow(label: String, unit: String, format: CompactValueFormat,
                          help: String? = nil) -> CompactSliderRow.Texts {
        let defaultValue = format.text(for: format.defaultValue, locale: .current)
        // No-break space: the value and its unit stay on one line.
        let defaultText = unit.isEmpty ? defaultValue : "\(defaultValue)\u{00A0}\(unit)"
        return CompactSliderRow.Texts(
            label: label,
            unit: unit,
            resetAction: String(localized: "Reset to Default", comment: "VoiceOver action of a panel slider row"),
            resetHelp: String(localized: "Double-click to reset to \(defaultText)",
                              comment: "Tooltip of a panel slider row label; the default value with its unit"),
            help: help)
    }

    /// VoiceOver values of a foldable panel title.
    static var foldTexts: CompactFoldTexts {
        CompactFoldTexts(expanded: String(localized: "Expanded", comment: "Palette state"),
                         collapsed: String(localized: "Collapsed", comment: "Palette state"))
    }

    static func toolName(_ tool: Tool) -> String {
        switch tool {
        case .hand: String(localized: "tool.hand", defaultValue: "Hand", comment: "Tool: move the image")
        case .zoom: String(localized: "tool.zoom", defaultValue: "Zoom", comment: "Tool: magnifier (not the window zoom)")
        case .crop: String(localized: "tool.crop", defaultValue: "Crop", comment: "Tool: framing rectangle")
        case .straighten: String(localized: "tool.straighten", defaultValue: "Straightening Rule",
                                 comment: "Tool: draw a line along what should be horizontal or vertical")
        case .basePipette: String(localized: "tool.basePipette", defaultValue: "Base Pipette",
                                  comment: "Tool: measures the clear film base of a negative (Develop › Conversion)")
        case .greyPipette: String(localized: "tool.greyPipette", defaultValue: "Grey Pipette",
                                  comment: "Tool: a click on what should be neutral grey sets Develop › Colour's balance")
        }
    }

    static func source(_ source: ScannerSourceKind) -> String {
        switch source {
        case .virtual: String(localized: "Virtual X1", comment: "Scanner source")
        case .real: String(localized: "Real X1", comment: "Scanner source")
        }
    }

    static func phase(_ phase: PreviewPhase) -> String {
        switch phase {
        case .initialisation: String(localized: "Initialising", comment: "Preview phase")
        case .calibration: String(localized: "Calibrating", comment: "Preview phase")
        case .references: String(localized: "Reading references", comment: "Preview phase: white and dark references")
        case .focus: String(localized: "Focusing", comment: "Scan phase: the 400-line step before the image")
        // Not shown today: sessionStatus shows "Preview: n of m lines" for this phase.
        case .scanning: String(localized: "Reading the image", comment: "Preview phase: image lines are read")
        case .finishing: String(localized: "Finishing", comment: "Preview phase")
        }
    }

    static func previewBlock(_ block: ToolbarState.PreviewBlock) -> String {
        switch block {
        case .realScannerReadOnly:
            String(localized: "Preview on the real X1 is not allowed yet: only reads (identity, state, counters) are.",
                   comment: "Why Preview is disabled")
        case .virtualScannerUnavailable:
            String(localized: "The virtual X1 could not be loaded.", comment: "Why Preview is disabled")
        case .busy:
            String(localized: "A preview is in progress.", comment: "Why Preview is disabled")
        }
    }

    /// Under the panel's buttons and in their tooltip.
    static func previewBlockShort(_ block: ToolbarState.PreviewBlock) -> String {
        switch block {
        case .realScannerReadOnly:
            String(localized: "Preview on the real X1 is not available yet: choose the virtual X1 in Settings.",
                   comment: "Why Preview is disabled, under the panel's buttons")
        case .virtualScannerUnavailable, .busy:
            previewBlock(block)
        }
    }

    /// Status line of the window.
    @MainActor
    static func sessionStatus(_ session: PreviewSession, scanSave: Result<URL, ExportError>? = nil,
                              master: MasterSave? = nil) -> String {
        if session.kind == .scan { return scanStatus(session, save: scanSave, master: master) }
        switch session.state {
        case .idle:
            return String(localized: "Ready", comment: "Status")
        case .running:
            guard let phase = session.progress.phase else { return String(localized: "Starting", comment: "Status") }
            if phase == .scanning {
                // A scan has its own texts (scanStatus).
                return String(localized: "Preview: \(session.progress.linesReceived) of \(session.progress.linesExpected) lines",
                              comment: "Status while the preview reads the image lines")
            }
            return Self.phase(phase)
        case .stopping:
            return String(localized: "Stopping…", comment: "Status while the stop sequence runs")
        case .finished:
            return String(localized: "Preview complete", comment: "Status")
        case .stopped(let outcome):
            guard let outcome else { return String(localized: "Preview stopped", comment: "Status, stopped before SCAN") }
            return emergencyStop(outcome)
        case .failed:
            return String(localized: "Preview stopped after an anomaly", comment: "Status")
        }
    }

    /// Status line of the window during and after a scan.
    @MainActor
    /// `master`: what the save wrote; a master left unlocked or a raw TIFF
    /// asked for and not written is said in the status.
    static func scanStatus(_ session: PreviewSession, save: Result<URL, ExportError>?,
                           master: MasterSave? = nil) -> String {
        let progress = session.progress
        switch session.state {
        case .idle:
            return String(localized: "Ready", comment: "Status")
        case .running:
            switch progress.phase {
            case nil:
                return String(localized: "Starting", comment: "Status")
            case .focus?:
                return String(localized: "Focusing: \(progress.focusLinesReceived) of \(progress.focusLinesExpected) lines",
                              comment: "Status while the scan reads the 400-line step")
            case .references?:
                return String(localized: "White and black references", comment: "Status while the scan reads its white and black reference lines")
            case .scanning?, .finishing?:
                return String(localized: "Image: \(progress.linesReceived) of \(progress.linesExpected) lines",
                              comment: "Status while the scan reads the image lines")
            case let phase?:
                return Self.phase(phase)
            }
        case .stopping:
            return String(localized: "Stopping…", comment: "Status while the stop sequence runs")
        case .finished:
            switch save {
            case .success(let url)?:
                let name = url.lastPathComponent
                let unlocked = master.map { !$0.locked } ?? false
                let tiffFailed: Bool = if case .failure? = master?.rawTIFF { true } else { false }
                switch (unlocked, tiffFailed) {
                case (true, true):
                    return String(localized: "Scan complete: \(name), not locked, raw TIFF not saved",
                                  comment: "Status: master saved but the volume refused the lock, and the raw TIFF asked for in Settings could not be written")
                case (true, false):
                    return String(localized: "Scan complete: \(name), not locked",
                                  comment: "Status: master saved but the volume refused the lock (Finder Locked)")
                case (false, true):
                    return String(localized: "Scan complete: \(name), raw TIFF not saved",
                                  comment: "Status: master saved; the raw TIFF asked for in Settings could not be written")
                case (false, false):
                    return String(localized: "Scan complete: \(name)", comment: "Status, with the file saved")
                }
            case .failure?:
                return String(localized: "Scan complete, not saved", comment: "Status: the master could not be written")
            case nil:
                return String(localized: "Scan complete", comment: "Status")
            }
        case .stopped(let outcome):
            guard let outcome else { return String(localized: "Scan stopped", comment: "Status, stopped before SCAN") }
            return emergencyStop(outcome)
        case .failed:
            return String(localized: "Scan stopped after an anomaly", comment: "Status")
        }
    }

    /// Why Scan is disabled (tooltip).
    static func scanBlock(_ block: ToolbarState.ScanBlock) -> String {
        switch block {
        case .busy:
            String(localized: "A preview or scan is in progress.", comment: "Why Scan is disabled")
        case .noScanCapture:
            String(localized: "The captured scan could not be loaded.", comment: "Why Scan is disabled")
        case .noExportFolder:
            String(localized: "Choose an export folder first: the scan is saved there.", comment: "Why Scan is disabled")
        case .realScanDisabled:
            String(localized: "Scanning on the real X1 is not enabled.", comment: "Why Scan is disabled")
        case .needsCompletePreview:
            String(localized: "Run a complete real preview first.", comment: "Why Scan is disabled")
        }
    }

    static func emergencyStop(_ outcome: EmergencyStopOutcome) -> String {
        switch outcome {
        case .stoppedAndReady:
            String(localized: "Preview stopped; scanner ready", comment: "Stop sequence succeeded")
        case .stopNotSent(let detail):
            String(localized: "The stop command could not be sent: \(detail)", comment: "Stop sequence failed")
        case .stopRefused(let status, _):
            String(localized: "The scanner refused the stop command (status \(String(format: "0x%02x", status)))",
                   comment: "Stop sequence failed")
        case .notReadyAfterStop(let detail):
            String(localized: "The scanner did not report ready after the stop: \(detail)", comment: "Stop sequence failed")
        }
    }

    static func scannerState(_ state: ScannerState?) -> String {
        guard let state else { return String(localized: "Unknown", comment: "Scanner state") }
        switch state {
        case .ready: return String(localized: "Ready", comment: "Status")
        case .busy, .busyOtherPhase: return String(localized: "Busy (\(state.description))", comment: "Scanner state, with 0xDF bytes")
        case .afterScan: return String(localized: "Scanning (\(state.description))", comment: "Scanner state, with 0xDF bytes")
        default: return String(localized: "Unknown state (\(state.description))", comment: "Scanner state, with 0xDF bytes")
        }
    }

    static func exportError(_ error: ExportError) -> String {
        switch error {
        case .noFolder: String(localized: "Choose an export folder first.", comment: "Export error")
        case .noImage: String(localized: "There is no image to export.", comment: "Export error")
        case .folderMissing(let path): String(localized: "Folder not found: \(path)", comment: "Export error")
        case .write(let detail): String(localized: "The file could not be written: \(detail)", comment: "Export error")
        case .diskFull(let detail): String(localized: "The disk is full: \(detail)", comment: "Export error")
        case .folderUnwritable(let detail):
            String(localized: "The folder cannot be written to: \(detail)", comment: "Export error")
        }
    }

    /// "12,5 %", "8,33 %", "1600 %": three significant digits, as in the zoom steps.
    static func zoom(_ magnification: Double) -> String {
        magnification.formatted(.percent.precision(.significantDigits(1...3)).grouping(.never))
    }

    static func zoomMode(_ mode: ZoomMode) -> String {
        switch mode {
        case .fit: String(localized: "Zoom to Fit", comment: "Menu item")
        case .fill: String(localized: "Fill Window", comment: "Menu item")
        case .fixed: String(localized: "Actual Size", comment: "Menu item")
        }
    }

    /// Bottom bar: "Virtual X1 · Ready".
    @MainActor
    static func statusLine(_ line: ScannerStatusLine, session: PreviewSession,
                           scanSave: Result<URL, ExportError>? = nil, master: MasterSave? = nil) -> String {
        "\(source(line.source)) · \(statusDetail(line, session: session, scanSave: scanSave, master: master))"
    }

    /// The state alone: "Ready", "Identity read"…
    @MainActor
    static func statusDetail(_ line: ScannerStatusLine, session: PreviewSession,
                             scanSave: Result<URL, ExportError>? = nil, master: MasterSave? = nil) -> String {
        switch line.detail {
        case .session: sessionStatus(session, scanSave: scanSave, master: master)
        case .unavailable: String(localized: "Unavailable", comment: "Status: virtual X1 fixtures missing")
        case .notRead: String(localized: "Not read", comment: "Scanner state")
        case .reading: String(localized: "Reading…", comment: "Status: reading the real X1")
        case .read: String(localized: "Identity read", comment: "Status: the real X1 was read")
        case .failed: String(localized: "Reading failed", comment: "Status: reading the real X1 failed")
        }
    }

    /// "6×7", or "Mounted slides 35 mm". Default formats use the decimal
    /// separator of the user's number format ("6×4,5" in French); custom names stay as typed.
    static func holderName(_ holder: Holder) -> String {
        let format = holder.isCustom ? holder.format : Holder.localizedDecimals(holder.format)
        return holder.mountedSlides
            ? String(localized: "Mounted slides \(format)", comment: "Holder for mounted slides; %@ is the slide size")
            : format
    }

    /// Tooltip and VoiceOver value of the status bar's warning when the journal could not be written.
    static func journalFailure(_ failure: JournalFailure) -> String {
        switch failure {
        case .noFolder:
            String(localized: "The scan journal (X1Scan-journal.csv) could not be written: no export folder available.",
                   comment: "Tooltip and VoiceOver value of the status bar warning Journal not written")
        case .write(let detail):
            String(localized: "The scan journal (X1Scan-journal.csv) could not be written: \(detail)",
                   comment: "Tooltip and VoiceOver value of the status bar warning Journal not written; %@ is macOS's reason")
        }
    }

    /// The journal's header and words (X1Scan-journal.csv), in the app's language.
    static var journalLabels: JournalLabels {
        JournalLabels(
            columns: [
                String(localized: "journal.date", defaultValue: "Date", comment: "Scan journal column: date and time"),
                String(localized: "journal.type", defaultValue: "Type", comment: "Scan journal column: scan or export"),
                String(localized: "journal.result", defaultValue: "Result", comment: "Scan journal column: completed, stopped or error"),
                String(localized: "journal.message", defaultValue: "Message", comment: "Scan journal column: identifier of the error message, e.g. write-failed"),
                String(localized: "journal.master", defaultValue: "Master", comment: "Scan journal column: the master DNG's file name"),
                String(localized: "journal.recipe", defaultValue: "Recipe", comment: "Scan journal column: the recipe file's name"),
                String(localized: "journal.raw-tiff", defaultValue: "Raw TIFF", comment: "Scan journal column: the raw TIFF's file name"),
                String(localized: "journal.exports", defaultValue: "Exports", comment: "Scan journal column: exported files' names"),
                String(localized: "journal.holder", defaultValue: "Holder", comment: "Scan journal column: the film holder"),
                String(localized: "journal.resolution", defaultValue: "Resolution (ppi)", comment: "Scan journal column: resolution in pixels per inch"),
                String(localized: "journal.duration", defaultValue: "Duration (s)", comment: "Scan journal column: duration of the scan in seconds"),
            ],
            scan: String(localized: "journal.scan", defaultValue: "scan", comment: "Scan journal value, Type column: a scan"),
            export: String(localized: "journal.export", defaultValue: "export", comment: "Scan journal value, Type column: an export"),
            completed: String(localized: "journal.completed", defaultValue: "completed", comment: "Scan journal value, Result column"),
            stopped: String(localized: "journal.stopped", defaultValue: "stopped", comment: "Scan journal value, Result column: stopped by the user"),
            error: String(localized: "journal.error", defaultValue: "error", comment: "Scan journal value, Result column"))
    }

    /// The step a message gets when it offers "Choose Another Folder…".
    static let chooseAnotherFolderStep = String(localized: "The image stays shown: “Choose Another Folder…” saves its master in the folder you choose, which becomes the export folder. Nothing is scanned again.",
                                                comment: "Step added to the message after a scan whose master could not be written, next to the Choose Another Folder… button")

    /// Panel menu: "6×7 (50200403)".
    static func holderMenuTitle(_ holder: Holder) -> String {
        guard let reference = holder.reference else { return holderName(holder) }
        return "\(holderName(holder)) (\(reference))"
    }

    /// "57 × 70 mm (2¼ × 2.76″)", "57 × 57 / 57 × 42.5 mm (2¼ × 2¼ / 2¼ × 1⅔″)",
    /// or "—"; decimals in the locale's separator.
    static func holderApertures(_ holder: Holder) -> String {
        guard !holder.apertures.isEmpty else { return "—" }
        let sizes = holder.apertures.map {
            "\($0.width.formatted(.number.grouping(.never))) × \($0.height.formatted(.number.grouping(.never)))"
        }
        let inches = holder.inches.map { Holder.localizedDecimals("\($0.width) × \($0.height)") }
        return sizes.joined(separator: " / ") + " mm (" + inches.joined(separator: " / ") + "″)"
    }

    /// VoiceOver: "57 × 70 millimetres, 2¼ × 2.76 inches" (the ″ symbol is not
    /// read as inches).
    static func holderAperturesAccessibility(_ holder: Holder) -> String {
        guard !holder.apertures.isEmpty else { return holderApertures(holder) }
        let millimetres = holder.apertures.map {
            "\($0.width.formatted(.number.grouping(.never))) × \($0.height.formatted(.number.grouping(.never)))"
        }.joined(separator: " / ")
        let inches = holder.inches.map { Holder.localizedDecimals("\($0.width) × \($0.height)") }.joined(separator: " / ")
        return holderSizeAccessibility(millimetres: millimetres, inches: inches)
    }

    /// The inch equivalent of an opening typed in millimetres: "2.24 × 2.76″".
    static func holderInches(width: Double, height: Double) -> String {
        Holder.localizedDecimals("\(Holder.inches(width)) × \(Holder.inches(height))″")
    }

    /// VoiceOver label of `holderInches`.
    static func holderInchesAccessibility(width: Double, height: Double) -> String {
        let inches = Holder.localizedDecimals("\(Holder.inches(width)) × \(Holder.inches(height))")
        return String(localized: "\(inches) inches", comment: "VoiceOver: an opening in inches, e.g. “2.24 × 2.76 inches”")
    }

    private static func holderSizeAccessibility(millimetres: String, inches: String) -> String {
        String(localized: "\(millimetres) millimetres, \(inches) inches",
               comment: "VoiceOver: a holder opening, e.g. “57 × 70 millimetres, 2¼ × 2.76 inches”")
    }

    static func holderSeries(_ series: Holder.Series) -> String {
        switch series {
        case .standard: String(localized: "Supplied with the X1 and X5", comment: "Holder list section")
        case .common: String(localized: "Common series", comment: "Holder list section")
        case .custom: String(localized: "Custom", comment: "Holder list section")
        }
    }

    static func panelSection(_ section: PanelSection) -> String {
        switch section {
        case .original: String(localized: "Original", comment: "Panel section: the film")
        case .framing: String(localized: "panel.section.framing", defaultValue: "Framing",
                              comment: "Panel section: orientation, proportions, angle, straightening, grid")
        case .scan: String(localized: "panel.section.scan", defaultValue: "Scan",
                           comment: "Panel section: resolution, scale, sizes")
        case .exposure: String(localized: "panel.section.scanExposure", defaultValue: "Scan exposure",
                               comment: "Information area section: share of the CCD range the preview uses (user's decision of 2026-11-30)")
        case .histogram: String(localized: "Histogram", comment: "Palette title")
        case .measures: String(localized: "panel.section.measures", defaultValue: "Measures",
                               comment: "Information area section: values under the pointer and at the frozen points (lot 3c)")
        case .output: String(localized: "Output", comment: "Panel section: export")
        case .conversion: String(localized: "panel.section.conversion", defaultValue: "Conversion",
                                 comment: "Panel section (Develop tab): film type, base, undo conversion")
        case .tones: panelSectionTones
        case .color: panelSectionColor
        }
    }

    // MARK: Panel tabs (lot 1b)

    static func panelTab(_ tab: PanelTab) -> String {
        switch tab {
        case .prepare: String(localized: "panel.tab.prepare", defaultValue: "Prepare",
                              comment: "Settings panel tab: the film, orientation, framing, resolution and scale")
        case .develop: String(localized: "panel.tab.develop", defaultValue: "Develop",
                              comment: "Settings panel tab: conversion of the negative, corrections later")
        case .output: String(localized: "panel.tab.output", defaultValue: "Output",
                             comment: "Settings panel tab: export")
        }
    }

    /// View menu: "Prepare Tab".
    static func panelTabMenuItem(_ tab: PanelTab) -> String {
        switch tab {
        case .prepare: String(localized: "Prepare Tab", comment: "View menu item: show the Prepare tab of the settings panel")
        case .develop: String(localized: "Develop Tab", comment: "View menu item: show the Develop tab of the settings panel")
        case .output: String(localized: "Output Tab", comment: "View menu item: show the Output tab of the settings panel")
        }
    }

    /// Small title above Histogram and Scan exposure, shown in capitals.
    static var informationTitle: String {
        String(localized: "panel.information", defaultValue: "Information",
               comment: "Settings panel: small title of the area common to every tab (histogram, exposure); shown in capitals")
    }

    static var panelTabsLabel: String {
        String(localized: "Settings Panel Tabs", comment: "VoiceOver label of the tab bar at the top of the settings panel")
    }

    // MARK: Orientation (lot 1)

    static var rotateCounterclockwise: String {
        String(localized: "Rotate 90° Counterclockwise", comment: "Menu item and tooltip: orientation of the image")
    }
    static var rotateClockwise: String {
        String(localized: "Rotate 90° Clockwise", comment: "Menu item and tooltip: orientation of the image")
    }
    static var mirrorHorizontally: String {
        String(localized: "Flip Horizontal", comment: "Menu item and tooltip: mirror the image left to right")
    }

    // MARK: Exposure (lot 1)

    private static func percent(_ fraction: Double, digits: Int) -> String {
        fraction.formatted(.percent.precision(.fractionLength(digits)).grouping(.never))
    }

    /// The share of clipped pixels the text rounds to 0.1 % (below: "< 0.1 %").
    static let clippedShownFrom = 0.0005

    private static func clippedText(_ fraction: Double) -> String {
        guard fraction > 0, fraction < clippedShownFrom else { return percent(fraction, digits: 1) }
        return "< " + percent(0.001, digits: 1)
    }

    /// "83 % · 0.4 % clipped": the folded section and VoiceOver.
    static func exposureSummary(_ reading: ExposureReading) -> String {
        let clipped = clippedText(reading.clippedFraction)
        return String(localized: "\(percent(reading.usedRange, digits: 0)) · \(clipped) clipped",
                      comment: "Folded Scan exposure section: CCD range used, then share of clipped pixels")
    }

    /// "CCD range used 83 % · 0.4 % clipped", under the gauge.
    static func exposureLine(_ reading: ExposureReading) -> String {
        let clipped = clippedText(reading.clippedFraction)
        return String(localized: "CCD range used \(percent(reading.usedRange, digits: 0)) · \(clipped) clipped",
                      comment: "Scan exposure section, under the gauge")
    }

    static var exposureGaugeLabel: String {
        String(localized: "CCD range used", comment: "VoiceOver label of the exposure gauge")
    }

    static var exposureEmpty: String {
        String(localized: "Measured after each preview.", comment: "Scan exposure section before the first preview")
    }

    static var exposureHelp: String {
        String(localized: "Measured on the preview's raw CCD values, before any correction. Left: the noise floor; right: clipping. Provisional thresholds, to be measured on the X1.",
               comment: "Tooltip of the exposure gauge")
    }

    static var exposureZonesToggle: String {
        String(localized: "Show clipped and noise zones", comment: "Scan exposure section checkbox")
    }

    /// The tool column's button for the exposure zones (VoiceOver label).
    static var exposureZonesTool: String {
        String(localized: "Exposure Zones", comment: "Tool column button: clipped and noise zones over the preview")
    }
    static var exposureZonesShown: String { String(localized: "zones.shown", defaultValue: "Shown", comment: "VoiceOver value of the exposure zones button (zones, feminine plural in French)") }
    static var exposureZonesHidden: String { String(localized: "zones.hidden", defaultValue: "Hidden", comment: "VoiceOver value of the exposure zones button (zones, feminine plural in French)") }

    static var exposureZonesHelp: String {
        String(localized: "On the preview: clipped pixels in red, pixels near the noise floor in violet. Display only.",
               comment: "Tooltip of the exposure zones checkbox of the Scan exposure section and of the tool column's button")
    }

    /// Advice under the gauge; hidden in lot 1 (it will point to quality modes).
    static func exposureAdvice(_ reading: ExposureReading) -> String? { nil }

    // MARK: Tooltips (lot 1b): one sentence for each control of the panel and each tool

    static var filmHelp: String {
        String(localized: "film.help", defaultValue: "Film of the image shown, the same as in Develop; choosing one converts the image.",
               comment: "Tooltip of the Film menu of Prepare › Original")
    }
    static var holderHelp: String {
        String(localized: "Film holder in the scanner; saved, applied to the scanner with real scans later.",
               comment: "Tooltip of the Holder menu of the settings panel")
    }
    static var resolutionHelp: String {
        String(localized: "Scan resolution in pixels per inch; saved, the scan stays at 2 000 ppi for now.",
               comment: "Tooltip of the Resolution slider and field of the settings panel")
    }
    static var scaleHelp: String {
        String(localized: "Size of the output relative to the input, in percent; saved, applied in a later step.",
               comment: "Tooltip of the Scale slider and field of the settings panel")
    }
    static var orientationHelp: String {
        String(localized: "Quarter turns and mirror of the image, for the display and the export.",
               comment: "Tooltip of the Orientation label of the Framing section")
    }
    static var gridTintHelp: String {
        String(localized: "Colour and opacity of the grid lines; display only.", comment: "Tooltip of the Tint label of the Framing section")
    }
    static var cropCustomWidthHelp: String {
        String(localized: "Width of the ratio (13 in 13 × 18)", comment: "Tooltip of the width field of the custom proportions")
    }
    static var cropCustomHeightHelp: String {
        String(localized: "Height of the ratio (18 in 13 × 18)", comment: "Tooltip of the height field of the custom proportions")
    }
    static var folderHelp: String {
        String(localized: "Folder where Export saves the files.", comment: "Tooltip of the Folder row of the settings panel")
    }
    static var compressionHelp: String {
        String(localized: "Lossless compression of the TIFF file.", comment: "Tooltip of the Compression menu of the settings panel")
    }
    static var nameTemplateHelp: String {
        String(localized: "Template of the file name; {roll}, {frame}… are replaced on export.",
               comment: "Tooltip of the Name menu of the settings panel; {roll} and {frame} are tokens, not translated")
    }
    /// Tooltip of Export (button and menu item) when the preview shown is
    /// incomplete. A stopped scan has no image: only a preview can be incomplete.
    static var exportIncomplete: String {
        String(localized: "export.incompletePreview", defaultValue: "Incomplete preview: make a new preview",
               comment: "Tooltip of the disabled Export: the last preview was stopped or failed")
    }
    /// Framing section while a scan is shown (user's decision of 2026-11-25).
    static var scanFrameNotApplied: String {
        String(localized: "framing.scanFrameNotApplied",
               defaultValue: "Frame not applied: the scan covers a fixed area until the window calculator is connected",
               comment: "Framing section while a scan is shown: the frame drawn on the preview is neither shown nor exported")
    }
    static var chooseFolderHelp: String {
        String(localized: "Choose the folder where Export writes the files.", comment: "Tooltip of the Choose… button of the Folder row")
    }
    static var showInFinderHelp: String {
        String(localized: "Show the exported file in the Finder.", comment: "Tooltip of the Show in Finder link after an export")
    }
    /// The histogram of the image analysed (lots 1 to 3b; lot 3c's choice "Analysed").
    static var histogramHelp: String {
        String(localized: "histogram.analysed.help", defaultValue: "The scan's corrected values before the conversion, red, green and blue, inside the crop frame if there is one: to judge the scan itself.",
               comment: "Tooltip of the histogram when it shows the image analysed")
    }
    /// Lot 3c, step A: the histogram of the rendering.
    static var histogramRenderedHelp: String {
        String(localized: "histogram.rendered.help", defaultValue: "The image as exported (conversion, tones and colour), inside the crop frame if there is one: red, green, blue and the luminance (grey line). Dashed: the rendering curve of the tones. A triangle in a top corner: the bars pile up at that end, a film edge included.",
               comment: "Tooltip of the histogram of the rendering")
    }
    static var histogramRenderedLabel: String {
        String(localized: "histogram.rendered.label", defaultValue: "Histogram of the rendering", comment: "VoiceOver name of the histogram of the rendering")
    }
    static var histogramAnalysedLabel: String {
        String(localized: "histogram.analysed.label", defaultValue: "Histogram of the image analysed", comment: "VoiceOver name of the histogram of the image analysed (the scan before the conversion)")
    }
    static func histogramPixels(_ count: Int) -> String {
        String(localized: "histogram.pixels", defaultValue: "\(count) pixels counted", comment: "VoiceOver value of the histogram: the number of pixels counted")
    }
    static var histogramClippedHelp: String {
        String(localized: "histogram.clipped.help", defaultValue: "Share of the analysis area's pixels the rendering clips to black and to white, in the channel most clipped: the same values as Develop › Tones.",
               comment: "Tooltip of the Clipped row under the histogram")
    }
    static var histogramSourceLabel: String {
        String(localized: "histogram.source", defaultValue: "Histogram of", comment: "VoiceOver name of the histogram's choice: the rendering or the image analysed")
    }
    static var histogramSourceRendered: String {
        String(localized: "histogram.source.rendered", defaultValue: "Rendered", comment: "Histogram choice (short, a segment): the image as exported")
    }
    static var histogramSourceAnalysed: String {
        String(localized: "histogram.source.analysed", defaultValue: "Analysed", comment: "Histogram choice (short, a segment): the image analysed, the scan before the conversion")
    }
    static var histogramSourceHelp: String {
        String(localized: "histogram.source.help", defaultValue: "Rendered: the image as exported. Analysed: the scan's values before the conversion, to judge the scan itself.",
               comment: "Tooltip of the histogram's choice Rendered / Analysed")
    }
    /// "6×7 · 2000 ppi · focus 16651": the parts known (lot 3c; never "correction", user's decision of 2026-12-04).
    static func scanInfoLine(_ line: ScanInfoLine) -> String {
        var parts: [String] = []
        if let holder = line.holder { parts.append(holder) }
        if let resolution = line.resolution {
            let ppi = String(localized: "ppi", comment: "Unit: pixels per inch")
            parts.append("\(resolution.formatted(.number.grouping(.never))) \(ppi)")
        }
        if let focus = line.focusPosition {
            parts.append(String(localized: "histogram.info.focus", defaultValue: "focus \(focus.formatted(.number.grouping(.never)))", comment: "Line under the histogram: the focus position of the scan, a motor position, e.g. “focus 16651”"))
        }
        return parts.joined(separator: " · ")
    }
    static var scanInfoLineHelp: String {
        String(localized: "histogram.info.help", defaultValue: "The scan's holder, resolution and focus position (the motor position sent), those known.",
               comment: "Tooltip of the line under the histogram")
    }
    static var logarithmicHelp: String {
        String(localized: "Logarithmic scale: shows small counts next to large peaks.", comment: "Tooltip of the histogram's Logarithmic checkbox")
    }


    // MARK: Framing: crop and straighten (lot 1, lot 1b)

    /// An angle in degrees with a true minus sign: whole degrees ("−1°"),
    /// or tenths when the straightening rule measured them ("−1.3°", lot 1b).
    static func angle(_ degrees: Double) -> String {
        let text = abs(degrees).formatted(.number.precision(.fractionLength(0...1)).grouping(.never))
        return (degrees < -0.05 ? "\u{2212}" : "") + text + "°"
    }

    static var cropDone: String { String(localized: "Done", comment: "Button: leave the crop tool") }
    static var framingReset: String {
        String(localized: "Reset Framing", comment: "VoiceOver label of the Reset button (icon) of the Framing section: orientation, proportions, angle and frame back to the original")
    }
    /// A tooltip with its shortcuts at the end, from the shortcuts' own source
    /// (`ShortcutTooltip`, `AppShortcut`): "Crop: … (C)" (user's decision after lot 1b).
    static func tooltip(_ tooltip: ShortcutTooltip) -> String {
        tooltip.text(Bundle.main.localizedString(forKey: tooltip.key, value: tooltip.key, table: "Localizable"),
                     names: keyNames)
    }

    /// The keys without a letter, in full in tooltips (user's decision after lot 1b).
    static var keyNames: KeyShortcut.KeyNames {
        KeyShortcut.KeyNames(
            returnKey: String(localized: "key.return", defaultValue: "Return", comment: "Name of the Return key in a tooltip's shortcut"),
            escape: String(localized: "key.escape", defaultValue: "Esc", comment: "Name of the Escape key in a tooltip's shortcut"),
            space: String(localized: "key.space", defaultValue: "Space", comment: "Name of the space bar in a tooltip's shortcut"))
    }

    /// Name of the action in Edit > Undo / Redo (a noun: "Undo Framing Reset").
    static var framingResetAction: String {
        String(localized: "Framing Reset", comment: "Undo action name, after Undo / Redo in the Edit menu (a noun)")
    }
    static var cropProportions: String { String(localized: "Proportions", comment: "Crop options label: aspect ratio") }
    static var cropProportionsHelp: String {
        String(localized: "Proportions of the frame, width × height as named: 6×7 is 6 wide and 7 high; X exchanges them.",
               comment: "Tooltip of the crop proportions menu")
    }
    static var cropFree: String { String(localized: "Free", comment: "Crop proportions: any") }
    static var cropOriginal: String { String(localized: "crop.original", defaultValue: "Original", comment: "Crop proportions: those of the image") }
    static var cropCustom: String { String(localized: "Custom…", comment: "Crop proportions: type a ratio") }
    static var cropCustomTitle: String { String(localized: "Custom Proportions", comment: "Title of the custom ratio popover") }
    static var cropCustomWidth: String { String(localized: "Width", comment: "Custom ratio field") }
    static var cropCustomHeight: String { String(localized: "Height", comment: "Custom ratio field") }
    static var cropSwap: String { String(localized: "Swap Width and Height", comment: "Crop options button (key X)") }
    static var cropSwapped: String { String(localized: "Exchanged", comment: "VoiceOver value of the swap button: width and height exchanged") }
    static var cropAsNamed: String { String(localized: "As named", comment: "VoiceOver value of the swap button: width × height as named") }
    static var cropLock: String { String(localized: "Lock Proportions", comment: "Crop options toggle") }
    static var cropLockHelp: String {
        String(localized: "Lock the proportions: the frame keeps its shape while it is resized.", comment: "Tooltip of the crop lock")
    }
    static var cropAngle: String { String(localized: "Angle", comment: "Crop options label: fine rotation") }
    static var cropStraighten: String { String(localized: "Straighten", comment: "Crop options label") }
    static var cropRule: String { String(localized: "crop.rule", defaultValue: "Rule", comment: "Crop options button: the straightening rule (short)") }
    static var cropAutoEdges: String { String(localized: "Auto (Edges)", comment: "Crop options button, not available yet") }
    static var cropAutoEdgesHelp: String {
        String(localized: "Straighten from the frame's edges on the film: in a later version.", comment: "Tooltip of the disabled Auto (Edges) button")
    }
    static var cropGridNone: String { String(localized: "crop.grid.none", defaultValue: "None", comment: "Crop grid menu: no grid") }
    static var cropGridHelp: String {
        String(localized: "Grid shown inside the frame while cropping; display only.", comment: "Tooltip of the crop grid menu")
    }
    static var cropConstrain: String {
        String(localized: "Constrain to image", comment: "Crop options checkbox")
    }
    static var cropConstrainHelp: String {
        String(localized: "Keeps the frame entirely inside the turned image, with no empty corners.", comment: "Tooltip of the constrain checkbox")
    }
    static var ok: String { String(localized: "OK", comment: "Button") }
    static var cancel: String { String(localized: "Cancel", comment: "Button") }

    /// A film format or ratio as named: "6×4.5".
    static func ratio(_ width: Double, _ height: Double) -> String {
        let format = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...2)).grouping(.never)
        return "\(width.formatted(format))×\(height.formatted(format))"
    }

    /// Next to the rule: "−1.3° · horizontal".
    static func straightenLabel(angle degrees: Double, axis: Straighten.Axis) -> String {
        switch axis {
        case .horizontal:
            String(localized: "\(angle(degrees)) · horizontal", comment: "Label next to the straightening rule: angle applied")
        case .vertical:
            String(localized: "\(angle(degrees)) · vertical", comment: "Label next to the straightening rule: angle applied")
        }
    }

    // MARK: Grid (lot 1)

    static var gridTool: String { String(localized: "Grid", comment: "Tool column button: grid over the image") }
    static var gridHidden: String {
        String(localized: "grid.hidden", defaultValue: "Hidden", comment: "VoiceOver value of the grid button (the grid, feminine in French)")
    }
    static var showGrid: String { String(localized: "Show Grid", comment: "Menu item (Image menu)") }
    static var hideGrid: String { String(localized: "Hide Grid", comment: "Menu item (Image menu)") }
    static var fineGridSpacing: String {
        String(localized: "Fine Grid Squares", comment: "Image menu > Grid: submenu, number of squares across the image")
    }

    static var gridTint: String { String(localized: "Tint", comment: "Framing section label: colour and opacity of the grid lines") }
    static var gridColorHelp: String {
        String(localized: "Colour of the grid lines, on the image and in the crop frame; display only.",
               comment: "Tooltip of the grid colour menu of the Framing section")
    }
    static var gridOpacityHelp: String {
        String(localized: "Opacity of the grid lines; display only.", comment: "Tooltip of the grid opacity menu of the Framing section")
    }
    static var gridColorMenu: String { String(localized: "Grid Colour", comment: "Image menu and grid button's context menu: submenu of line colours") }
    static var gridOpacityMenu: String { String(localized: "Grid Opacity", comment: "Image menu and grid button's context menu: submenu of line opacities") }

    static func gridColor(_ color: GridColor) -> String {
        switch color {
        case .green: String(localized: "grid.color.green", defaultValue: "Green", comment: "Grid line colour (Image menu and grid button's context menu)")
        case .pink: String(localized: "grid.color.pink", defaultValue: "Pink", comment: "Grid line colour (Image menu and grid button's context menu)")
        case .white: String(localized: "grid.color.white", defaultValue: "White", comment: "Grid line colour (Image menu and grid button's context menu)")
        case .black: String(localized: "grid.color.black", defaultValue: "Black", comment: "Grid line colour (Image menu and grid button's context menu)")
        }
    }

    /// "70 %", in the locale's style.
    static func gridOpacity(_ value: Double) -> String {
        value.formatted(.percent.precision(.fractionLength(0)).grouping(.never))
    }

    static func gridKind(_ kind: GridKind) -> String {
        switch kind {
        case .thirds: String(localized: "Thirds", comment: "Grid kind")
        case .fine: String(localized: "Fine Grid", comment: "Grid kind")
        case .centre: String(localized: "Centre Cross", comment: "Grid kind")
        }
    }


    /// VoiceOver description of the orientation, e.g. "Turned 90° clockwise, mirrored".
    static func orientationDescription(_ orientation: Orientation) -> String {
        let turn = switch orientation.quarterTurns {
        case 1: String(localized: "Turned 90° clockwise", comment: "VoiceOver: orientation of the image")
        case 2: String(localized: "Turned 180°", comment: "VoiceOver: orientation of the image")
        case 3: String(localized: "Turned 90° counterclockwise", comment: "VoiceOver: orientation of the image")
        default: String(localized: "Not turned", comment: "VoiceOver: orientation of the image")
        }
        guard orientation.mirrored else { return turn }
        return String(localized: "\(turn), mirrored", comment: "VoiceOver: orientation of the image; %@ is the turn")
    }

    /// The values a folded section shows next to its title; empty: none.
    @MainActor
    static func panelSummary(_ section: PanelSection, model: AppModel) -> String {
        let settings = model.scanSettings
        switch section {
        case .framing:
            return framingSummary(model.appliedRecipe)  // on a scan: without the proportions, not applied
        case .original:
            let film = filmType(model.filmType)
            guard let holder = model.selectedHolder else { return film }
            return "\(film) · \(holderName(holder))"
        case .scan:
            let ppi = String(localized: "ppi", comment: "Unit: pixels per inch")
            let scale = (Double(settings.scalePercent) / 100).formatted(.percent.grouping(.never))
            return "\(settings.resolution.formatted(.number.grouping(.never))) \(ppi) · \(scale)"
        case .exposure:
            return model.exposure.map(exposureSummary) ?? ""
        case .histogram:
            return ""
        case .measures:
            return measuresSummary(model.measurePoints.count)
        case .output:
            return exportFormat(model.exportSettings.format)
        case .conversion:
            return model.activeConversion.map { filmType($0.filmType) } ?? conversionNotApplied
        case .tones:
            return toneSummary(model.toneSettings)
        case .color:
            return colorSummary(model.colorSettings)
        }
    }

    /// Framing folded: "6×7 · −1° · 90°", the proportions as named, then the
    /// fine angle and the quarter turns when there are any, and the mirror.
    static func framingSummary(_ recipe: Recipe) -> String {
        var parts: [String] = []
        switch recipe.crop.aspect {
        case .free: parts.append(cropFree)
        case .original: parts.append(cropOriginal)
        case .ratio(let width, let height): parts.append(ratio(width, height))
        }
        if recipe.crop.angle != 0 { parts.append(angle(recipe.crop.angle)) }
        let turns = recipe.orientation.quarterTurns
        if turns != 0 { parts.append("\(turns * 90)°") }
        if recipe.orientation.mirrored {
            parts.append(String(localized: "mirrored", comment: "Framing section summary: the image is mirrored"))
        }
        return parts.joined(separator: " · ")
    }

    static func filmType(_ film: FilmType) -> String {
        switch film {
        case .positive: String(localized: "Positive", comment: "Film type")
        case .colorNegative: String(localized: "Colour negative", comment: "Film type")
        case .blackAndWhiteNegative: String(localized: "B&W negative", comment: "Film type")
        }
    }

    static func exportFormat(_ format: TIFFFormat) -> String {
        switch format {
        case .rgb16: String(localized: "RGB 16-bit linear", comment: "Export format (short: shown whole in the panel menu)")
        case .rgb8: String(localized: "RGB 8-bit sRGB", comment: "Export format (short: shown whole in the panel menu)")
        case .gray16: String(localized: "Grey 16-bit linear", comment: "Export format (short: shown whole in the panel menu)")
        case .gray8: String(localized: "Grey 8-bit sRGB", comment: "Export format (short: shown whole in the panel menu)")
        }
    }

    /// Tooltip and VoiceOver help of the export type menu (lot 2).
    static var exportTypeHelp: String {
        String(localized: "export.type.help", defaultValue: "TIFF: the image turned, straightened, cropped and converted; DNG: the pixels with these settings for Lightroom and Camera Raw, from a saved scan or an opened file.",
               comment: "Tooltip of the export type menu (TIFF or DNG) of the settings panel")
    }

    /// Warning under the type menu, and tooltip of the disabled Export, when DNG is chosen without a saved scan.
    static var exportNeedsSavedScan: String {
        String(localized: "export.dngNeedsMaster", defaultValue: "DNG: from a saved scan or an opened file. Scan, or choose TIFF.",
               comment: "Warning and tooltip of the disabled Export: DNG export needs a saved scan or an opened file")
    }

    /// "Photoshop", "Lightroom", "Other Application…".
    static func openAfterExport(_ choice: OpenAfterExport) -> String {
        switch choice {
        case .none: String(localized: "open.none", defaultValue: "None", comment: "Settings > Export, Open After Export menu: open nothing")
        case .photoshop: "Photoshop"
        case .lightroom: "Lightroom"
        case .other: String(localized: "Other Application…", comment: "Settings > Export, Open After Export menu: an application chosen by the user")
        }
    }

    /// Tooltip and VoiceOver help of the export format menu.
    static var exportFormatHelp: String {
        String(localized: "RGB 16-bit: the scanner's linear values after the white and dark references, without profile. Grey 16-bit: linear luminance (provisional weights). 8-bit: sRGB curve and profile (provisional).",
               comment: "Tooltip of the export format menu of the settings panel")
    }

    static func compression(_ compression: TIFFCompression) -> String {
        switch compression {
        case .none: String(localized: "compression.none", defaultValue: "None", comment: "TIFF compression: none (feminine in French)")
        case .lzw: String(localized: "LZW", comment: "TIFF compression")
        case .deflate: String(localized: "ZIP", comment: "TIFF compression (Deflate)")
        }
    }

    static func estimatedSize(_ bytes: Int) -> String {
        let size = Int64(bytes).formatted(.byteCount(style: .file))
        return String(localized: "≈ \(size) before compression", comment: "Bottom bar: estimated export size")
    }

    /// Channel letter of the bottom bar: R G B in English, R V B in French.
    static func channelLetter(_ channel: Int) -> String {
        switch channel {
        case 0: String(localized: "channel.red", defaultValue: "R", comment: "Bottom bar: red channel letter")
        case 1: String(localized: "channel.green", defaultValue: "G", comment: "Bottom bar: green channel letter")
        default: String(localized: "channel.blue", defaultValue: "B", comment: "Bottom bar: blue channel letter")
        }
    }

    /// VoiceOver label of one channel of the bottom bar: "Red 149".
    static func channelSpoken(_ channel: Int, value: String) -> String {
        switch channel {
        case 0: String(localized: "channel.red.spoken", defaultValue: "Red \(value)", comment: "VoiceOver: red value under the pointer")
        case 1: String(localized: "channel.green.spoken", defaultValue: "Green \(value)", comment: "VoiceOver: green value under the pointer")
        default: String(localized: "channel.blue.spoken", defaultValue: "Blue \(value)", comment: "VoiceOver: blue value under the pointer")
        }
    }

    /// VoiceOver label of the bottom bar without a pixel under the pointer.
    static var noPixelSpoken: String {
        String(localized: "channel.none.spoken", defaultValue: "No pixel under the pointer", comment: "VoiceOver: bottom bar without a pixel under the pointer")
    }

    /// Bottom bar without a pixel under the pointer.
    static var noPixelReading: String {
        String(localized: "channel.none", defaultValue: "R – G – B –", comment: "Bottom bar: no pixel under the pointer")
    }

    static func rgbValue(_ sample: UInt16, unit: RGBUnit) -> String {
        let value = unit.value(sample)
        return switch unit {
        case .eightBit, .sixteenBit: Int(value).formatted(.number.grouping(.never))
        case .percent: (value / 100).formatted(.percent.precision(.fractionLength(1)))
        }
    }

    static func rgbUnit(_ unit: RGBUnit) -> String {
        switch unit {
        case .eightBit: String(localized: "0–255", comment: "RGB unit")
        case .percent: String(localized: "Percent", comment: "RGB unit")
        case .sixteenBit: String(localized: "16-bit (0–65535)", comment: "RGB unit")
        }
    }

    static func language(_ language: InterfaceLanguage) -> String {
        switch language {
        case .system: String(localized: "System", comment: "Setting: follow the system")
        case .french: "Français"
        case .english: "English"
        }
    }

    static func appearance(_ appearance: AppearanceSetting) -> String {
        switch appearance {
        case .system: String(localized: "System", comment: "Setting: follow the system")
        case .light: String(localized: "Light", comment: "Appearance")
        case .dark: String(localized: "Dark", comment: "Appearance")
        }
    }

    static func canvasBackground(_ background: CanvasBackground) -> String {
        switch background {
        case .neutralGray: String(localized: "Neutral grey 18 %", comment: "Background around the image")
        case .black: String(localized: "Black", comment: "Background around the image")
        case .white: String(localized: "White", comment: "Background around the image")
        case .custom: String(localized: "Custom…", comment: "Background around the image: chosen with the colour panel")
        }
    }

    static func startupZoom(_ zoom: StartupZoom) -> String {
        switch zoom {
        case .fit: String(localized: "Zoom to Fit", comment: "Menu item")
        case .actualSize: String(localized: "Actual Size (100 %)", comment: "Setting: zoom at launch")
        }
    }

    /// Label of a file name token button; the template stores the English placeholder.
    static func exportToken(_ token: ExportToken) -> String {
        switch token {
        case .roll: String(localized: "Roll", comment: "File name token button: roll name")
        case .frame: String(localized: "Frame", comment: "File name token button: frame number")
        case .date: String(localized: "Date", comment: "File name token button")
        case .time: String(localized: "Time", comment: "File name token button")
        case .counter: String(localized: "Number", comment: "File name token button: counter {n}")
        case .holder: String(localized: "Holder", comment: "File name token button {holder}; also the panel label of the film holder")
        case .ppi: String(localized: "Resolution", comment: "File name token button: resolution in ppi {ppi}")
        case .batch: String(localized: "Batch", comment: "File name token button: batch sub-folder name {batch}")
        }
    }

    static func startupSource(_ startup: StartupSource) -> String {
        switch startup {
        case .virtual: source(.virtual)
        case .real: source(.real)
        case .last: String(localized: "Last chosen", comment: "Setting: scanner source at launch, the last source chosen in the interface")
        }
    }
}

// MARK: Installation check (assistant, lot 2)

extension Strings {
    static var checkInstallation: String {
        String(localized: "Check Installation…", comment: "Help menu item and button of the No X1 found message: opens the installation check")
    }
    static var installationTitle: String {
        String(localized: "Check Installation", comment: "Installation check: window title")
    }
    static var installationIntro: String {
        String(localized: "X1 Scan only reads the list of the Mac’s devices. Nothing is sent to the scanner.",
               comment: "Installation check: first line of the window")
    }
    static func installationItem(_ item: InstallationCheck.Item) -> String {
        switch item {
        case .macOS: "macOS"
        case .adapter: String(localized: "Thunderbolt to FireWire adapter", comment: "Installation check: line title")
        case .driver: String(localized: "ASFireWire driver", comment: "Installation check: line title")
        case .scanner: String(localized: "Flextight X1", comment: "Installation check: line title")
        }
    }
    /// The line's text under its title.
    static func installationState(_ line: InstallationCheck.Line, snapshot: InstallationSnapshot?) -> String {
        switch (line.item, line.state) {
        case (.macOS, .ok):
            let version = snapshot.map { "\($0.system.major).\($0.system.minor)" } ?? ""
            return String(localized: "macOS \(version), supported.", comment: "Installation check: the macOS line, fine (version number)")
        case (.adapter, .ok):
            return String(localized: "A FireWire controller is connected.", comment: "Installation check: the adapter line, fine")
        case (.driver, .ok):
            return String(localized: "A driver is active on the FireWire controller.", comment: "Installation check: the driver line, fine")
        case (.scanner, .ok):
            return String(localized: "The Mac sees the X1.", comment: "Installation check: the X1 line, fine")
        case (_, .warning(let warning)):
            return installationWarning(warning)
        }
    }
    private static func installationWarning(_ warning: InstallationCheck.Warning) -> String {
        switch warning {
        case .systemTooOld:
            String(localized: "macOS 26 Tahoe or later is needed.", comment: "Installation check: the macOS line, warning")
        case .adapterNotFound:
            String(localized: "No FireWire controller found. From the Mac: Apple adapters A1790 (MMEL2), then A1463 (MD464). Second-hand only.",
                   comment: "Installation check: the adapter line, warning (Apple model numbers and part numbers, not translated)")
        case .driverNeedsAdapter:
            String(localized: "To check once the adapter is plugged in.", comment: "Installation check: the driver line without an adapter")
        case .driverNotActive:
            String(localized: "The adapter is there but no driver is active. Install ASFireWire, a third-party project in beta.",
                   comment: "Installation check: the driver line, warning")
        case .scannerNotFound:
            String(localized: "No X1 found. Switch it on and check the FireWire cable.", comment: "Installation check: the X1 line, warning")
        }
    }
    /// VoiceOver: the state symbol's label.
    /// VoiceOver label of a line's title: the element, then its state (both already translated).
    static func installationRowAccessibility(_ line: InstallationCheck.Line) -> String {
        let item: String = installationItem(line.item)
        let state: String = installationStateLabel(line.state)
        return item + ", " + state
    }

    static func installationStateLabel(_ state: InstallationCheck.State) -> String {
        state.isOK ? String(localized: "installation.ok", defaultValue: "OK", comment: "Installation check: VoiceOver label of the check mark")
            : String(localized: "To check", comment: "Installation check: VoiceOver label of the warning sign")
    }
    static var installationHelp: String {
        String(localized: "installation.help", defaultValue: "Help", comment: "Installation check: link to the line's help page")
    }
    /// VoiceOver: each line's Help link says which help it opens.
    static func installationHelpLabel(_ item: InstallationCheck.Item) -> String {
        let title = installationItem(item)
        return String(localized: "Help: \(title)", comment: "Installation check: VoiceOver label of a line's Help link (line title)")
    }
    static var installationReading: String {
        String(localized: "Reading the list of devices", comment: "Installation check: VoiceOver label of the progress indicator")
    }
    static var installationHelpTooltip: String {
        String(localized: "Opens the help page of this line", comment: "Installation check: tooltip of a line's Help link")
    }
    static var installationGitHub: String {
        String(localized: "ASFireWire on GitHub", comment: "Installation check: link to the driver's repository")
    }
    static var installationWebsite: String {
        String(localized: "ASFireWire website", comment: "Installation check: link to the driver's website (www.asfw.net)")
    }
    static var installationLimits: String {
        String(localized: "Cannot tell an X1 switched off from a cable unplugged. A driver installed but not allowed yet may not show.",
               comment: "Installation check: what it cannot tell, under the lines")
    }
    static func installationChecked(_ date: Date) -> String {
        let time = date.formatted(date: .omitted, time: .standard)
        return String(localized: "Checked at \(time), again every 2 seconds.", comment: "Installation check: time of the last reading")
    }
    static var installationCheckAgain: String {
        String(localized: "Check Again", comment: "Installation check: button")
    }
}

/// File > Open… (lot 3a).
extension Strings {
    static var openImageMenuItem: String {
        String(localized: "menu.openImage", defaultValue: "Open…", comment: "Menu item (File menu): opens a master DNG or a FlexColor 3F file, read only; also its line on the help's Keyboard Shortcuts page")
    }
    static var openFailed: String {
        String(localized: "open.failed", defaultValue: "Open failed", comment: "Error message: the operation that failed (File > Open…)")
    }
    static var openPanelMessage: String {
        String(localized: "open.panel.message", defaultValue: "Choose a master DNG written by X1 Scan, or a FlexColor 3F file (.fff, .3f). The file is only read.", comment: "Open panel: what can be opened")
    }
    static func openedStatus(_ name: String) -> String {
        String(localized: "status.opened", defaultValue: "\(name) · read only", comment: "Status line while an opened file is shown: its name")
    }
    static func openedWithoutRecipeStatus(_ name: String) -> String {
        String(localized: "status.opened.recipeNotRead", defaultValue: "\(name) · read only · its recipe could not be read", comment: "Status line: an opened file whose recipe file exists but could not be read (written by a newer version, or damaged)")
    }
    static func openingStatus(_ name: String) -> String {
        String(localized: "status.opening", defaultValue: "Opening \(name)…", comment: "Status line while a file is being read: its name")
    }
}

/// Develop › Conversion (lot 3a).
extension Strings {
    static var conversionEmpty: String {
        String(localized: "conversion.empty", defaultValue: "Run a preview or open an image (File › Open…).", comment: "Develop panel, Conversion section without an image: what to do")
    }
    static var conversionFilmHelp: String {
        String(localized: "conversion.film.help", defaultValue: "Film of the image shown, the same as in Prepare; choosing one converts the image, never the master.", comment: "Tooltip of the Film menu of Develop › Conversion")
    }
    static var conversionBaseHelp: String {
        String(localized: "conversion.base.help", defaultValue: "The clear film base the conversion removes: measured with the base pipette, or estimated from the brightest part of the film (densities R, G, B).", comment: "Tooltip of the Base row of Develop › Conversion")
    }
    static var conversionNeutralProfile: String {
        String(localized: "conversion.profile.neutral", defaultValue: "Neutral (no profile)", comment: "Develop panel: the input profile used (no scanner profile yet)")
    }
    static var conversionProfileHelp: String {
        String(localized: "conversion.profile.help", defaultValue: "No scanner profile and no film interpretation: the scanner's values are converted as they are.", comment: "Tooltip of the Profile row of Develop › Conversion")
    }
    static var conversionNotApplied: String {
        String(localized: "conversion.notApplied", defaultValue: "Not converted", comment: "Summary of the folded Conversion section: the image is shown raw")
    }
    static var undoConversion: String {
        String(localized: "conversion.undo", defaultValue: "Undo Conversion", comment: "Button of Develop › Conversion: show the raw image, settings kept")
    }
    static var applyConversion: String {
        String(localized: "conversion.apply", defaultValue: "Apply Conversion", comment: "Button of Develop › Conversion: convert the image with the film chosen")
    }
    static var undoConversionHelp: String {
        String(localized: "conversion.undo.help", defaultValue: "Show the raw image, as scanned; the film and base stay in the recipe.", comment: "Tooltip of the Undo Conversion button")
    }
    static var applyConversionHelp: String {
        String(localized: "conversion.apply.help", defaultValue: "Convert the image with the film chosen.", comment: "Tooltip of the Apply Conversion button")
    }

    /// "Estimated · D 0.10 0.80 1.39": where the base comes from, and its densities R G B.
    static func conversionBase(_ origin: FilmBase.Origin?, resolved: [Double]?, applied: Bool) -> String {
        let source: String = switch origin {
        case .measured?: String(localized: "conversion.base.measured", defaultValue: "Measured", comment: "Develop panel: the base was measured with the pipette")
        case .roll?: String(localized: "conversion.base.roll", defaultValue: "From the roll", comment: "Develop panel: the base was taken from the roll")
        case .estimated?, nil: String(localized: "conversion.base.estimated", defaultValue: "Estimated", comment: "Develop panel: the base was estimated from the image")
        }
        guard applied, let resolved, resolved.count == 3 else { return source }
        let densities = resolved.map { (-log10($0)).formatted(.number.precision(.fractionLength(2)).grouping(.never)) }
        return "\(source) · D \(densities.joined(separator: " "))"
    }
}

/// Output › Content of a DNG (lot 3a).
extension Strings {
    static var dngContentHelp: String {
        String(localized: "dng.content.help", defaultValue: "Content of the DNG while the conversion is active: the positive (default) or the pixels as scanned.", comment: "Tooltip of the Content menu of Output (DNG)")
    }
    static func dngContent(_ content: DNGContent) -> String {
        switch content {
        case .positive: String(localized: "dng.content.positive", defaultValue: "Positive (converted)", comment: "Output, DNG content: the converted image")
        case .negative: String(localized: "dng.content.negative", defaultValue: "As scanned", comment: "Output, DNG content: the pixels as scanned (a negative stays a negative)")
        }
    }
}

/// The base pipette and its loupe (lot 3a).
extension Strings {
    static var basePipetteBanner: String {
        let done = keyNames.returnKey, escape = keyNames.escape
        return String(localized: "pipette.base.banner", defaultValue: "Base pipette: click the clear edge of the film · \(done) finishes · \(escape) cancels", comment: "Banner at the top of the image while the base pipette is active; %1$@: the name of the Return key, %2$@: the name of the Escape key")
    }
    static var loupeNotUniform: String {
        String(localized: "loupe.notUniform", defaultValue: "Area not uniform (dust, grain or an edge): the click measures it all the same; move onto a smoother part of the clear edge.", comment: "Base pipette's loupe: the 5 × 5 measured area varies too much; what to do; the click still measures")
    }
    static var loupeNotUniformGrey: String {
        String(localized: "loupe.notUniform.grey", defaultValue: "Area not uniform (texture or an edge): the click corrects all the same; aim at a plainer grey.", comment: "Grey pipette's loupe: the measured area's cells vary too much; what to do; the click still corrects")
    }
    /// "D  R 0.10  G 0.35  B 0.60".
    static func loupeDensities(_ densities: [Double]) -> String {
        let values = densities.map { $0.formatted(.number.precision(.fractionLength(2)).grouping(.never)) }
        guard values.count == 3 else { return "" }
        return String(localized: "loupe.densities", defaultValue: "D  R \(values[0])  G \(values[1])  B \(values[2])", comment: "Pixel loupe: densities R G B of the measured area (French: R V B)")
    }
}

/// The neutral grey pipette (lot 3b, step D3).
extension Strings {
    /// The pipette group's menu: "Base Pipette (I)".
    static func pipetteMenuItem(_ tool: Tool) -> String {
        let key = AppShortcut.tool(tool).shortcut?.display() ?? ""
        return key.isEmpty ? toolName(tool) : "\(toolName(tool)) (\(key))"
    }
    static var pipetteGroupHint: String {
        String(localized: "pipette.group.hint", defaultValue: "Hold or right-click for the other pipette.", comment: "End of the tooltip of the pipette button of the tool column (base and grey pipettes in one button)")
    }
    static var greyPipetteBanner: String {
        let done = keyNames.returnKey, escape = keyNames.escape
        return String(localized: "pipette.grey.banner", defaultValue: "Grey pipette: click what should be neutral grey · \(done) finishes · \(escape) cancels", comment: "Banner at the top of the image while the grey pipette is active; %1$@: the name of the Return key, %2$@: the name of the Escape key")
    }
    static func greyPipetteFailure(_ failure: NeutralPipette.Failure) -> String {
        switch failure {
        case .clipped: String(localized: "pipette.grey.clipped", defaultValue: "Too dark or too light here: click a mid grey.", comment: "Under the grey pipette's banner: the area clicked is clipped in some channel")
        case .outOfRange: String(localized: "pipette.grey.outOfRange", defaultValue: "This area needs more than 20 points: is it really grey?", comment: "Under the grey pipette's banner: the correction would exceed ±20 points")
        case .notMeasured: String(localized: "pipette.grey.notMeasured", defaultValue: "The image is still being measured: click again in a moment.", comment: "Under the grey pipette's banner: the measures of the image are not ready yet")
        }
    }
    static var greyPipetteAction: String {
        String(localized: "pipette.grey.undo", defaultValue: "Grey Pipette", comment: "Edit › Undo name of a grey pipette click or its cancellation")
    }
    static var measureNeutralAction: String {
        String(localized: "pipette.grey.action", defaultValue: "Make the area under the pointer grey", comment: "VoiceOver action of the image while the grey pipette is active")
    }
    /// The grey pipette's loupe: the cast of the area as printed, max − min of its densities.
    static func loupeCast(_ cast: Double) -> String {
        let value = cast.formatted(.number.precision(.fractionLength(2)).grouping(.never))
        return String(localized: "loupe.cast", defaultValue: "Cast \(value) D", comment: "Grey pipette's loupe: spread of the printed densities R G B of the area, e.g. “0.04”")
    }
}

extension Strings {
    static var measureBaseAction: String {
        String(localized: "pipette.base.action", defaultValue: "Measure the base under the pointer", comment: "VoiceOver action of the image while the base pipette is active")
    }
}

/// Roll base, analysis margin, empty histogram (lot 3a, step 7: brief's parts C, E and F).
extension Strings {
    static var applyBaseToRoll: String {
        String(localized: "conversion.roll.apply", defaultValue: "Apply to the Roll", comment: "Button of Develop › Conversion: the next images of the same roll take this base (the roll: Settings › Export › Roll)")
    }
    static func applyBaseToRollHelp(_ roll: String) -> String {
        String(localized: "conversion.roll.help", defaultValue: "The next images of the roll “\(roll)” without a base of their own take this one.", comment: "Tooltip of Apply to the Roll; %@: the roll name")
    }
    static var applyBaseToRollNoRollHelp: String {
        String(localized: "conversion.roll.noRoll", defaultValue: "Name the roll first, in Settings › Export › Roll.", comment: "Tooltip of the disabled Apply to the Roll: no roll name")
    }
    static var applyBaseToRollNoConversionHelp: String {
        String(localized: "conversion.roll.noConversion", defaultValue: "Apply the conversion first.", comment: "Tooltip of the disabled Apply to the Roll: the image is not converted")
    }
    static var conversionMarginHelp: String {
        String(localized: "conversion.margin.help", defaultValue: "Share of the frame left out on each side by the automatic measures, so that the film edge does not count.", comment: "Tooltip of the Margin row of Develop › Conversion")
    }
    static var histogramEmpty: String {
        String(localized: "histogram.empty", defaultValue: "Open an image or run a preview to see the histogram.", comment: "Histogram without an image: what to do")
    }
}

extension Strings {
    static var finishPipetteAction: String {
        String(localized: "pipette.base.finishAction", defaultValue: "Keep and leave the pipette", comment: "VoiceOver action of the image while a pipette (base or grey) is active (same as Return)")
    }
    static var cancelPipetteAction: String {
        String(localized: "pipette.base.cancelAction", defaultValue: "Cancel and leave the pipette", comment: "VoiceOver action of the image while a pipette (base or grey) is active (same as Esc)")
    }
}

/// The Metadata tool (lot 3a+).
extension Strings {
    static var metadataTool: String {
        String(localized: "metadata.tool", defaultValue: "Metadata", comment: "Tool column button and popover title: the IPTC metadata of the image shown")
    }
    static var metadataToolHelp: String {
        String(localized: "metadata.tool.help", defaultValue: "See and edit the metadata of the image shown; a master is never rewritten.", comment: "Tooltip of the Metadata button of the tool column")
    }
    static var metadataToolNoFile: String {
        String(localized: "metadata.tool.noFile", defaultValue: "A preview has no file yet: scan, or open an image.", comment: "Tooltip of the disabled Metadata button (a preview is shown)")
    }
    static var metadataWritesSidecar: String {
        String(localized: "metadata.writes.sidecar", defaultValue: "Written in a sidecar .xmp next to the file; the file is not rewritten.", comment: "Metadata popover: where the fields are written (a master, a 3F, a locked file or one without XMP)")
    }
    static var metadataWritesInside: String {
        String(localized: "metadata.writes.inside", defaultValue: "Written in the file's XMP metadata; its pixels are not rewritten.", comment: "Metadata popover: where the fields are written (an export with XMP)")
    }
    static var metadataFillFromTemplate: String {
        String(localized: "metadata.fill", defaultValue: "Fill from Template", comment: "Metadata popover: menu of the templates of Settings › Metadata")
    }
    static var metadataFillHelp: String {
        String(localized: "metadata.fill.help", defaultValue: "The template's filled fields replace those shown; nothing is written before Save.", comment: "Tooltip of Fill from Template")
    }
    static var metadataSave: String {
        String(localized: "metadata.save", defaultValue: "Save", comment: "Metadata popover: write the fields")
    }
    static var metadataUntitled: String {
        String(localized: "Untitled", comment: "Settings > Metadata: placeholder of an empty template name")
    }
    static var metadataNotWritten: String {
        String(localized: "metadata.notWritten", defaultValue: "This file's metadata cannot be written.", comment: "Metadata popover: the file type is not handled")
    }
    static var metadataUnreadable: String {
        String(localized: "metadata.unreadable", defaultValue: "The file's XMP metadata cannot be read.", comment: "Metadata popover: its XMP could not be parsed")
    }
}

extension Strings {
    static var metadataToolNoMaster: String {
        String(localized: "metadata.tool.noMaster", defaultValue: "The scan's master is not saved yet.", comment: "Tooltip of the disabled Metadata button (a scan without its master)")
    }
    static var metadataKeptInMaster: String {
        String(localized: "metadata.keptInMaster", defaultValue: "A field emptied here that the master holds stays inside it and shows again.", comment: "Metadata popover note: a field written in the master cannot be removed")
    }
}

/// Export progress in the status bar (lot 3a+).
extension Strings {
    static func exportingStatus(_ name: String) -> String {
        String(localized: "status.exporting", defaultValue: "Exporting \(name)…", comment: "Status bar while a file is exported: its name")
    }
    static func exportDoneAnnouncement(_ name: String) -> String {
        String(localized: "status.exportDone.announcement", defaultValue: "Export done: \(name)", comment: "VoiceOver announcement after an export: the file's name")
    }
    static var exportNotificationTitle: String {
        String(localized: "export.notification.title", defaultValue: "Export done", comment: "macOS notification at the end of an export that lasted more than a few seconds; its body is the file's name")
    }
    static var exportDoneStatus: String {
        String(localized: "status.exportDone", defaultValue: "Export done", comment: "Status bar for a few seconds after an export")
    }
    static var showInFinder: String {
        String(localized: "Show in Finder", comment: "Button")  // the same as Output's link
    }
}
