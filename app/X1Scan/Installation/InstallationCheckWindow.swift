// SPDX-License-Identifier: MIT
import AppKit
import SwiftUI
import X1ScanCore

/// Help > Check Installation…, the "No X1 found" message's button, and at
/// launch when the adapter or the driver is missing (docs/decisions.md,
/// "Installation check"). The registry is read again every 2 seconds while
/// the window is open (`InstallationMonitor`), read only.
@MainActor
final class InstallationCheckWindowController: NSWindowController, NSWindowDelegate {
    let monitor: InstallationMonitor
    private let model: AppModel?
    private let hosting: NSHostingController<InstallationCheckView>

    init(monitor: InstallationMonitor = InstallationMonitor(), model: AppModel? = nil) {
        self.monitor = monitor
        self.model = model
        let hosting = NSHostingController(rootView: InstallationCheckView(monitor: monitor, model: model))
        self.hosting = hosting
        hosting.sizingOptions = [.preferredContentSize]
        let window = NSWindow(contentViewController: hosting)
        window.title = Strings.installationTitle
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.setFrameAutosaveName("InstallationCheck")
        window.isReleasedWhenClosed = false
        super.init(window: window)
        window.delegate = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    /// The first launch's presets offer is on screen: Later stays until the
    /// window closes, also when the launch asks for the check meanwhile (x1-ui).
    private var offering = false
    /// After the offer closes (Later or the close button): what the launch kept back.
    var afterOffer: (() -> Void)?

    /// Help › Check Installation… and the launch: the check, without Later
    /// (with it while the first launch's offer is still open).
    override func showWindow(_ sender: Any?) {
        if !(offering && isShown) {
            offering = false
            hosting.rootView = InstallationCheckView(monitor: monitor, model: model)
        }
        show()
    }

    /// The first launch without FlexColor presets: the same window, with Later.
    func showOfferingPresets() {
        offering = true
        hosting.rootView = InstallationCheckView(monitor: monitor, model: model, later: { [weak self] in self?.close() })
        show()
    }

    private func show() {
        monitor.startWatching()
        super.showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }

    var isShown: Bool { window?.isVisible ?? false }

    func windowWillClose(_ notification: Notification) {
        monitor.stopWatching()
        if offering {
            offering = false
            let after = afterOffer
            afterOffer = nil
            Task { @MainActor in after?() }
        }
    }
}

/// One line per element: ✓ or ⚠, its title, what was seen, its help page
/// and, for the driver, its links.
struct InstallationCheckView: View {
    let monitor: InstallationMonitor
    /// For the optional step: FlexColor presets (lot 4, step C); nil in snapshots of the check alone.
    var model: AppModel?
    /// Shown at the first launch: Later closes the window (the presets step stays in Help › Check Installation…).
    var later: (() -> Void)?
    /// FlexColor's settings folders found on this Mac, read once when shown.
    @State private var installations: [URL] = []

    /// ASFireWire, a third-party project (docs/help/*/hardware.md).
    private static let gitHub = URL(string: "https://github.com/mrmidi/ASFireWire")!
    private static let website = URL(string: "https://www.asfw.net/")!

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(Strings.installationIntro)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if monitor.lines.isEmpty {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel(Strings.installationReading)
                    .frame(maxWidth: .infinity, alignment: .center)
            } else {
                ForEach(monitor.lines, id: \.item) { line in
                    row(line)
                }
            }
            if let model {
                Divider()
                presetsStep(model)
            }
            Divider()
            Text(Strings.installationLimits)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                if let checked = monitor.lastChecked {
                    Text(Strings.installationChecked(checked))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 12)
                Button(Strings.installationCheckAgain) {
                    Task { await monitor.refresh() }
                }
            }
        }
        .padding(20)
        .frame(width: 460, alignment: .leading)
    }

    /// Optional: import FlexColor presets, from an installation found or a
    /// folder (user's decision of 2026-12-06; none comes with the app).
    private func presetsStep(_ model: AppModel) -> some View {
        let count = model.flexColorPresets.presets.count
        return VStack(alignment: .leading, spacing: 6) {
            Text(Strings.assistantPresetsTitle)
                .fontWeight(.semibold)
                .accessibilityAddTraits(.isHeader)
            Text(count == 0 ? Strings.assistantPresetsNone : Strings.assistantPresetsCount(count))
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 12) {
                if let found = installations.first {
                    Button(Strings.assistantPresetsFromFlexColor) {
                        guard let window = NSApp.keyWindow else { return }
                        FlexColorPresetImport.run([found], window: window, model: model)
                    }
                    .help(Strings.assistantPresetsFromFlexColorHelp(found.path(percentEncoded: false)))
                }
                Button(Strings.assistantPresetsChoose) {
                    guard let window = NSApp.keyWindow else { return }
                    FlexColorPresetImport.choose(for: window, model: model)
                }
                .help(Strings.assistantPresetsChooseHelp)
                if let later, count == 0 {
                    Spacer(minLength: 0)
                    Button(Strings.assistantPresetsLater, action: later)
                        .keyboardShortcut(.cancelAction)  // Esc
                        .help(Strings.assistantPresetsLaterHelp)
                }
            }
            .font(.callout)
        }
        .task {
            // Off the main thread: a few folders' names read (x1-ui, 2026-12-06).
            installations = await Task.detached(priority: .utility) { FlexColorPresetLibrary.flexColorInstallations() }.value
        }
    }

    private func row(_ line: InstallationCheck.Line) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: line.state.isOK ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(line.state.isOK ? Color.green : Color.orange)
                .imageScale(.large)
                .accessibilityHidden(true)  // said with the title
            VStack(alignment: .leading, spacing: 3) {
                Text(Strings.installationItem(line.item))
                    .fontWeight(.semibold)
                    .accessibilityLabel(Strings.installationRowAccessibility(line))
                    .accessibilityAddTraits(.isHeader)
                Text(Strings.installationState(line, snapshot: monitor.snapshot))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 12) {
                    Button(Strings.installationHelp) { openHelp(for: line.item) }
                        .buttonStyle(.link)
                        .help(Strings.installationHelpTooltip)
                        .accessibilityLabel(Strings.installationHelpLabel(line.item))
                    if line.item == .driver && !line.state.isOK {
                        Link(Strings.installationGitHub, destination: Self.gitHub)
                        Link(Strings.installationWebsite, destination: Self.website)
                    }
                }
                .font(.callout)
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// The help page of each line (docs/help/*/hardware.md, troubleshooting.md).
    private func openHelp(for item: InstallationCheck.Item) {
        let target: (page: String, anchor: String?) = switch item {
        case .macOS: ("hardware", nil)
        case .adapter: ("hardware", "chain")
        case .driver: ("hardware", "asfirewire")
        case .scanner: ("troubleshooting", "no-scanner")
        }
        (NSApp.delegate as? AppDelegate)?.showHelp(page: target.page, anchor: target.anchor)
    }
}
