// SPDX-License-Identifier: MIT
import AppKit
import UniformTypeIdentifiers
import X1ScanCore

/// Settings > Export > Open with (lot 2, step D): opens each exported file
/// in Photoshop, Lightroom or an application chosen by the user.
@MainActor
enum ExportOpener {
    /// Bundle identifiers tried for each choice, first found wins.
    static let photoshop = ["com.adobe.Photoshop"]
    static let lightroom = ["com.adobe.LightroomClassicCC7", "com.adobe.lightroomCC"]

    /// The application for `settings`, nil for none (or when it is not installed).
    static func application(for settings: ExportSettings) -> URL? {
        let workspace = NSWorkspace.shared
        switch settings.openAfterExport {
        case .none: return nil
        case .photoshop: return photoshop.lazy.compactMap { workspace.urlForApplication(withBundleIdentifier: $0) }.first
        case .lightroom: return lightroom.lazy.compactMap { workspace.urlForApplication(withBundleIdentifier: $0) }.first
        case .other: return settings.openApplication.flatMap { FileManager.default.fileExists(atPath: $0.path) ? $0 : nil }
        }
    }

    /// Opens `url` as Settings ask; says so when the application is missing
    /// or refuses to open it.
    static func open(_ url: URL, settings: ExportSettings, window: NSWindow?) {
        guard settings.openAfterExport != .none else { return }
        guard let application = application(for: settings) else {
            let message: String
            if settings.openAfterExport == .other && settings.openApplication == nil {
                message = String(localized: "No application is chosen: choose it in Settings › Export.",
                                 comment: "Alert after an export: Open with is Other Application… but none was chosen")
            } else {
                let name = settings.openAfterExport == .other
                    ? settings.openApplication.map(displayName(of:)) ?? ""
                    : Strings.openAfterExport(settings.openAfterExport)
                message = String(localized: "\(name) was not found on this Mac.",
                                 comment: "Alert after an export: the application chosen in Settings > Export > Open with is not installed; %@ is its name")
            }
            alert(message, window: window)
            return
        }
        NSWorkspace.shared.open([url], withApplicationAt: application, configuration: NSWorkspace.OpenConfiguration()) { _, error in
            guard let error else { return }
            let text = error.localizedDescription
            Task { @MainActor in alert(text, window: window) }
        }
    }

    private static func alert(_ message: String, window: NSWindow?) {
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = String(localized: "The file was exported; it was not opened.",
                                       comment: "Alert after an export: informative text when the application to open it is missing")
        if let window { alert.beginSheetModal(for: window) } else { alert.runModal() }
    }

    /// The application's name as the Finder shows it, without ".app".
    static func displayName(of application: URL) -> String {
        let name = FileManager.default.displayName(atPath: application.path)
        return name.hasSuffix(".app") ? String(name.dropLast(4)) : name
    }

    /// Chooses the application of "Other Application…" (remembered); false on Cancel.
    @discardableResult
    static func chooseApplication(model: AppModel) -> Bool {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(filePath: "/Applications")
        panel.prompt = String(localized: "Choose", comment: "Open panel button")
        guard panel.runModal() == .OK, let url = panel.url else { return false }
        model.exportSettings.openApplication = url
        return true
    }
}
