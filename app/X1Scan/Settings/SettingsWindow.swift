// SPDX-License-Identifier: MIT
import AppKit
import SwiftUI
import X1ScanCore

/// X1 Scan > Settings… (⌘,): an icon toolbar at the top (General, Display,
/// Develop, Presets, Export, Metadata, Holders, Scanner), as in the settings of Mail or Safari. Each pane is a
/// SwiftUI form; the window takes the height of the pane shown.
@MainActor
final class SettingsWindowController: NSWindowController {
    enum Pane: Int { case general, display, develop, presets, export, metadata, holders, scanner }

    /// Shows the window on `pane`.
    func show(_ pane: Pane) {
        (window?.contentViewController as? NSTabViewController)?.selectedTabViewItemIndex = pane.rawValue
        showWindow(nil)
    }

    init(model: AppModel) {
        let tabs = NSTabViewController()
        tabs.tabStyle = .toolbar
        tabs.transitionOptions = [.crossfade, .allowUserInteraction]
        // Grouped forms scroll and have no natural height: each pane gets its own.
        func pane(_ title: String, _ symbol: String, height: CGFloat, _ view: some View) {
            let hosting = NSHostingController(rootView: view.frame(width: 600, height: height))
            hosting.sizingOptions = [.preferredContentSize]
            hosting.title = title
            let item = NSTabViewItem(viewController: hosting)
            item.label = title
            item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)
            tabs.addTabViewItem(item)
        }
        pane(String(localized: "General", comment: "Settings tab"), "gearshape", height: 230, GeneralSettings(settings: model.settings))
        pane(String(localized: "Display", comment: "Settings tab"), "display", height: 350, DisplaySettings(settings: model.settings))
        pane(Strings.settingsDevelopTab, "camera.filters", height: 230, DevelopSettingsForm(model: model))
        pane(Strings.presetsTab, "swatchpalette", height: 520, PresetSettings(model: model))
        pane(String(localized: "Export", comment: "Palette title"), "square.and.arrow.up", height: 860, ExportSettingsForm(model: model))
        pane(String(localized: "Metadata", comment: "Settings tab"), "text.badge.star", height: 560, MetadataSettings(model: model))
        pane(String(localized: "Holders", comment: "Settings tab"), "film.stack", height: 460, HolderSettings(model: model))
        pane(String(localized: "Scanner", comment: "Menu"), "scanner", height: 220, ScannerSettings(model: model))

        let window = NSWindow(contentViewController: tabs)
        window.styleMask = [.titled, .closable]
        window.toolbarStyle = .preference
        window.isReleasedWhenClosed = false
        super.init(window: window)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }
}

private struct GeneralSettings: View {
    @Bindable var settings: AppSettings

    var body: some View {
        Form {
            // The note is the menu's subtitle: on the same row, read with it by VoiceOver.
            Picker(selection: $settings.language) {
                ForEach(InterfaceLanguage.allCases, id: \.self) { Text(Strings.language($0)).tag($0) }
            } label: {
                Text(String(localized: "Language", comment: "Setting"))
                Text("Restart X1 Scan to apply the language.", comment: "Setting note under the Language menu")
            }
            Toggle(String(localized: "Hide the serial number", comment: "Setting"), isOn: $settings.hidesSerialNumber)
            Text("Shown as FX1••••••• in Scanner Information.", comment: "Setting note")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
    }
}

private struct DisplaySettings: View {
    @Bindable var settings: AppSettings

    /// The background menu: the presets, then Custom… (opens the colour panel).
    private enum BackgroundChoice: Hashable {
        case preset(CanvasBackground)
        case custom
    }

    private var choice: Binding<BackgroundChoice> {
        Binding {
            if case .custom = settings.canvasBackground { .custom } else { .preset(settings.canvasBackground) }
        } set: { newValue in
            switch newValue {
            case .preset(let background): settings.canvasBackground = background
            case .custom: BackgroundColorPanel.show(settings: settings)
            }
        }
    }

    var body: some View {
        Form {
            Picker(String(localized: "Appearance", comment: "Setting"), selection: $settings.appearance) {
                ForEach(AppearanceSetting.allCases, id: \.self) { Text(Strings.appearance($0)).tag($0) }
            }
            LabeledContent(String(localized: "Background around the image", comment: "Setting")) {
                HStack {
                    Picker(String(localized: "Background around the image", comment: "Setting"), selection: choice) {
                        ForEach(CanvasBackground.presets, id: \.self) {
                            Text(Strings.canvasBackground($0)).tag(BackgroundChoice.preset($0))
                        }
                        Divider()
                        Text(Strings.canvasBackground(.custom(SRGBColor(red: 0, green: 0, blue: 0))))
                            .tag(BackgroundChoice.custom)
                    }
                    .labelsHidden()
                    .fixedSize()
                    swatch
                }
            }
            HStack {
                Spacer()
                Button(String(localized: "Neutral grey 18 %", comment: "Background around the image")) {
                    settings.canvasBackground = .neutralGray
                }
                .disabled(settings.canvasBackground == .neutralGray)
            }
            Picker(String(localized: "Zoom when opening", comment: "Setting"), selection: $settings.startupZoom) {
                ForEach(StartupZoom.allCases, id: \.self) { Text(Strings.startupZoom($0)).tag($0) }
            }
            Picker(String(localized: "RGB values", comment: "Setting: unit of the RGB values in the bottom bar"),
                   selection: $settings.rgbUnit) {
                ForEach(RGBUnit.allCases, id: \.self) { Text(Strings.rgbUnit($0)).tag($0) }
            }
            // Diagnostic (lot 3c): the Straightening Rule's drag, written to a file to send.
            Toggle(isOn: Binding(get: { settings.ruleTrace }, set: { on in
                // Emptied each time it is turned on, so that it holds only the gestures to send.
                if on { RuleTrace.shared.reset() } else { RuleTrace.shared.close() }
                settings.ruleTrace = on
            })) {
                Text(Strings.ruleTraceSetting)
                Text(Strings.ruleTraceNote).font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                Spacer()
                Button(Strings.ruleTraceShow) {
                    RuleTrace.shared.prepare()  // the file exists, empty, before the first line
                    NSWorkspace.shared.activateFileViewerSelecting([RuleTrace.url])
                }
            }
        }
        .formStyle(.grouped)
    }

    /// The current colour; a click opens the colour panel.
    private var swatch: some View {
        let color = settings.canvasBackground.color
        return Button {
            BackgroundColorPanel.show(settings: settings)
        } label: {
            RoundedRectangle(cornerRadius: 4)
                .fill(Color(.sRGB, red: color.red, green: color.green, blue: color.blue))
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.secondary.opacity(0.5)))
                .frame(width: 28, height: 18)
        }
        .buttonStyle(.plain)
        .help(Text("Custom…", comment: "Background around the image: chosen with the colour panel"))
    }
}

/// The system colour panel, applied live to the background around the image.
@MainActor
final class BackgroundColorPanel: NSObject {
    private static var shared: BackgroundColorPanel?
    private let settings: AppSettings

    private init(settings: AppSettings) { self.settings = settings }

    static func show(settings: AppSettings) {
        let bridge = BackgroundColorPanel(settings: settings)
        shared = bridge
        let panel = NSColorPanel.shared
        let color = settings.canvasBackground.color
        panel.setTarget(nil)
        panel.color = NSColor(srgbRed: color.red, green: color.green, blue: color.blue, alpha: 1)
        panel.showsAlpha = false
        panel.isContinuous = true
        panel.setTarget(bridge)
        panel.setAction(#selector(colorChanged(_:)))
        panel.orderFront(nil)
    }

    @objc private func colorChanged(_ sender: NSColorPanel) {
        guard let srgb = sender.color.usingColorSpace(.sRGB) else { return }
        settings.canvasBackground = .custom(SRGBColor(red: srgb.redComponent, green: srgb.greenComponent,
                                                      blue: srgb.blueComponent))
    }
}

/// Shared with the panel's Output section: both edit `AppModel.exportSettings`.
struct ExportSettingsForm: View {
    @Bindable var model: AppModel

    var body: some View {
        Form {
            LabeledContent(String(localized: "Folder", comment: "Export palette label")) {
                HStack {
                    Text(model.exportSettings.folder?.path(percentEncoded: false)
                         ?? String(localized: "None", comment: "No export folder chosen"))
                        .lineLimit(1)
                        .truncationMode(.head)
                    Button(String(localized: "Choose…", comment: "Button")) {
                        ExportFolderPanel.choose(for: NSApp.keyWindow, model: model)
                    }
                }
            }
            Section(String(localized: "File name", comment: "Export palette label")) {
                ExportNameBuilder(model: model)
            }
            Section(String(localized: "Batch sub-folder", comment: "Settings > Export: section title")) {
                Toggle(String(localized: "One sub-folder per batch", comment: "Settings > Export: switch"),
                       isOn: $model.exportSettings.usesBatchFolder)
                if model.exportSettings.usesBatchFolder {
                    Picker(String(localized: "Batch name", comment: "Settings > Export: how the batch sub-folder is named (free name or date)"),
                           selection: $model.exportSettings.batchNaming) {
                        Text("Free name", comment: "Settings > Export: batch sub-folder named as typed")
                            .tag(ExportSettings.BatchNaming.name)
                        Text("Date", comment: "File name token button").tag(ExportSettings.BatchNaming.date)
                    }
                    if model.exportSettings.batchNaming == .name {
                        TextField(String(localized: "Batch", comment: "File name token button: batch sub-folder name {batch}"),
                                  text: $model.exportSettings.batchName,
                                  prompt: Text("Date if empty", comment: "Settings > Export: placeholder of the batch name field"))
                    }
                }
                Text("Created in the export folder with the first file. {batch} puts its name in file names.",
                     comment: "Settings > Export: note under the batch sub-folder settings; {batch} is a file name token, not translated")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section(String(localized: "After a scan", comment: "Settings > Export: section title")) {
                Toggle(String(localized: "Also save a raw TIFF", comment: "Settings > Export: checkbox"),
                       isOn: $model.exportSettings.savesRawTIFF)
                Text("The master is always a DNG: linear, still a negative, locked once written if the disk allows it. The raw TIFF holds the same pixels, next to the master.",
                     comment: "Settings > Export: note under Also save a raw TIFF")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Toggle(String(localized: "Also export after each scan",
                              comment: "Settings > Export: switch, after the master an export as File > Export would write it"),
                       isOn: $model.exportSettings.exportsAfterScan)
                    .help(Text("After the master, writes the export as File › Export… would (type and settings of the Output tab).",
                               comment: "Tooltip of Settings > Export > Also export after each scan"))
                TextField(String(localized: "Scanner owner", comment: "Settings > Export: owner of the scanner, written in each master DNG"),
                          text: $model.exportSettings.scannerOwner,
                          prompt: Text("Not written", comment: "Placeholder of an empty field whose value is not written: Settings > Export > Scanner owner, Settings > Metadata fields"))
                    .help(Text("Written in each master (Owner field in Lightroom). Nothing is written when empty.",
                               comment: "Tooltip of Settings > Export > Scanner owner"))
            }
            Section(String(localized: "After an export", comment: "Settings > Export: section title")) {
                Picker(String(localized: "Open with", comment: "Settings > Export: application that opens each exported file"),
                       selection: openWith) {
                    ForEach(OpenAfterExport.allCases, id: \.self) { Text(Strings.openAfterExport($0)).tag($0) }
                }
                .help(Text("Opens each exported file in this application.", comment: "Tooltip of Settings > Export > Open with"))
                if model.exportSettings.openAfterExport == .other {
                    LabeledContent(String(localized: "Application", comment: "Settings > Export: the application chosen for Open with")) {
                        HStack {
                            if let application = model.exportSettings.openApplication {
                                Text(verbatim: ExportOpener.displayName(of: application))
                            } else {
                                Text("None", comment: "No export folder chosen")
                            }
                            Button(String(localized: "Choose Application…",
                                          comment: "Settings > Export: button choosing the application of Open with")) {
                                _ = ExportOpener.chooseApplication(model: model)
                            }
                            .help(Text("Chooses the application that opens each exported file.",
                                       comment: "Tooltip of Settings > Export > Choose Application…"))
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    /// "Other Application…" without an application chosen asks for one at
    /// once; Cancel goes back to the previous choice.
    private var openWith: Binding<OpenAfterExport> {
        Binding {
            model.exportSettings.openAfterExport
        } set: { choice in
            if choice == .other, model.exportSettings.openApplication == nil,
               !ExportOpener.chooseApplication(model: model) { return }
            model.exportSettings.openAfterExport = choice
        }
    }
}

private struct ScannerSettings: View {
    @Bindable var model: AppModel

    var body: some View {
        @Bindable var settings = model.settings
        Form {
            Picker(String(localized: "Source", comment: "Panel label: scanner source"), selection: $model.source) {
                ForEach(ScannerSourceKind.allCases, id: \.self) { Text(Strings.source($0)).tag($0) }
            }
            .disabled(model.session.isBusy || model.discoveryMode)
            if model.discoveryMode {
                Text(Strings.sourceInDiscovery)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text("Read Identity is in Scanner > Scanner Information (\(AppShortcut.scannerInformation.shortcut?.display(names: Strings.keyNames) ?? "")); the state is in the bottom bar.",
                 comment: "Settings > Scanner note; %@ is the shortcut of Scanner Information (⌘I), from the shortcuts' own source")
                .font(.caption)
                .foregroundStyle(.secondary)
            Picker(String(localized: "Source at launch", comment: "Setting"), selection: $settings.startupSource) {
                ForEach(StartupSource.allCases, id: \.self) { Text(Strings.startupSource($0)).tag($0) }
            }
            Text(Strings.launchPresenceNote)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
    }
}
