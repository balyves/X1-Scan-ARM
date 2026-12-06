// SPDX-License-Identifier: MIT
import AppKit
import UniformTypeIdentifiers
import X1Preview
import X1ScanCore

/// The main window: no toolbar (Preview, Stop and Scan are in the settings
/// panel, everything is in the menus), a split view (image area; tool column
/// and settings panel), menu actions and their validation. All decisions
/// come from `AppModel`; this class only forwards and mirrors.
@MainActor
final class MainWindowController: NSWindowController, NSWindowDelegate, NSMenuItemValidation {
    private let model: AppModel
    private let splitController: MainSplitViewController
    private var observers: [Observing] = []
    /// The FlexColor question is on screen (lot 4).
    private var askingFlexColor = false
    private var lastAlertedState: PreviewSession.State?
    private var lastDetection: AppModel.Detection?
    /// Key X in crop mode, wherever the keyboard focus is in the window.
    private var cropKeyMonitor: Any?

    init(model: AppModel) {
        self.model = model
        splitController = MainSplitViewController(model: model)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1280, height: 820),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        window.title = "X1 Scan"
        window.minSize = NSSize(width: 760, height: 520)
        window.collectionBehavior.insert(.fullScreenPrimary)
        window.contentViewController = splitController
        window.setContentSize(NSSize(width: 1280, height: 820))
        window.center()
        window.setFrameAutosaveName("MainWindow")
        super.init(window: window)
        window.delegate = self
        model.undoManager = window.undoManager  // Reset of the Framing section, undone by ⌘Z
        model.greyPipetteActionName = Strings.greyPipetteAction
        model.flexColorRepriseActionName = Strings.flexColorRepriseAction
        model.flexColorPresetActionName = Strings.flexColorPresetAction
        model.reloadFlexColorPresets()
        observers.append(Observing { [weak self] in self?.modelChanged() })
        // A 3F opened with FlexColor settings, Settings › Develop on Ask (lot 4): the question.
        observers.append(Observing { [weak self] in
            guard let self, let reprise = model.pendingFlexColorReprise else { return }
            askFlexColorReprise(reprise)
        })
        // A long export ended: a macOS notification (user's tests of 2026-12-04).
        observers.append(Observing { [weak self] in
            guard let self, let export = model.exportToNotify else { return }
            ExportNotifier.shared.post(export)
            model.exportNotified()
        })
        cropKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged]) { [weak self] event in
            guard let self else { return event }
            if event.type == .flagsChanged {
                // Space held, then ⌘ or ⌥ (lot 3c): the Zoom, in or out, instead of the Hand.
                if self.model.tools.spaceHeld {
                    self.model.tools.spaceZoom = !event.modifierFlags.intersection([.command, .option]).isEmpty
                }
                return event
            }
            if self.pointerKey(event) { return nil }
            // Z released (lot 3c): after being held, or after a click, the tool before comes back.
            if event.type == .keyUp, self.model.tools.springZoom != nil, AppShortcut.tool(.zoom).matches(KeyPress(event)) {
                if let previous = self.model.tools.returnsAfterZoomKey(at: event.timestamp) {
                    self.model.tools.selected = previous
                }
                self.model.tools.springZoom = nil
                return nil
            }
            // B released (lot 3c, step D): the rendering again, wherever the focus went.
            if event.type == .keyUp, self.model.showingBefore,
               AppShortcut.showBefore.matches(KeyPress(event)) {
                self.model.showingBefore = false
                return nil
            }
            guard event.type == .keyDown, let shortcut = self.windowKey(event) else { return event }
            // Held down: one action only; the repeats are swallowed.
            guard !event.isARepeat else { return nil }
            switch shortcut {
            case .swapProportions: self.model.toggleCropPortrait()
            case .done: self.model.finishPipette()  // a pipette only (windowKeys)
            case .escape: self.model.escape()
            case .compareMode:
                self.model.cycleCompareMode()
                announceCompareMode(self.model.compareMode)
            case .showBefore:
                // Held: the before in Simple mode; the other modes show it already.
                if self.model.compareMode == .simple, self.model.currentImage != nil { self.model.showingBefore = true }
            case .tool(let tool):
                // Z: the Zoom, given back to the tool before when Z is held or used (lot 3c).
                let before = self.model.tools.selected
                self.model.tools.springZoom = tool == .zoom && before != .zoom
                    ? ToolState.SpringZoom(previous: before, pressedAt: event.timestamp) : nil
                self.model.tools.selected = tool
                if self.model.tools.selected != tool { NSSound.beep() }  // the base pipette needs a negative
            default: break
            }
            return nil
        }
    }

    /// Single keys handled by the window, whatever has the keyboard focus in
    /// it (a tab, a menu or a checkbox of the panel after a click, the
    /// canvas…), except while text is being typed (a field's editor) or a
    /// sheet is open; other windows (the custom ratio popover, Settings) are
    /// left alone: the tool keys (lot 1b: from any tab, C and R open
    /// Prepare > Framing) and, in crop mode, the swap of width and height
    /// (`AppShortcut.windowKeys`, the source of their tooltips too).
    private func windowKey(_ event: NSEvent) -> AppShortcut? {
        guard let window, event.window === window, window.attachedSheet == nil,
              // A text field being edited has the window's field editor (an NSText) as first responder.
              !(window.firstResponder is NSText) else { return nil }
        return AppShortcut.matching(KeyPress(event), among: AppShortcut.windowKeys(cropping: model.tools.showsCropOptions,
                                                                                   pipette: model.tools.selected.isPipette))
    }

    /// The space bar's temporary hand, or with ⌘ or ⌥ the temporary Zoom
    /// (`AppShortcut.pointerKeys`): pressed
    /// while the pointer is over the image, wherever the keyboard focus is,
    /// except while typing in a field or with a sheet open; released anywhere.
    /// Returns true when the event is used.
    private func pointerKey(_ event: NSEvent) -> Bool {
        guard let window, event.window === window,
              KeyShortcut.Key.space.keyCodes.contains(event.keyCode) else { return false }
        if event.type == .keyUp {
            guard model.tools.spaceHeld else { return false }
            model.tools.spaceHeld = false
            model.tools.spaceZoom = false
            return true
        }
        if model.tools.spaceHeld { return true }  // the key's repeats
        // A repeat never starts it: the press went to a control while the pointer was elsewhere.
        guard !event.isARepeat, window.attachedSheet == nil, !(window.firstResponder is NSText),
              let shortcut = AppShortcut.matching(KeyPress(event), among: AppShortcut.pointerKeys),
              pointerIsOverImage(in: window) else { return false }
        // Space alone: the Hand; with ⌘ or ⌥ (lot 3c): the Zoom, in or out (⌥ read at the click).
        model.tools.spaceZoom = shortcut != .temporaryHand
        model.tools.spaceHeld = true
        return true
    }

    /// The pointer is over the image area (the canvas's scroll view, uncovered).
    private func pointerIsOverImage(in window: NSWindow) -> Bool {
        guard let content = window.contentView else { return false }
        // hitTest takes a point in the superview's coordinates.
        let location = window.mouseLocationOutsideOfEventStream
        guard let hit = content.hitTest(content.superview?.convert(location, from: nil) ?? location) else { return false }
        var view: NSView? = hit
        while let current = view {
            if let scroll = current as? NSScrollView, scroll.documentView is ImageCanvasView { return true }
            view = current.superview
        }
        return false
    }

    /// The window no longer gets the keys: a space bar held is released.
    func windowDidResignKey(_ notification: Notification) {
        if model.tools.spaceHeld { model.tools.spaceHeld = false }
        model.tools.spaceZoom = false
        model.tools.springZoom = nil
        if model.showingBefore { model.showingBefore = false }  // B held, released elsewhere
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    /// Called whenever an observed model value changes.
    private func modelChanged() {
        let detection = model.detection
        if detection != lastDetection {
            lastDetection = detection
            if detection == .notFound { Task { @MainActor in self.showLaunchPresentation() } }
        }
        let state = model.session.state
        if state != lastAlertedState {
            lastAlertedState = state
            Task { @MainActor in self.alertIfNeeded(for: state) }
        }
    }

    /// Closing the main window quits, even if Settings or Scanner Information
    /// is open: there is no way to reopen it. Quitting stops a running preview
    /// first (AppDelegate.applicationShouldTerminate).
    func windowWillClose(_ notification: Notification) {
        if let cropKeyMonitor { NSEvent.removeMonitor(cropKeyMonitor) }
        cropKeyMonitor = nil
        DispatchQueue.main.async { NSApp.terminate(nil) }
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case #selector(selectHandTool(_:)): menuItem.state = model.tools.selected == .hand ? .on : .off
        case #selector(selectZoomTool(_:)): menuItem.state = model.tools.selected == .zoom ? .on : .off
        case #selector(selectCropTool(_:)): menuItem.state = model.tools.selected == .crop ? .on : .off
        case #selector(selectStraightenTool(_:)): menuItem.state = model.tools.selected == .straighten ? .on : .off
        case #selector(selectBasePipetteTool(_:)):
            menuItem.state = model.tools.selected == .basePipette ? .on : .off
            return model.basePipetteAvailable
        case #selector(selectGreyPipetteTool(_:)):
            menuItem.state = model.tools.selected == .greyPipette ? .on : .off
            return model.greyPipetteAvailable
        case #selector(zoomToFit(_:)): menuItem.state = model.viewport.mode == .fit ? .on : .off
        case #selector(zoomToFill(_:)): menuItem.state = model.viewport.mode == .fill ? .on : .off
        case #selector(zoomToStep(_:)):
            menuItem.state = (menuItem.representedObject as? Double) == model.viewport.currentStep ? .on : .off
        case #selector(toggleGrid(_:)):
            menuItem.title = model.grid.isVisible ? Strings.hideGrid : Strings.showGrid
        case #selector(chooseGridKind(_:)):
            menuItem.state = (menuItem.representedObject as? String) == model.grid.kind.rawValue ? .on : .off
        case #selector(chooseGridColor(_:)):
            menuItem.state = (menuItem.representedObject as? String) == model.grid.color.rawValue ? .on : .off
        case #selector(chooseGridOpacity(_:)):
            menuItem.state = (menuItem.representedObject as? Double).map { abs($0 - model.grid.opacity) < 1e-9 } == true ? .on : .off
        case #selector(chooseGridDivisions(_:)):
            menuItem.state = (menuItem.representedObject as? Int) == model.grid.fineDivisions ? .on : .off
        case #selector(selectPanelTab(_:)):
            let tab = (menuItem.representedObject as? String).flatMap(PanelTab.init(rawValue:))
            menuItem.state = !model.panel.layout.isHidden && tab == model.panel.layout.tab ? .on : .off
        case #selector(toggleDiscoveryMode(_:)):
            menuItem.title = model.discoveryMode ? Strings.leaveDiscovery : Strings.enterDiscovery
        case #selector(selectCompareMode(_:)):
            menuItem.state = (menuItem.representedObject as? String) == model.compareMode.rawValue ? .on : .off
        case #selector(swapCompareSides(_:)):
            menuItem.state = model.compareSwapped ? .on : .off
            return model.compareMode == .sideBySide
        case #selector(selectBeforeSource(_:)):
            // What the before shows: without a converted negative, the original whatever was chosen.
            if menuItem.representedObject as? String == BeforeSource.original.rawValue {
                menuItem.title = Strings.beforeOriginalItem(negativeConverted: model.baseConversionAvailable)
            }
            menuItem.state = (menuItem.representedObject as? String) == model.beforeShown.rawValue ? .on : .off
            // The base conversion needs a conversion.
            return menuItem.representedObject as? String == BeforeSource.original.rawValue || model.baseConversionAvailable
        case #selector(toggleNavigator(_:)):
            menuItem.title = model.showsNavigator ? Strings.hideNavigator : Strings.showNavigator
        case #selector(toggleSettingsPanel(_:)):
            menuItem.title = model.panel.layout.isHidden
                ? String(localized: "Show Settings Panel", comment: "Menu item")
                : String(localized: "Hide Settings Panel", comment: "Menu item")
        case #selector(exportFlexColorFiles(_:)):
            menuItem.title = model.flexColorBatch == nil ? Strings.flexColorBatchMenu : Strings.flexColorBatchStop
        case #selector(exportImage(_:)):
            // Incomplete image: disabled, and the item says why (user's decision of 2026-11-25).
            menuItem.toolTip = model.toolbar.exportNeedsCompleteImage ? Strings.exportIncomplete : nil
        default: break
        }
        return validate(menuItem.action)
    }

    private func validate(_ action: Selector?) -> Bool {
        let toolbar = model.toolbar
        switch action {
        case #selector(startPreview(_:)): return toolbar.canPreview
        case #selector(startScan(_:)): return toolbar.canScan
        case #selector(stopPreview(_:)): return toolbar.canStop
        case #selector(exportImage(_:)): return toolbar.canExport
        case #selector(toggleDiscoveryMode(_:)): return !model.isBusy
        case #selector(openImage(_:)): return model.canOpenImage
        case #selector(exportFlexColorFiles(_:)):
            // Stop once: greyed until the file being written ends.
            return model.flexColorBatch != nil ? !model.flexColorBatchStopping : model.canExportFlexColorBatch
        case #selector(zoomIn(_:)): return model.currentImage != nil && model.viewport.canZoomIn
        case #selector(zoomOut(_:)): return model.currentImage != nil && model.viewport.canZoomOut
        case #selector(zoomToFit(_:)), #selector(zoomToFill(_:)), #selector(zoomToActualSize(_:)),
             #selector(zoomToStep(_:)):
            return model.currentImage != nil
        default: return true
        }
    }

    // MARK: Actions

    /// ⌘R and the panel's Preview button. On the real X1 (hidden setting on),
    /// the checks are confirmed first, every time.
    @objc func startPreview(_ sender: Any?) {
        guard model.toolbar.previewNeedsConfirmation else {
            model.startPreview()
            return
        }
        guard let window else { return }
        RealPreviewConfirmationAlert.run(for: window, askPowerCycle: model.realPreviewNeedsPowerCycle) { [model] confirmation in
            if case .failure(let error) = model.startRealPreview(confirmation), let id = IssueClassifier.id(for: error) {
                self.showIssue(UserIssue(id, context: String(localized: "The preview could not start", comment: "Alert title"),
                                         details: error.description))
            }
        }
    }
    /// Scan: on the virtual X1 at once; on the real X1 after the confirmation.
    @objc func startScan(_ sender: Any?) {
        let toolbar = model.toolbar
        guard toolbar.canScan else { return }
        // Lot 2, step C: the folder must exist and be writable before anything is sent.
        if let problem = model.scanDestinationProblem() {
            showIssue(UserIssue(IssueClassifier.id(for: problem),
                                context: String(localized: "The scan could not start", comment: "Alert title"),
                                details: Strings.exportError(problem)))
            return
        }
        guard toolbar.scanNeedsConfirmation else {
            model.startScan()
            return
        }
        guard let window else { return }
        RealScanConfirmationAlert.run(for: window) { [model] confirmation in
            // Checked again: the confirmation may stay open while the user goes to the scanner.
            if let problem = model.scanDestinationProblem() {
                self.showIssue(UserIssue(IssueClassifier.id(for: problem),
                                         context: String(localized: "The scan could not start", comment: "Alert title"),
                                         details: Strings.exportError(problem)))
                return
            }
            if case .failure(let error) = model.startRealScan(confirmation), let id = IssueClassifier.id(for: error) {
                self.showIssue(UserIssue(id, context: String(localized: "The scan could not start", comment: "Alert title"),
                                         details: error.description))
            }
        }
    }
    @objc func stopPreview(_ sender: Any?) { model.stop() }

    /// File > Try Without a Scanner / Leave Discovery Mode (lot A).
    @objc func toggleDiscoveryMode(_ sender: Any?) {
        if model.discoveryMode {
            model.leaveDiscovery()
        } else {
            model.enterDiscovery(sampleSuffix: Strings.discoverySuffix)
        }
    }

    /// The presence check found no X1 (real source, at launch or after
    /// discovery mode): "No X1 found", which also offers discovery mode.
    /// No X1 at launch, or on leaving discovery mode (user's decisions of
    /// 2026-11-25): the installation check when the adapter or the driver is
    /// missing, otherwise "No X1 found"; never both (`AppModel.launchPresentation`).
    private func showLaunchPresentation() {
        switch model.launchPresentation {
        case .assistant: (NSApp.delegate as? AppDelegate)?.showInstallationCheck(nil)
        case .noScannerAlert, .nothing: showNoScannerFound()
        }
    }

    func showNoScannerFound() {
        // Never with the installation check: it already says what is missing.
        guard !((NSApp.delegate as? AppDelegate)?.installationCheckShown ?? false) else { return }
        let issue = UserIssue(.noScanner, details: Strings.noScannerAtLaunchDetails)
        let enter: @MainActor () -> Void = { [weak self] in
            self?.model.enterDiscovery(sampleSuffix: Strings.discoverySuffix)
        }
        let check: @MainActor () -> Void = { (NSApp.delegate as? AppDelegate)?.showInstallationCheck(nil) }
        guard let window else { return }
        // Checked again when the sheet appears: it may wait behind another one.
        IssueSheet.present(issue, on: window, extra: [(Strings.checkInstallation, check), (Strings.enterDiscovery, enter)],
                           withdrawn: { (NSApp.delegate as? AppDelegate)?.installationCheckShown ?? false })
    }

    /// Closes the "No X1 found" message if it is the sheet shown.
    func closeNoScannerMessage() {
        guard let window, let sheet = window.attachedSheet, sheet.identifier == IssueSheet.identifier(of: .noScanner) else { return }
        window.endSheet(sheet)
    }

    /// Esc: stops a running preview or scan; otherwise, in crop mode, cancels its changes
    /// (`AppModel.escape`). ⌘. goes to the menu's Stop while it is enabled, and here otherwise.
    override func cancelOperation(_ sender: Any?) { model.escape() }

    @objc func exportImage(_ sender: Any?) {
        Task {
            if case .failure(let error) = await model.export() {
                showIssue(UserIssue(IssueClassifier.id(for: error), context: String(localized: "Export failed", comment: "Alert title"),
                                    details: Strings.exportError(error)))
            }
        }
    }

    /// File > Open… (lot 3a): a master DNG or a FlexColor 3F, read only.
    @objc func openImage(_ sender: Any?) {
        guard let window, model.canOpenImage else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = OpenedImage.fileExtensions.compactMap { UTType(filenameExtension: $0) }
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.message = Strings.openPanelMessage
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            MainActor.assumeIsolated { self?.open(url) }
        }
    }

    /// Opens `url` and reports a failure (also used by the debug snapshot's -X1ScanOpen).
    func open(_ url: URL) {
        Task {
            if case .failure(let error) = await model.openImage(at: url) {
                showIssue(UserIssue(.fileUnreadable, context: Strings.openFailed,
                                    details: "\(url.lastPathComponent): \(error)"))
            }
        }
    }

    /// File › Import FlexColor Presets… (lot 4, step C): .xml files or
    /// folders; the film presets are copied into Application Support, then
    /// what was done is reported.
    @objc func importFlexColorPresets(_ sender: Any?) {
        guard let window else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.xml]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.message = Strings.flexColorImportMessage
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK else { return }
            let urls = panel.urls
            MainActor.assumeIsolated {
                guard let self, let window = self.window else { return }
                let report = self.model.importFlexColorPresets(from: urls)
                let alert = NSAlert()
                alert.messageText = Strings.flexColorImportTitle
                alert.informativeText = Strings.flexColorImportReport(report)
                alert.beginSheetModal(for: window, completionHandler: nil)
            }
        }
    }

    /// File › Export FlexColor Files… (lot 4, step D): 3F files or folders,
    /// each exported with its settings as Output says; Stop while it runs.
    @objc func exportFlexColorFiles(_ sender: Any?) {
        if model.flexColorBatch != nil {
            model.stopFlexColorBatch()
            return
        }
        guard let window, model.canExportFlexColorBatch else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = ["fff", "3f"].compactMap { UTType(filenameExtension: $0) }
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.message = Strings.flexColorBatchMessage
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK else { return }
            let urls = panel.urls
            MainActor.assumeIsolated {
                guard let self else { return }
                Task { @MainActor in
                    let report = await self.model.exportFlexColorBatch(urls)
                    guard let window = self.window else { return }
                    let alert = NSAlert()
                    alert.messageText = report.exported.isEmpty ? Strings.flexColorBatchNoneTitle : Strings.flexColorBatchTitle
                    alert.informativeText = Strings.flexColorBatchReport(report)
                    let files = report.exported.map(\.file)
                    if !files.isEmpty {
                        alert.addButton(withTitle: Strings.flexColorBatchOK)
                        alert.addButton(withTitle: Strings.showInFinder)
                        alert.beginSheetModal(for: window) { response in
                            if response == .alertSecondButtonReturn { NSWorkspace.shared.activateFileViewerSelecting(files) }
                        }
                    } else {
                        alert.beginSheetModal(for: window, completionHandler: nil)
                    }
                }
            }
        }
    }

    @objc func chooseExportFolder(_ sender: Any?) {
        guard let window else { return }
        ExportFolderPanel.choose(for: window, model: model)
    }

    @objc func zoomToFit(_ sender: Any?) { model.zoomToFit() }
    @objc func zoomToFill(_ sender: Any?) { model.zoomToFill() }
    @objc func zoomToStep(_ sender: Any?) {
        if let step = (sender as? NSMenuItem)?.representedObject as? Double { model.zoom(to: step) }
    }
    @objc func zoomToActualSize(_ sender: Any?) { model.zoomToActualSize() }
    @objc func zoomIn(_ sender: Any?) { model.zoomIn() }
    @objc func zoomOut(_ sender: Any?) { model.zoomOut() }
    @objc func selectHandTool(_ sender: Any?) { model.tools.selected = .hand }
    @objc func selectZoomTool(_ sender: Any?) { model.tools.selected = .zoom }
    @objc func selectCropTool(_ sender: Any?) { model.tools.selected = .crop }
    @objc func selectStraightenTool(_ sender: Any?) { model.tools.selected = .straighten }
    @objc func selectBasePipetteTool(_ sender: Any?) { model.tools.selected = .basePipette }
    @objc func selectGreyPipetteTool(_ sender: Any?) { model.tools.selected = .greyPipette }
    @objc func toggleSettingsPanel(_ sender: Any?) { model.panel.toggleHidden() }
    /// View > Prepare Tab… (⌥⌘1…): the tab, and the panel if it was hidden.
    @objc func selectPanelTab(_ sender: Any?) {
        guard let name = (sender as? NSMenuItem)?.representedObject as? String, let tab = PanelTab(rawValue: name) else { return }
        model.panel.select(tab)
        model.panel.layout.isHidden = false
    }
    @objc func rotateCounterclockwise(_ sender: Any?) { model.rotateCounterclockwise() }
    @objc func rotateClockwise(_ sender: Any?) { model.rotateClockwise() }
    @objc func mirrorHorizontally(_ sender: Any?) { model.mirrorHorizontally() }
    @objc func toggleGrid(_ sender: Any?) { model.toggleGrid() }
    @objc func toggleNavigator(_ sender: Any?) { model.toggleNavigator() }
    @objc func selectCompareMode(_ sender: Any?) {
        if let mode = ((sender as? NSMenuItem)?.representedObject as? String).flatMap(CompareMode.init(rawValue:)) {
            model.compareMode = mode
            announceCompareMode(mode)
        }
    }
    @objc func swapCompareSides(_ sender: Any?) { model.compareSwapped.toggle() }
    @objc func nextCompareMode(_ sender: Any?) {
        model.cycleCompareMode()
        announceCompareMode(model.compareMode)
    }
    @objc func selectBeforeSource(_ sender: Any?) {
        if let source = ((sender as? NSMenuItem)?.representedObject as? String).flatMap(BeforeSource.init(rawValue:)) {
            model.beforeSource = source
        }
    }
    @objc func chooseGridKind(_ sender: Any?) {
        if let name = (sender as? NSMenuItem)?.representedObject as? String, let kind = GridKind(rawValue: name) {
            model.showGrid(kind)
        }
    }
    /// Colour and opacity change the line, shown or not.
    @objc func chooseGridColor(_ sender: Any?) {
        if let name = (sender as? NSMenuItem)?.representedObject as? String, let color = GridColor(rawValue: name) {
            model.grid.color = color
        }
    }
    @objc func chooseGridOpacity(_ sender: Any?) {
        if let opacity = (sender as? NSMenuItem)?.representedObject as? Double { model.grid.opacity = opacity }
    }
    @objc func chooseGridDivisions(_ sender: Any?) {
        if let divisions = (sender as? NSMenuItem)?.representedObject as? Int {
            model.grid.fineDivisions = divisions
            model.showGrid(.fine)
        }
    }

    // MARK: Alerts

    /// Anomalies and failed stop sequences are shown in a message: they may
    /// mean the scanner needs attention. The cases and the moment are those of
    /// the alerts before lot A; only the presentation changed (step B): the
    /// technical text goes to Details, the advice to the steps.
    private func alertIfNeeded(for state: PreviewSession.State) {
        model.recordScanEnd(state)  // the journal's line for a scan that stopped or failed
        switch state {
        case .failed(let failure):
            var details = failure.description
            var context = model.session.kind == .scan
                ? String(localized: "The scan stopped after an anomaly", comment: "Alert title")
                : String(localized: "The preview stopped after an anomaly", comment: "Alert title")
            var steps: [String] = []
            if let outcome = failure.emergencyStop {
                details += "\n\n" + Strings.emergencyStop(outcome)
                if IssueClassifier.stopFailed(outcome) {
                    // Visible, as in the alert before: the stop did not complete.
                    context += "\n" + Strings.emergencyStop(outcome)
                    steps.append(Strings.powerCycleBeforeAnything)
                }
            }
            if model.lastPreviewWasReal {
                let advice: Advice
                switch failure.cause {
                case .anomaly(.couldNotOpen):
                    advice = Advice()  // nothing was sent: no advice to switch the scanner off
                case .anomaly(.unexpectedCarriagePosition), .anomaly(.startStateMismatch):
                    // Their own steps already say to switch the X1 off and on.
                    advice = realPreviewAdvice(stoppedBeforeScan: nil)
                case .anomaly(.unrecognisedStartState):
                    advice = realPreviewAdvice(stoppedBeforeScan: true)
                case .decoding:
                    // The scanner side completed, end of session included: only the log.
                    advice = realPreviewAdvice(stoppedBeforeScan: nil)
                case .anomaly:
                    advice = realPreviewAdvice(stoppedBeforeScan: failure.emergencyStop == nil)
                }
                // One power-cycle step, the strongest: "before anything else" wins.
                if steps.isEmpty { steps = advice.steps }
                details += advice.log
            }
            showIssue(UserIssue(IssueClassifier.id(for: failure), context: context, extraSteps: steps, details: details))
        case .finished where model.session.kind == .scan:
            if case .failure(let error) = model.lastScanSave { showScanSaveFailure(error) }
        case .stopped(let outcome) where model.lastPreviewWasReal && model.session.kind == .scan:
            // Stop, change of source or quit during a scan on the real X1. `1b 00 08 06 01 00`
            // counts as SCAN: after it, the stop command was sent.
            let text = outcome.map(Strings.emergencyStop)
                ?? String(localized: "Scan stopped before its first SCAN; nothing more was sent.", comment: "Real scan stopped")
            showStopped(outcome, text: text, context: String(localized: "The scan on the real X1 was stopped", comment: "Alert title"))
        case .stopped(let outcome) where model.lastPreviewWasReal:
            // Stop, change of source or quit on the real X1: always reported, with the advice.
            let text = outcome.map(Strings.emergencyStop)
                ?? String(localized: "Preview stopped before SCAN; nothing more was sent.", comment: "Real preview stopped")
            showStopped(outcome, text: text, context: String(localized: "The preview on the real X1 was stopped", comment: "Alert title"))
        case .stopped(let outcome?) where outcome != .stoppedAndReady:
            showIssue(UserIssue(.stopIncomplete, details: Strings.emergencyStop(outcome)))
        default:
            break
        }
    }

    /// The scan's master could not be written. The image is still the scan's:
    /// "Choose Another Folder…" saves it there; failing again shows this again.
    private func showScanSaveFailure(_ error: ExportError) {
        let chooseAnother = String(localized: "Choose Another Folder…",
                                   comment: "Button of the message after a scan whose master could not be written: choose another export folder and save the master there")
        let window = self.window, model = self.model
        let chooseAndSave: @MainActor () -> Void = { [weak self] in
            // A local folder to start from, not the one that has just failed.
            ExportFolderPanel.choose(for: window, model: model, startingAt: ExportFolderPanel.localFolder) {
                model.saveScanAgain()
                if case .failure(let again) = model.lastScanSave { self?.showScanSaveFailure(again) }
            }
        }
        showIssue(UserIssue(IssueClassifier.id(for: error),
                            context: String(localized: "The scan could not be saved", comment: "Alert title"),
                            extraSteps: [Strings.chooseAnotherFolderStep],
                            details: Strings.exportError(error)),
                  extra: [(chooseAnother, chooseAndSave)])
    }

    /// A run on the real X1 stopped on request (or by a change of source, or quitting).
    private func showStopped(_ outcome: EmergencyStopOutcome?, text: String, context: String) {
        let advice = realPreviewAdvice(stoppedBeforeScan: outcome == nil)
        let id: IssueID = IssueClassifier.stopFailed(outcome) ? .stopIncomplete : .stoppedByUser
        // A failed stop has its own, stronger step ("before anything else"): no second one.
        let steps = id == .stopIncomplete ? [] : advice.steps
        showIssue(UserIssue(id, context: context, extraSteps: steps, details: text + advice.log))
    }

    /// Steps and log after a run on the real X1 that did not complete.
    private struct Advice {
        var steps: [String] = []
        /// Appended to the details: the log's path.
        var log = ""
    }

    /// `stoppedBeforeScan` nil: only the log (the scanner side completed, or
    /// the message already gives its own advice).
    private func realPreviewAdvice(stoppedBeforeScan: Bool?) -> Advice {
        var advice = Advice()
        if stoppedBeforeScan == true {
            // The session and modes FlexColor set may still be active.
            advice.steps.append(Strings.powerCycleBeforeAnything)
        } else if stoppedBeforeScan == false {
            // The end of session (CF 00 02) is not sent on the stop path.
            advice.steps.append(String(localized: "Switch the X1 off and on again before another preview.",
                                       comment: "Advice after a preview on the real X1 stopped after SCAN"))
        }
        if let log = model.lastPreviewLog {
            advice.log += "\n\n" + String(localized: "Log: \(log.path(percentEncoded: false))", comment: "Path of the preview log")
            if model.lastPreviewLogIsIncomplete {
                advice.log += "\n" + String(localized: "Some lines could not be written: the log is incomplete.",
                                             comment: "Preview log incomplete")
            }
        }
        return advice
    }

    /// The 3F just opened holds FlexColor settings: take them or not (lot 4, step B).
    /// One question per file; the answer goes to the model.
    private func askFlexColorReprise(_ reprise: FlexColorReprise) {
        guard let window, !askingFlexColor else { return }
        askingFlexColor = true
        let alert = NSAlert()
        alert.messageText = Strings.flexColorAskTitle
        alert.informativeText = Strings.flexColorAskMessage(file: model.openedImage?.url.lastPathComponent ?? "",
                                                            reprise: reprise)
        alert.addButton(withTitle: Strings.flexColorAskTake)
        alert.addButton(withTitle: Strings.flexColorAskLeave)
        let shown = model.pendingFlexColorReprise
        alert.beginSheetModal(for: window) { [weak self] response in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.askingFlexColor = false
                // Another 3F opened meanwhile: this answer is not its; its own question now
                // (x1-reviewer, 2026-12-06: it stayed pending, unasked).
                guard self.model.pendingFlexColorReprise == shown else {
                    if let next = self.model.pendingFlexColorReprise { self.askFlexColorReprise(next) }
                    return
                }
                if response == .alertFirstButtonReturn {
                    self.model.acceptFlexColorReprise()
                } else {
                    self.model.declineFlexColorReprise()
                }
            }
        }
    }

    /// A message as a sheet of the main window.
    func showIssue(_ issue: UserIssue, extra: [(String, @MainActor () -> Void)] = []) {
        guard let window else { return }
        IssueSheet.present(issue, on: window, extra: extra)
    }
}

/// The folder chooser of the panel, Settings > Export and File > Choose Export Folder.
@MainActor
enum ExportFolderPanel {
    /// `chosen`: run after a folder was chosen (not after Cancel).
    /// Pictures, else the Desktop, else the home folder: where "Choose Another
    /// Folder…" starts after a failed save.
    static var localFolder: URL {
        let manager = FileManager.default
        return [FileManager.SearchPathDirectory.picturesDirectory, .desktopDirectory]
            .lazy.compactMap { manager.urls(for: $0, in: .userDomainMask).first }
            .first { manager.fileExists(atPath: $0.path) } ?? manager.homeDirectoryForCurrentUser
    }

    /// `startingAt`: the folder the panel opens on (the export folder by default).
    static func choose(for window: NSWindow?, model: AppModel, startingAt start: URL? = nil,
                       chosen: (@MainActor () -> Void)? = nil) {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = String(localized: "Choose", comment: "Open panel button")
        panel.directoryURL = start ?? model.exportSettings.folder
        let completion: (NSApplication.ModalResponse) -> Void = { response in
            if response == .OK, let url = panel.url {
                model.exportSettings.folder = url
                chosen?()
            }
        }
        if let window { panel.beginSheetModal(for: window, completionHandler: completion) } else {
            completion(panel.runModal())
        }
    }
}

/// Asked before every scan on the real X1: Start is enabled only when both
/// boxes are ticked. The frame and resolution are those of the capture.
@MainActor
enum RealScanConfirmationAlert {
    static func run(for window: NSWindow, start: @escaping @MainActor (RealScanConfirmation) -> Void) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = String(localized: "Scan on the real X1", comment: "Confirmation title")
        alert.informativeText = String(
            localized: "FlexColor's captured 2 000 ppi scan will be sent to the scanner command for command. One value changes: the carriage position of the 400-line step, read on the scanner just before (within \(PreviewConfiguration.defaultPositionTolerance) of the capture). Any other difference stops it; Stop (⌘. or Esc) stays available. Every command is logged.\n\nThe capture's frame and resolution are used, not the panel's: 609 × 614 pixels at 2 000 ppi (7.7 × 7.8 mm), at the captured place. The panel's crop and resolution are ignored.\n\nHolder of the capture: 6×7, reference 50200403. Do not move it after the preview.",
            comment: "Confirmation text before a scan on the real X1")
        let boxes = [
            String(localized: "Same holder as the capture, film in place, nothing moved",
                   comment: "Real scan check"),
            String(localized: "Understood: the capture's frame and resolution", comment: "Real scan check"),
        ].map { NSButton(checkboxWithTitle: $0, target: nil, action: nil) }  // short titles: one line each
        let stack = NSStackView(views: boxes)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.frame = NSRect(x: 0, y: 0, width: max(460, stack.fittingSize.width), height: stack.fittingSize.height)
        alert.accessoryView = stack
        let startButton = alert.addButton(withTitle: String(localized: "Start Scan", comment: "Confirmation button"))
        alert.addButton(withTitle: String(localized: "Cancel", comment: "Button"))
        startButton.isEnabled = false
        startButton.keyEquivalent = ""  // Return must not start it by accident
        let watcher = ScanCheckboxWatcher(boxes: boxes, button: startButton)
        for box in boxes {
            box.target = watcher
            box.action = #selector(ScanCheckboxWatcher.changed(_:))
        }
        alert.beginSheetModal(for: window) { response in
            withExtendedLifetime(watcher) {}
            guard response == .alertFirstButtonReturn else { return }
            start(RealScanConfirmation(sameHolderNothingMoved: boxes[0].state == .on,
                                       captureFrameUnderstood: boxes[1].state == .on))
        }
    }

    @MainActor
    private final class ScanCheckboxWatcher: NSObject {
        let boxes: [NSButton]
        let button: NSButton

        init(boxes: [NSButton], button: NSButton) {
            self.boxes = boxes
            self.button = button
        }

        @objc func changed(_ sender: NSButton) {
            button.isEnabled = boxes.allSatisfy { $0.state == .on }
        }
    }
}

/// Asked before every preview on the real X1: Start is enabled only when
/// every box is ticked. The fourth box (switched off and on) is shown only
/// after a real preview that did not complete (docs/decisions.md).
@MainActor
enum RealPreviewConfirmationAlert {
    static func run(for window: NSWindow, askPowerCycle: Bool,
                    start: @escaping @MainActor (RealPreviewConfirmation) -> Void) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = String(localized: "Preview on the real X1", comment: "Confirmation title")
        alert.informativeText = String(
            localized: "One of FlexColor's two captured previews, chosen by the scanner's state, will be sent to the scanner command for command. Any difference stops it; Stop (⌘. or Esc) stays available. Every command is logged.",
            comment: "Confirmation text before a preview on the real X1")
        var titles = [
            String(localized: "The X1 is on", comment: "Real preview check"),
            String(localized: "A holder is in place", comment: "Real preview check"),
            String(localized: "FlexColor is closed", comment: "Real preview check"),
        ]
        if askPowerCycle {
            titles.append(String(localized: "The X1 has been switched off and on since the interrupted preview",
                                 comment: "Real preview check, asked only after a real preview that did not complete"))
        }
        let boxes = titles.map { NSButton(checkboxWithTitle: $0, target: nil, action: nil) }
        let stack = NSStackView(views: boxes)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.frame = NSRect(x: 0, y: 0, width: 420, height: stack.fittingSize.height)
        alert.accessoryView = stack
        let startButton = alert.addButton(withTitle: String(localized: "Start Preview", comment: "Confirmation button"))
        alert.addButton(withTitle: String(localized: "Cancel", comment: "Button"))
        startButton.isEnabled = false
        startButton.keyEquivalent = ""  // Return must not start it by accident
        let watcher = CheckboxWatcher(boxes: boxes, button: startButton)
        for box in boxes {
            box.target = watcher
            box.action = #selector(CheckboxWatcher.changed(_:))
        }
        alert.beginSheetModal(for: window) { response in
            withExtendedLifetime(watcher) {}
            guard response == .alertFirstButtonReturn else { return }
            let ticked = boxes.map { $0.state == .on }
            start(RealPreviewConfirmation(scannerOn: ticked[0], holderInPlace: ticked[1], flexColorClosed: ticked[2],
                                          powerCycledSinceLastRealPreview: askPowerCycle && ticked[3]))
        }
    }

    @MainActor
    private final class CheckboxWatcher: NSObject {
        let boxes: [NSButton]
        let button: NSButton

        init(boxes: [NSButton], button: NSButton) {
            self.boxes = boxes
            self.button = button
        }

        @objc func changed(_ sender: NSButton) {
            button.isEnabled = boxes.allSatisfy { $0.state == .on }
        }
    }
}
