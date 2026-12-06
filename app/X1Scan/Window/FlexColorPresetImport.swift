// SPDX-License-Identifier: MIT
import AppKit
import UniformTypeIdentifiers
import X1ScanCore

/// File › Import FlexColor Presets… and the assistant's optional step
/// (lot 4, step C): the presets chosen, or a FlexColor installation's,
/// copied into X1 Scan, then the report as a sheet of `window`.
@MainActor
enum FlexColorPresetImport {
    /// An open panel (files and folders), then the import.
    static func choose(for window: NSWindow, model: AppModel, directory: URL? = nil) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.xml]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.directoryURL = directory
        panel.message = Strings.flexColorImportMessage
        panel.beginSheetModal(for: window) { response in
            guard response == .OK else { return }
            let urls = panel.urls
            MainActor.assumeIsolated { run(urls, window: window, model: model) }
        }
    }

    /// `urls` imported, the report shown.
    static func run(_ urls: [URL], window: NSWindow, model: AppModel) {
        let report = model.importFlexColorPresets(from: urls)
        let alert = NSAlert()
        alert.messageText = Strings.flexColorImportTitle
        alert.informativeText = Strings.flexColorImportReport(report)
        alert.beginSheetModal(for: window, completionHandler: nil)
    }
}
