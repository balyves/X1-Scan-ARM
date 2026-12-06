// SPDX-License-Identifier: MIT
#if DEBUG
import AppKit
import SwiftUI
import WebKit
import X1ScanCore

/// Debug builds only: lets a developer check the window without screen
/// recording permission. Launch arguments:
///   -X1ScanSnapshot <path.png>   render the window into a PNG after a few seconds
///   -X1ScanAutoPreview YES       start a preview on the virtual X1 at launch
///   -X1ScanHidePanel YES         hide the settings panel
///   -X1ScanNoScannerRegistry C   no X1, invented registry C (none, nodriver, ok) for the model
///   -X1ScanDiscoveryRoundTrip YES  enter then leave discovery mode, print the sheet and the
///                                installation check, quit (with -X1ScanNoScannerRegistry)
///   -X1ScanZoomFill YES          Fill Window instead of the startup zoom
///   -X1ScanOpenHistogram YES     unfold the histogram in the panel
///   -X1ScanQuarterTurns <n>      turn the image n quarters clockwise (lot 1)
///   -X1ScanMirror YES            mirror the image (lot 1)
///   -X1ScanZones YES             show the exposure zones over the preview (lot 1)
///   -X1ScanGrid <kind>           show the grid: thirds, fine or centre (lot 1)
///   -X1ScanCropDemo YES          draw a centred crop on the preview before the snapshot
///                                (needs -X1ScanAutoPreview YES)
///   -X1ScanTool <tool>           select a tool: hand, zoom, crop, straighten (lot 1), basePipette, greyPipette
///   -X1ScanAngle <degrees>       fine angle, after the crop demo (lot 1)
///   -X1ScanGreyAt <x,y>          the grey pipette's click at this source pixel, called on the
///                                model (no event); prints what it set (lot 3b)
///   -X1ScanFold <sections>       fold these panel sections, e.g. 'conversion,tones' (lot 3b; saved
///                                with the panel layout, as -X1ScanTab)
///   -X1ScanTab <tab>             show a panel tab: prepare, develop, output (lot 1b, 3a; Scan in Prepare since 2026-12-02)
///   -X1ScanOpen <path>           open a master DNG or a 3F first, read only (lot 3a)
///   -X1ScanBatch <folder>        export the 3F files of this folder as Output says, print the
///                                report, quit (lot 4, step D); -X1ScanBatchOutput <folder> exports
///                                there (saved as Output's folder)
///   -X1ScanImportPresets <path> import these presets into -X1ScanPresetsFolder, print the report
///                                and the menu's groups, quit (lot 4, step C)
///   -X1ScanPresetsFolder <path>  read the FlexColor presets of this folder instead of
///                                Application Support (lot 4, step C; with -X1ScanOpen)
///   -X1ScanPreset <id>           then choose this preset, e.g. 'BRAND/Film 06-231.xml'
///   -X1ScanFilm <type>           then convert it: positive, colorNegative, blackAndWhiteNegative (lot 3a);
///                                without -X1ScanOpen, the preview once received
///   -X1ScanTones <plist>         then these tones, e.g. '{rendering=standard;exposure=0.3;}' (lot 3b)
///   -X1ScanMeasurePoints <x,y;…> then freeze these points of Measures (lot 3c), e.g. '600,300;1400,500'
///   -X1ScanLoupeSnapshot <path>  write the pipettes' loupe and the grey pipette's messages, quit (lot 3c)
///   -X1ScanZoom <percent>        then this zoom, e.g. 100 (lot 3c: the navigator)
///   -X1ScanCompare <mode>        then before / after: simple, sideBySide, split (lot 3c); with
///                                -X1ScanShowBefore YES (B held), -X1ScanCompareSwap YES,
///                                -X1ScanBeforeSource original or baseConversion (saved, as the menu)
///   -X1ScanPrintTooltips YES     print every tooltip with a shortcut (in the launch's language), quit
///   -X1ScanPanelWidth <points>   panel width (bounded to 280-480; saved like a drag)
///   -X1ScanAspect <a>            crop proportions: free, original or W:H, e.g. 24:36
///   -X1ScanKeyProbe YES          click the tabs and a field, press C or R after each, print
///                                the keyboard focus and the tool selected, quit (KeyProbe)
///   -X1ScanAngleProbe YES        type angles in the Angle field: Return, Enter, Reset and Esc
///                                with a value typed (needs -X1ScanAutoPreview YES; AngleProbe)
///   -X1ScanDragProbe YES         drag the divider with synthetic mouse events: to the right edge
///                                (settings panel hidden, tool column kept), back, ⌥⌘P's and a
///                                tab's commands; -X1ScanDragProbeFullScreen YES in full screen;
///                                print the states, put the layout back, quit
///   -X1ScanResizeProbe YES       resize the window, move the divider, hide and show the panel,
///                                print the sizes, put the window frame and panel layout back, quit
///   -X1ScanInstallationSnapshot <path>  write the installation check's view, quit; with
///                                -X1ScanInstallationCase none, nodriver, ok (invented) or real;
///                                -X1ScanDark YES in dark mode; -X1ScanInstallationLater YES: the
///                                first launch's presets offer (no preset, Later)
///   -X1ScanHelpSnapshot <path>   open the help window, write it (<path>, sidebar) and its page
///                                (<path>-page.png, `WKWebView.takeSnapshot`), quit (lot A)
///   -X1ScanHelpPage <id[#anchor]> the help page to open (default: index)
///   -X1ScanHelpSearch <text>     typed into the help's search field
///   -X1ScanDiscovery YES         enter discovery mode at launch (lot A)
///   -X1ScanIssueSnapshot <path>  write the message of -X1ScanIssue <id> (default no-scanner),
///                                Details unfolded with -X1ScanIssueDetails YES, then quit (lot A)
/// The snapshot also writes each Settings pane, Scanner Information and the
/// About panel (`<path>-settings-<n>.png`, `<path>-info.png`,
/// `<path>-floating-*.png`), serial always masked.
/// These arguments change the saved panel layout like a user would.
/// Never used against the real scanner: the preview only runs on the virtual X1.
/// Write the PNGs outside the repository: they show the counters and the
/// (masked) serial number of the capture.
@MainActor
enum DebugSnapshot {
    static func run(window: NSWindow?, model: AppModel) {
        if let path = UserDefaults.standard.string(forKey: "X1ScanLoupeSnapshot") {
            loupeSnapshot(to: path)
            NSApp.terminate(nil)
            return
        }
        let arguments = UserDefaults.standard
        if arguments.bool(forKey: "X1ScanPrintTooltips") {
            for tooltip in ShortcutTooltip.allCases {
                FileHandle.standardError.write(Data("TOOLTIP \(tooltip.rawValue): \(Strings.tooltip(tooltip))\n".utf8))
            }
            NSApp.terminate(nil)
            return
        }
        if arguments.bool(forKey: "X1ScanDiscoveryRoundTrip") {
            discoveryRoundTrip(window: window, model: model)
            return
        }
        if let path = arguments.string(forKey: "X1ScanIssueSnapshot") {
            let id = arguments.string(forKey: "X1ScanIssue").flatMap(IssueID.init(rawValue:)) ?? .noScanner
            let issue = UserIssue(id, context: String(localized: "The preview stopped after an anomaly", comment: "Alert title"),
                                  extraSteps: id.isSafetyStop ? [Strings.powerCycleBeforeAnything] : [],
                                  details: "preview stopped at step 42 (5a 00 20 01 00 00 00 22 00 00): example details")
            let actions = [IssueAction(title: String(localized: "OK", comment: "Button"), isDefault: true) {}]
            render(AnyView(IssueView(issue: issue, actions: actions, detailsShown: arguments.bool(forKey: "X1ScanIssueDetails"),
                                     help: {}).background(Color(nsColor: .windowBackgroundColor))), to: path)
            NSApp.terminate(nil)
            return
        }
        if let path = arguments.string(forKey: "X1ScanInstallationSnapshot") {
            installationSnapshot(to: path, case: arguments.string(forKey: "X1ScanInstallationCase") ?? "none", model: model)
            return
        }
        if let path = arguments.string(forKey: "X1ScanHelpSnapshot") {
            helpSnapshot(to: path, arguments: arguments)
            return
        }
        // Lot 4, step C: presets imported into -X1ScanPresetsFolder (never the user's own), report printed, quit.
        if let source = arguments.string(forKey: "X1ScanImportPresets"), let folder = arguments.string(forKey: "X1ScanPresetsFolder") {
            model.flexColorPresetsFolder = URL(filePath: folder, directoryHint: .isDirectory)
            let report = model.importFlexColorPresets(from: [URL(filePath: source)])
            var text = "IMPORT \(Strings.flexColorImportReport(report))\n"
            for group in model.flexColorPresets.groups {
                let brands = group.brands.map { "\($0.name) \($0.films.count)" }.joined(separator: ", ")
                text += "TYPE \(group.filmType.map(Strings.filmType) ?? "?"): standard \(group.standard.map(\.name)); \(brands)\n"
            }
            text += "ASIDE \(model.flexColorPresets.setAside.count)\n"
            FileHandle.standardError.write(Data(text.utf8))
            NSApp.terminate(nil)
            return
        }
        // Lot 4, step D: a batch of 3F files exported as Output says; its report printed, quit.
        if let folder = arguments.string(forKey: "X1ScanBatch") {
            // Into this folder (saved like a choice in Output: save the preferences first).
            if let output = arguments.string(forKey: "X1ScanBatchOutput") {
                model.exportSettings.folder = URL(filePath: output, directoryHint: .isDirectory)
            }
            Task { @MainActor in
                let report = await model.exportFlexColorBatch([URL(filePath: folder)])
                FileHandle.standardError.write(Data("BATCH \(Strings.flexColorBatchTitle)\n\(Strings.flexColorBatchReport(report))\n".utf8))
                NSApp.terminate(nil)
            }
            return
        }
        if arguments.bool(forKey: "X1ScanDiscovery") { model.enterDiscovery(sampleSuffix: Strings.discoverySuffix) }
        if arguments.bool(forKey: "X1ScanHidePanel"), !model.panel.layout.isHidden { model.panel.toggleHidden() }
        if arguments.bool(forKey: "X1ScanZoomFill") { model.zoomToFill() }
        if arguments.bool(forKey: "X1ScanOpenHistogram"), model.panel.layout.isFolded(.histogram) {
            model.panel.toggleFolded(.histogram)
        }
        for _ in 0..<max(arguments.integer(forKey: "X1ScanQuarterTurns"), 0) { model.rotateClockwise() }
        if arguments.bool(forKey: "X1ScanMirror") { model.mirrorHorizontally() }
        if arguments.bool(forKey: "X1ScanZones") { model.showsExposureZones = true }
        if let tab = arguments.string(forKey: "X1ScanTab").flatMap(PanelTab.init(rawValue:)) { model.panel.select(tab) }
        for name in (arguments.string(forKey: "X1ScanFold") ?? "").split(separator: ",") {
            if let section = PanelSection(rawValue: String(name)) { model.panel.setFolded(section, true) }
        }
        if arguments.object(forKey: "X1ScanPanelWidth") != nil { model.panel.setWidth(arguments.double(forKey: "X1ScanPanelWidth")) }
        if let aspect = arguments.string(forKey: "X1ScanAspect") {
            let parts = aspect.split(separator: ":").compactMap { Double($0) }
            if aspect == "free" {
                model.setCropAspect(.free)
            } else if aspect == "original" {
                model.setCropAspect(.original)
            } else if parts.count == 2, let ratio = CropAspect.custom(parts[0], parts[1]) {
                model.setCropAspect(ratio)  // validated as the Custom… popover does
            } else {
                FileHandle.standardError.write(Data("X1ScanAspect: \(aspect) not understood\n".utf8))
            }
        }
        if let kind = arguments.string(forKey: "X1ScanGrid").flatMap(GridKind.init(rawValue:)) { model.showGrid(kind) }
        if arguments.bool(forKey: "X1ScanAutoPreview") { model.startPreview() }
        if arguments.bool(forKey: "X1ScanKeyProbe"), let window { KeyProbe.run(window: window, model: model) }
        if arguments.bool(forKey: "X1ScanAngleProbe"), let window { AngleProbe.run(window: window, model: model) }
        if arguments.bool(forKey: "X1ScanDragProbe"), let window {
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1))
                await dragProbe(window: window, model: model, fullScreen: arguments.bool(forKey: "X1ScanDragProbeFullScreen"))
                NSApp.terminate(nil)
            }
        }
        if arguments.bool(forKey: "X1ScanResizeProbe"), let window {
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1))
                @MainActor func report(_ label: String) {
                    let split = (window.contentViewController as? NSSplitViewController)?.splitView
                    let widths = split?.arrangedSubviews.map { Int($0.frame.width) } ?? []
                    FileHandle.standardError.write(Data("PROBE \(label): window=\(window.frame.size) min=\(window.minSize) max=\(window.maxSize) contentMin=\(window.contentMinSize) panes=\(widths)\n".utf8))
                }
                report("start")
                let savedFrame = window.frame
                let savedLayout = model.panel.layout
                var frame = window.frame
                frame.size = NSSize(width: frame.width + 300, height: frame.height + 100)
                window.setFrame(frame, display: true)
                report("bigger")
                frame.size = NSSize(width: 900, height: 560)
                window.setFrame(frame, display: true)
                report("smaller")
                if let controller = window.contentViewController as? NSSplitViewController {
                    let split = controller.splitView
                    // Each bound of the panel (tool column included), then beyond both.
                    let tool = PanelColumnView.toolWidth
                    for width in [InspectorLayout.minimumWidth + tool, InspectorLayout.maximumWidth + tool,
                                  InspectorLayout.minimumWidth + tool - 40, InspectorLayout.maximumWidth + tool + 120] {
                        split.setPosition(split.bounds.width - width - split.dividerThickness, ofDividerAt: 0)
                        try? await Task.sleep(for: .milliseconds(300))
                        report("divider \(Int(width))")
                    }
                }
                window.layoutIfNeeded()
                report("after layout")
                let before = model.panel.layout.width
                model.panel.toggleHidden()
                try? await Task.sleep(for: .milliseconds(300))
                model.panel.toggleHidden()
                try? await Task.sleep(for: .milliseconds(500))
                FileHandle.standardError.write(Data("PROBE hide/show: width \(before) -> \(model.panel.layout.width)\n".utf8))
                report("after hide/show")
                // Put back what the probe changed (window frame and panel layout are saved).
                model.panel.layout = savedLayout
                window.setFrame(savedFrame, display: false)
                NSApp.terminate(nil)
            }
        }
        guard let path = arguments.string(forKey: "X1ScanSnapshot"), let window else { return }
        Task { @MainActor in
            // Lot 3a: a file opened first (a master DNG or a 3F), read only.
            if let file = arguments.string(forKey: "X1ScanOpen") {
                if case .failure(let error) = await model.openImage(at: URL(filePath: file)) {
                    FileHandle.standardError.write(Data("X1ScanOpen: \(error)\n".utf8))
                }
                if let film = arguments.string(forKey: "X1ScanFilm").flatMap(FilmType.init(rawValue:)) { model.setFilmType(film) }
                // Lot 4, step C: presets from a folder of the test's own, then one chosen.
                if let folder = arguments.string(forKey: "X1ScanPresetsFolder") {
                    model.flexColorPresetsFolder = URL(filePath: folder, directoryHint: .isDirectory)
                    model.reloadFlexColorPresets()
                }
                if let id = arguments.string(forKey: "X1ScanPreset") {
                    if let preset = model.flexColorPresets.preset(id: id) {
                        model.chooseFlexColorPreset(preset)
                    } else {
                        FileHandle.standardError.write(Data("X1ScanPreset: \(id) not found\n".utf8))
                    }
                }
            }
            try? await Task.sleep(for: .seconds(arguments.bool(forKey: "X1ScanAutoPreview") ? 7 : 2))
            if arguments.string(forKey: "X1ScanOpen") == nil,
               let film = arguments.string(forKey: "X1ScanFilm").flatMap(FilmType.init(rawValue:)) { model.setFilmType(film) }
            // An old-style property list (the argument domain's syntax), its values strings:
            // numbers and YES / NO made JSON values again.
            if let value = arguments.object(forKey: "X1ScanTones") {
                let dictionary = (value as? [String: Any] ?? [:]).mapValues { (item: Any) -> Any in
                    guard let text = item as? String else { return item }
                    if let number = Double(text) { return number }
                    if text == "YES" || text == "NO" { return text == "YES" }
                    return text
                }
                let data = try? JSONSerialization.data(withJSONObject: dictionary)
                if !dictionary.isEmpty, let data, let tones = try? JSONDecoder().decode(ToneSettings.self, from: data) {
                    model.setTones(tones)
                } else {
                    FileHandle.standardError.write(Data("X1ScanTones: \(value) not understood\n".utf8))
                }
            }
            if arguments.bool(forKey: "X1ScanCropDemo") {
                // In preview pixels, on the final size (not the rows received so far).
                if let image = model.currentImage {
                    model.cropRect = PixelRect(x: image.width / 4, y: image.expectedHeight / 4,
                                               width: image.width / 2, height: image.expectedHeight / 2)
                } else {
                    FileHandle.standardError.write(Data("X1ScanCropDemo: no preview image, no crop drawn\n".utf8))
                }
            }
            if arguments.object(forKey: "X1ScanAngle") != nil { model.setCropAngle(arguments.double(forKey: "X1ScanAngle")) }
            if let tool = arguments.string(forKey: "X1ScanTool").flatMap(Tool.init(rawValue:)) { model.tools.selected = tool }
            // The grey pipette's click, called on the model (no event): what it measured and set.
            if let place = arguments.string(forKey: "X1ScanGreyAt") {
                let parts = place.split(separator: ",").compactMap { Int($0) }
                for _ in 0..<40 where model.densityWindowShown == nil { try? await Task.sleep(for: .milliseconds(250)) }
                if parts.count == 2 {
                    let before = model.colorSettings.global
                    let done = model.measureNeutral(at: PixelCoordinate(x: parts[0], y: parts[1]))
                    FileHandle.standardError.write(Data("""
                        X1ScanGreyAt: tool=\(model.tools.selected) measured=\(done) failure=\(String(describing: model.greyPipetteFailure)) \
                        global \(before) -> \(model.colorSettings.global)

                        """.utf8))
                    try? await Task.sleep(for: .seconds(2))
                }
            }
            // A conversion asked: its first render (the GPU kernel compiled, the image measured)
            // and the measures of the rendering arrived first, 10 s at most (lot 3c).
            if arguments.string(forKey: "X1ScanFilm") != nil {
                for _ in 0..<100 where model.renderingCurve == nil || model.renderClipping == nil {
                    try? await Task.sleep(for: .milliseconds(100))
                }
            }
            // A zoom once the image is there (lot 3c: the navigator shows when the image overflows).
            if arguments.double(forKey: "X1ScanZoom") > 0 {
                model.zoom(to: arguments.double(forKey: "X1ScanZoom") / 100)
                try? await Task.sleep(for: .milliseconds(500))
            }
            // Before / after (lot 3c, step D).
            if let mode = arguments.string(forKey: "X1ScanCompare").flatMap(CompareMode.init(rawValue:)) { model.compareMode = mode }
            if arguments.bool(forKey: "X1ScanShowBefore") { model.showingBefore = true }
            if arguments.bool(forKey: "X1ScanCompareSwap") { model.compareSwapped = true }
            if let source = arguments.string(forKey: "X1ScanBeforeSource").flatMap(BeforeSource.init(rawValue:)) {
                model.beforeSource = source
            }
            if arguments.string(forKey: "X1ScanCompare") != nil || arguments.bool(forKey: "X1ScanShowBefore") {
                for _ in 0..<100 where model.beforeImage == nil { try? await Task.sleep(for: .milliseconds(100)) }
                try? await Task.sleep(for: .milliseconds(500))
            }
            // Frozen points of Measures (lot 3c), as a ⌥-click with the hand would.
            for pair in (arguments.string(forKey: "X1ScanMeasurePoints") ?? "").split(separator: ";") {
                let xy = pair.split(separator: ",").compactMap { Int($0) }
                if xy.count == 2 { model.toggleMeasurePoint(at: PixelCoordinate(x: xy[0], y: xy[1])) }
            }
            model.pointer = PixelCoordinate(x: 1000, y: 400)
            try? await Task.sleep(for: .milliseconds(300))
            FileHandle.standardError.write(Data("""
                state=\(model.session.state) lines=\(model.session.progress.linesReceived) \
                image=\(model.displayImage.map { "\($0.width)x\($0.height)" } ?? "nil") \
                viewport=\(model.viewport.magnification) mode=\(model.viewport.mode) view=\(model.viewSize) \
                histogram=\(model.histogram.pixelCount) reading=\(String(describing: model.pointerReading)) \
                points=\(model.measurePoints.map { "\($0.number)@\($0.pixel.x),\($0.pixel.y)" }) \
                rendered=\(model.renderedHistogram.pixelCount) clipping=\(String(describing: model.renderClipping)) \
                curve=\(model.renderingCurve != nil) range=\(String(describing: model.densityClipping))

                """.utf8))
            // The navigator alone (lot 3c): cacheDisplay does not draw its Canvas. The part
            // shown is the view's size around the document's centre, as after a zoom.
            if arguments.double(forKey: "X1ScanZoom") > 0 {
                let area = CanvasVisibleArea()
                let document = model.viewport.documentSize
                let shown = CGSize(width: model.viewSize.width / model.viewport.magnification,
                                   height: model.viewSize.height / model.viewport.magnification)
                area.rect = CGRect(x: (document.width - shown.width) / 2, y: (document.height - shown.height) / 2,
                                   width: shown.width, height: shown.height)
                let renderer = ImageRenderer(content: NavigatorView(model: model, area: area) { _ in })
                renderer.scale = 2
                if let image = renderer.cgImage {
                    let navigatorRep = NSBitmapImageRep(cgImage: image)
                    try? navigatorRep.representation(using: .png, properties: [:])?
                        .write(to: URL(filePath: path.replacingOccurrences(of: ".png", with: "-navigator.png")))
                }
            }
            guard let view = window.contentView,
                  let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
            view.cacheDisplay(in: view.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: URL(filePath: path))
            // Each split pane on its own as well (glass is not rendered by cacheDisplay).
            if let split = window.contentViewController as? NSSplitViewController {
                for (index, item) in split.splitViewItems.enumerated() {
                    let pane = item.viewController.view
                    guard let paneRep = pane.bitmapImageRepForCachingDisplay(in: pane.bounds) else { continue }
                    pane.cacheDisplay(in: pane.bounds, to: paneRep)
                    let panePath = path.replacingOccurrences(of: ".png", with: "-pane\(index).png")
                    try? paneRep.representation(using: .png, properties: [:])?.write(to: URL(filePath: panePath))
                }
            }
            render(AnyView(ScannerInfoView(model: model, alwaysMasksSerial: true)),
                   to: path.replacingOccurrences(of: ".png", with: "-info.png"))
            let settings = SettingsWindowController(model: model)
            if let settingsWindow = settings.window, let tabs = settingsWindow.contentViewController as? NSTabViewController {
                for index in tabs.tabViewItems.indices {
                    tabs.selectedTabViewItemIndex = index
                    // Long enough for the window to finish resizing to the pane's height.
                    try? await Task.sleep(for: .milliseconds(1_200))
                    guard let view = settingsWindow.contentView,
                          let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { continue }
                    view.cacheDisplay(in: view.bounds, to: rep)
                    try? rep.representation(using: .png, properties: [:])?
                        .write(to: URL(filePath: path.replacingOccurrences(of: ".png", with: "-settings-\(index).png")))
                }
            }
            // The About panel, with both licences (written as -floating-panel).
            (NSApp.delegate as? AppDelegate)?.showAbout(nil)
            try? await Task.sleep(for: .milliseconds(500))
            // Other panels (colour panel excluded).
            for panel in NSApp.windows where panel is NSPanel && panel.isVisible && !(panel is NSColorPanel) {
                guard let view = panel.contentView, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)
                else { continue }
                view.cacheDisplay(in: view.bounds, to: rep)
                let name = panel.identifier?.rawValue ?? "panel"
                try? rep.representation(using: .png, properties: [:])?
                    .write(to: URL(filePath: path.replacingOccurrences(of: ".png", with: "-floating-\(name).png")))
            }
            NSApp.terminate(nil)
        }
    }

    /// Drags the divider with synthetic mouse events (as a user would): to
    /// the right edge (the settings panel hides, the tool column stays), then
    /// from the edge back (it shows again), then ⌥⌘P's command and a tab's;
    /// optionally in full screen. Reports on stderr; puts back the layout.
    private static func dragProbe(window: NSWindow, model: AppModel, fullScreen: Bool) async {
        guard let split = (window.contentViewController as? NSSplitViewController)?.splitView else { return }
        let savedLayout = model.panel.layout
        let savedFrame = window.frame
        if model.panel.layout.isHidden {
            model.panel.toggleHidden()
            try? await Task.sleep(for: .milliseconds(500))
        }
        if fullScreen {
            window.toggleFullScreen(nil)
            try? await Task.sleep(for: .seconds(2))
        }
        func report(_ label: String) {
            let widths = split.arrangedSubviews.map { Int($0.frame.width.rounded()) }
            FileHandle.standardError.write(Data("PROBE \(label): hidden=\(model.panel.layout.isHidden) width=\(Int(model.panel.layout.width)) panes=\(widths) fullScreen=\(window.styleMask.contains(.fullScreen))\n".utf8))
        }
        func drag(toX x: CGFloat) async {
            let dividerX = split.arrangedSubviews[0].frame.maxX + split.dividerThickness / 2
            let y = split.bounds.midY
            let start = split.convert(NSPoint(x: dividerX, y: y), to: nil)
            let end = split.convert(NSPoint(x: x, y: y), to: nil)
            func event(_ type: NSEvent.EventType, _ point: NSPoint) -> NSEvent? {
                NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                   windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)
            }
            // The split view's tracking loop takes the drags and the release from the queue.
            for step in 1...10 {
                let point = NSPoint(x: start.x + (end.x - start.x) * CGFloat(step) / 10, y: start.y)
                if let moved = event(.leftMouseDragged, point) { NSApp.postEvent(moved, atStart: false) }
            }
            if let up = event(.leftMouseUp, end) { NSApp.postEvent(up, atStart: false) }
            if let down = event(.leftMouseDown, start) { window.sendEvent(down) }
            try? await Task.sleep(for: .milliseconds(500))
        }
        report("start")
        await drag(toX: split.bounds.width - 120)
        report("drag to 120 from the edge (past the threshold: hidden, width kept)")
        await drag(toX: split.bounds.width - 400)
        report("drag from the edge to 400 (shown)")
        await drag(toX: split.bounds.width - 300)
        report("drag to 300 (shown, narrower)")
        await drag(toX: split.bounds.width - 2)
        report("drag to the edge (hidden, the width of before the drag kept)")
        model.panel.toggleHidden()
        try? await Task.sleep(for: .milliseconds(500))
        report("toggle (shown at the kept width)")
        model.panel.toggleHidden()
        try? await Task.sleep(for: .milliseconds(500))
        report("toggle (hidden)")
        model.panel.select(.output)
        model.panel.layout.isHidden = false
        try? await Task.sleep(for: .milliseconds(500))
        report("tab (shown)")
        if fullScreen {
            window.toggleFullScreen(nil)
            try? await Task.sleep(for: .seconds(2))
        }
        model.panel.layout = savedLayout
        window.setFrame(savedFrame, display: false)
    }

    /// `-X1ScanDiscoveryRoundTrip YES` (with `-X1ScanNoScannerRegistry`):
    /// after the launch's presence check, enters discovery mode, leaves it,
    /// and prints what is shown each time (the main window's sheet, the
    /// installation check), then quits.
    private static func discoveryRoundTrip(window: NSWindow?, model: AppModel) {
        Task { @MainActor in
            @MainActor func report(_ label: String) {
                let sheet = window?.attachedSheet?.identifier?.rawValue ?? "none"
                let assistant = (NSApp.delegate as? AppDelegate)?.installationCheckShown ?? false
                FileHandle.standardError.write(Data(
                    "ROUNDTRIP \(label): detection=\(model.detection) sheet=\(sheet) assistant=\(assistant)\n".utf8))
            }
            try? await Task.sleep(for: .seconds(2))
            report("launch")
            if let sheet = window?.attachedSheet { window?.endSheet(sheet) }
            (NSApp.delegate as? AppDelegate)?.installationControllerForDebug?.close()
            model.enterDiscovery(sampleSuffix: Strings.discoverySuffix)
            try? await Task.sleep(for: .seconds(1))
            report("discovery")
            model.leaveDiscovery()
            try? await Task.sleep(for: .seconds(2))
            report("left")
            exit(0)  // a sheet left open would hold NSApp.terminate
        }
    }

    /// `-X1ScanNoScannerRegistry none|nodriver|ok`: the model's presence check
    /// finds no X1 and its installation check reads this invented registry
    /// (nothing read from the Mac's), to try the launch and the end of
    /// discovery mode without a scanner (with `-StartupSource real`). Any
    /// other name gives no invented registry ("real" included): the normal
    /// presence check.
    nonisolated static func noScannerRegistry() -> InstallationSnapshot? {
        guard let name = UserDefaults.standard.string(forKey: "X1ScanNoScannerRegistry") else { return nil }
        return inventedRegistry(name)
    }

    nonisolated private static func inventedRegistry(_ name: String) -> InstallationSnapshot? {
        let tahoe = InstallationSnapshot.SystemVersion(major: 26, minor: 1, patch: 0)
        let driver = FireWireController(drivers: [Driver(className: "IOUserService", userClass: "ExampleDriver")])
        return switch name {
        case "nodriver": InstallationSnapshot(system: tahoe, controllers: [FireWireController(drivers: [])], scannerDescription: nil)
        case "ok": InstallationSnapshot(system: tahoe, controllers: [driver], scannerDescription: "Example scanner")
        case "real": nil
        default: InstallationSnapshot(system: tahoe, controllers: [], scannerDescription: nil)
        }
    }

    /// The installation check's view on an invented registry (none: nothing
    /// plugged in; nodriver: the adapter without a driver; ok: everything),
    /// or this Mac's (real, read only), then quit.
    private static func installationSnapshot(to path: String, case name: String, model: AppModel) {
        Task { @MainActor in
            // The first launch's offer (lot 4): no preset (an empty folder of its own), and Later.
            var later: (() -> Void)?
            if UserDefaults.standard.bool(forKey: "X1ScanInstallationLater") {
                model.flexColorPresetsFolder = FileManager.default.temporaryDirectory.appending(path: "X1ScanNoPresets-\(UUID().uuidString)")
                model.reloadFlexColorPresets()
                later = {}
            }
            if UserDefaults.standard.bool(forKey: "X1ScanDark") { NSApp.appearance = NSAppearance(named: .darkAqua) }
            let invented: InstallationSnapshot? = inventedRegistry(name)
            let monitor = invented.map { snapshot in InstallationMonitor(read: { snapshot }) } ?? InstallationMonitor()
            await monitor.refresh()
            render(AnyView(InstallationCheckView(monitor: monitor, model: model, later: later).background(Color(nsColor: .windowBackgroundColor))), to: path)
            NSApp.terminate(nil)
        }
    }

    /// The help window at a page (and a search), then quit.
    private static func helpSnapshot(to path: String, arguments: UserDefaults) {
        Task { @MainActor in
            guard let delegate = NSApp.delegate as? AppDelegate else { return }
            let target = (arguments.string(forKey: "X1ScanHelpPage") ?? HelpLibrary.pageIDs[0])
                .split(separator: "#", maxSplits: 1).map(String.init)
            delegate.showHelp(page: target[0], anchor: target.count > 1 ? target[1] : nil)
            if let query = arguments.string(forKey: "X1ScanHelpSearch") { delegate.helpControllerForDebug?.model.query = query }
            try? await Task.sleep(for: .seconds(2))
            if let view = delegate.helpControllerForDebug?.window?.contentView {
                if let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                    view.cacheDisplay(in: view.bounds, to: rep)
                    try? rep.representation(using: .png, properties: [:])?.write(to: URL(filePath: path))
                }
                if let web = firstSubview(of: WKWebView.self, in: view),
                   let image = try? await web.takeSnapshot(configuration: nil),
                   let tiff = image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) {
                    try? rep.representation(using: .png, properties: [:])?
                        .write(to: URL(filePath: path.replacingOccurrences(of: ".png", with: "-page.png")))
                }
            }
            NSApp.terminate(nil)
        }
    }

    private static func firstSubview<T: NSView>(of type: T.Type, in view: NSView) -> T? {
        if let match = view as? T { return match }
        for subview in view.subviews { if let match = firstSubview(of: type, in: subview) { return match } }
        return nil
    }

    /// The pipettes' loupe with its warnings and the grey pipette's messages
    /// (lot 3c, step E), each rendered alone: `<path>-base.png`, `-grey.png`, `-failures.png`.
    private static func loupeSnapshot(to path: String) {
        // A noisy area: not uniform, so that the warning shows.
        let side = 40
        var state: UInt32 = 7
        var samples: [UInt16] = []
        for _ in 0..<(side * side * 3) {
            state = state &* 1_664_525 &+ 1_013_904_223
            samples.append(UInt16(8_000 + Int(state >> 16) % 30_000))
        }
        guard let reading = LoupeReading.read(samples, width: side, height: side, at: PixelCoordinate(x: 20, y: 20)) else { return }
        func write(_ view: some View, _ suffix: String) {
            let renderer = ImageRenderer(content: view.padding(10).background(Color.gray))
            renderer.scale = 2
            guard let image = renderer.cgImage else { return }
            try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?
                .write(to: URL(filePath: path.replacingOccurrences(of: ".png", with: "-\(suffix).png")))
        }
        write(PixelLoupeView(reading: reading).fixedSize(), "base")
        write(PixelLoupeView(reading: reading, printed: true).fixedSize(), "grey")
        write(VStack(spacing: 6) {
            ForEach([NeutralPipette.Failure.clipped, .outOfRange, .notMeasured], id: \.self) { failure in
                GreyPipetteFailureLabel(failure: failure)  // the overlay's own view
            }
        }.frame(width: 420), "failures")
    }

    private static func render(_ view: AnyView, to path: String) {
        let hosting = NSHostingView(rootView: view)
        let size = hosting.fittingSize
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled],
                              backing: .buffered, defer: false)
        window.contentView = hosting
        hosting.layoutSubtreeIfNeeded()
        guard let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else { return }
        hosting.cacheDisplay(in: hosting.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(filePath: path))
    }
}
#endif
