// SPDX-License-Identifier: MIT
import Foundation

/// A keyboard shortcut as macOS shows it: ⌃⌥⇧⌘, then the key (user's
/// decision after lot 1b: every tooltip of a function with a shortcut ends
/// with it, from the same source as the shortcut itself).
public struct KeyShortcut: Sendable, Hashable {
    public struct Modifiers: OptionSet, Sendable, Hashable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let control = Modifiers(rawValue: 1)
        public static let option = Modifiers(rawValue: 2)
        public static let shift = Modifiers(rawValue: 4)
        public static let command = Modifiers(rawValue: 8)
    }

    /// A key typed as a character ("c", "2", "["), or a named key.
    public enum Key: Sendable, Hashable {
        case character(Character)
        case returnKey
        case escape
        /// The left and right arrows together (the fine angle).
        case leftRight
        /// The space bar (held: the hand, for a moment).
        case space

        /// Key code of the right arrow (of `leftRight`, the one that turns clockwise).
        public static let rightArrowKeyCode: UInt16 = 124

        /// Hardware key codes of a named key (both Return keys).
        public var keyCodes: Set<UInt16> {
            switch self {
            case .character: []
            case .returnKey: [36, 76]
            case .escape: [53]
            case .leftRight: [123, 124]
            case .space: [49]
            }
        }
    }

    /// The names of the keys without a letter, written in full (user's
    /// decision after lot 1b): translated by the application; English here.
    public struct KeyNames: Sendable, Hashable {
        public var returnKey: String
        public var escape: String
        public var space: String

        public init(returnKey: String, escape: String, space: String) {
            self.returnKey = returnKey
            self.escape = escape
            self.space = space
        }

        public static let english = KeyNames(returnKey: "Return", escape: "Esc", space: "Space")
    }

    public let key: Key
    public let modifiers: Modifiers

    public init(_ key: Key, _ modifiers: Modifiers = []) {
        self.key = key
        self.modifiers = modifiers
    }

    /// Typed character with optional modifiers: `KeyShortcut("r", .command)`.
    public init(_ character: Character, _ modifiers: Modifiers = []) {
        self.init(.character(character), modifiers)
    }

    /// Symbols for the modifiers and the arrows, as in the menus, the keys
    /// without a letter in full: "⌥⌘2", "⇧⌘E", "C", "← →", "Return", "Esc", "Space".
    public func display(names: KeyNames = .english) -> String {
        var text = ""
        if modifiers.contains(.control) { text += "⌃" }
        if modifiers.contains(.option) { text += "⌥" }
        if modifiers.contains(.shift) { text += "⇧" }
        if modifiers.contains(.command) { text += "⌘" }
        switch key {
        case .character(let character): text += String(character).uppercased()
        case .returnKey: text += names.returnKey
        case .escape: text += names.escape
        case .leftRight: text += "← →"
        case .space: text += names.space
        }
        return text
    }

    /// The menu item's key equivalent (lower case), nil for the arrows.
    public var keyEquivalent: String? {
        switch key {
        case .character(let character): String(character).lowercased()
        case .returnKey: "\r"
        case .escape: "\u{1b}"
        case .leftRight: nil
        case .space: " "
        }
    }
}

/// The shortcuts of the functions that have a tooltip: the one source for
/// the menus, the window's and the canvas's key handling, and the tooltips
/// (`ShortcutTooltip`). Shortcuts of menu items without a tooltip (zoom…)
/// stay in the menu; Hide Settings Panel's is in the divider's tooltip.
public enum AppShortcut: Sendable, Hashable {
    case tool(Tool)
    /// The hand while the space bar is held.
    case temporaryHand
    /// The Zoom while Space and ⌘ (in) or ⌥ (out) are held (lot 3c).
    case temporaryZoomIn
    case temporaryZoomOut
    case swapProportions
    case done
    case escape
    case angle
    case angleLarge
    case panelTab(PanelTab)
    case rotateCounterclockwise
    case rotateClockwise
    case toggleGrid
    /// Before / after (lot 3c, step D): Y cycles the modes, B held shows the before.
    case compareMode
    case showBefore
    case preview
    case scan
    case stop
    case export
    /// File > Open… (lot 3a).
    case openImage
    case undo
    // Menu items without a tooltip (lot A): in the table too, so that the
    // menus and the help's Keyboard Shortcuts page share one source.
    case zoomToFit
    case zoomToFill
    case actualSize
    case zoomIn
    case zoomOut
    case toggleSettingsPanel
    /// View › Hide Navigator (lot 3c, step C).
    case toggleNavigator
    case redo
    case scannerInformation
    case settings
    case help

    /// Nil only for a panel tab not shown (Develop, lot 3).
    public var shortcut: KeyShortcut? {
        switch self {
        case .tool(let tool): KeyShortcut(tool.key)
        case .temporaryHand: KeyShortcut(.space)
        case .temporaryZoomIn: KeyShortcut(.space, .command)
        case .temporaryZoomOut: KeyShortcut(.space, .option)
        case .swapProportions: KeyShortcut("x")
        case .done: KeyShortcut(.returnKey)
        case .escape: KeyShortcut(.escape)
        case .angle: KeyShortcut(.leftRight)
        case .angleLarge: KeyShortcut(.leftRight, .shift)
        // ⌥⌘1, ⌥⌘2… in the tab bar's order (⌘0 and ⌘1 stay with the zoom).
        case .panelTab(let tab): PanelTab.visible.firstIndex(of: tab).map {
            KeyShortcut(Character(String($0 + 1)), [.option, .command])
        }
        case .rotateCounterclockwise: KeyShortcut("[", .command)
        case .rotateClockwise: KeyShortcut("]", .command)
        case .toggleGrid: KeyShortcut("'", .command)
        case .compareMode: KeyShortcut("y")
        case .showBefore: KeyShortcut("b")
        case .preview: KeyShortcut("r", .command)
        case .scan: KeyShortcut("r", [.shift, .command])
        case .stop: KeyShortcut(".", .command)
        case .export: KeyShortcut("e", [.shift, .command])
        case .openImage: KeyShortcut("o", .command)
        case .undo: KeyShortcut("z", .command)
        case .zoomToFit: KeyShortcut("0", .command)
        case .zoomToFill: KeyShortcut("0", [.option, .command])
        case .actualSize: KeyShortcut("1", .command)
        case .zoomIn: KeyShortcut("+", .command)
        case .zoomOut: KeyShortcut("-", .command)
        case .toggleSettingsPanel: KeyShortcut("p", [.option, .command])
        case .toggleNavigator: KeyShortcut("n", [.option, .command])
        case .redo: KeyShortcut("z", [.shift, .command])
        case .scannerInformation: KeyShortcut("i", .command)
        case .settings: KeyShortcut(",", .command)
        case .help: KeyShortcut("?", .command)
        }
    }

    /// Every shortcut, the visible tabs only.
    public static var all: [AppShortcut] {
        Tool.allCases.map(AppShortcut.tool)
            + [.temporaryHand, .temporaryZoomIn, .temporaryZoomOut, .swapProportions, .done, .escape, .angle, .angleLarge]
            + PanelTab.visible.map(AppShortcut.panelTab)
            + [.rotateCounterclockwise, .rotateClockwise, .toggleGrid, .compareMode, .showBefore,
               .preview, .scan, .stop, .export, .undo]
    }

    /// The menu shortcuts without a tooltip (lot A).
    public static let menuOnly: [AppShortcut] = [
        .zoomToFit, .zoomToFill, .actualSize, .zoomIn, .zoomOut, .toggleNavigator, .toggleSettingsPanel, .redo,
        .openImage, .scannerInformation, .settings, .help,
    ]

    /// Every shortcut of the help's Keyboard Shortcuts page: the tooltips' and the menus'.
    public static var helpTable: [AppShortcut] { all + menuOnly }

    /// The groups of the Keyboard Shortcuts page, in order.
    public enum HelpGroup: Sendable, Hashable, CaseIterable {
        case tools, framing, image, view, panel, scanner, application
    }

    public var helpGroup: HelpGroup {
        switch self {
        case .tool, .temporaryHand, .temporaryZoomIn, .temporaryZoomOut: .tools
        case .swapProportions, .done, .escape, .angle, .angleLarge, .undo, .redo: .framing
        case .rotateCounterclockwise, .rotateClockwise, .toggleGrid: .image
        case .zoomToFit, .zoomToFill, .actualSize, .zoomIn, .zoomOut, .toggleNavigator, .compareMode, .showBefore: .view
        case .panelTab, .toggleSettingsPanel: .panel
        case .preview, .scan, .stop: .scanner
        case .export, .openImage, .scannerInformation, .settings, .help: .application
        }
    }
}

/// A key pressed, as the window or the canvas receives it.
public struct KeyPress: Sendable, Hashable {
    public var keyCode: UInt16
    /// The characters ignoring modifiers ("c", " ").
    public var characters: String
    public var modifiers: KeyShortcut.Modifiers

    public init(keyCode: UInt16, characters: String, modifiers: KeyShortcut.Modifiers) {
        self.keyCode = keyCode
        self.characters = characters
        self.modifiers = modifiers
    }
}

extension AppShortcut {
    /// Whether `press` is this shortcut. A typed key compares its character
    /// (either case), a named key its key codes. The modifiers must be the
    /// same, except Shift when the shortcut has none, as before (⇧C is C,
    /// ⇧Esc is Esc); for the arrows Shift counts (← → and ⇧← → differ).
    public func matches(_ press: KeyPress) -> Bool {
        guard let shortcut else { return false }
        let sameKey: Bool = switch shortcut.key {
        case .character(let character): press.characters.lowercased() == String(character).lowercased()
        case .returnKey, .escape, .leftRight, .space: shortcut.key.keyCodes.contains(press.keyCode)
        }
        let shiftCounts: Bool = shortcut.modifiers.contains(.shift) || shortcut.key == .leftRight
        let pressed = shiftCounts ? press.modifiers : press.modifiers.subtracting(.shift)
        return sameKey && pressed == shortcut.modifiers
    }

    /// The first of `candidates` that `press` is.
    public static func matching(_ press: KeyPress, among candidates: [AppShortcut]) -> AppShortcut? {
        candidates.first { $0.matches(press) }
    }

    /// Single keys the window handles wherever the focus is (except while
    /// typing in a field): the tools, Y and B (before / after, lot 3c), and X in crop mode.
    /// `pipette`: a pipette is active: Return keeps and Esc cancels wherever
    /// the focus is in the window (user's tests of 2026-12-04: with the focus
    /// in the panel, after the Colour title's pipette button, neither reached
    /// the image and the pipette stayed).
    public static func windowKeys(cropping: Bool, pipette: Bool = false) -> [AppShortcut] {
        Tool.allCases.map(AppShortcut.tool) + [.compareMode, .showBefore]
            + (cropping ? [.swapProportions] : []) + (pipette ? [.done, .escape] : [])
    }

    /// Keys the image canvas handles when it has the focus: Esc, and in crop
    /// mode the arrows and Return.
    /// `pipette`: a pipette is active (base, lot 3a; grey, lot 3b): Return keeps its measure.
    public static func canvasKeys(cropping: Bool, pipette: Bool = false) -> [AppShortcut] {
        [.escape] + (cropping ? [.angle, .angleLarge, .done] : pipette ? [.done] : [])
    }

    /// Keys the window handles while the pointer is over the image, wherever
    /// the keyboard focus is (except while typing in a field): the space bar's
    /// temporary hand (user's decision of 2026-11-25). Elsewhere the key does
    /// what macOS does with it (a focused button or checkbox, for example).
    public static let pointerKeys: [AppShortcut] = [.temporaryHand, .temporaryZoomIn, .temporaryZoomOut]
}

/// A tooltip of a function with a shortcut: its sentence (the String
/// Catalog's key, in English, without the shortcut) and its shortcuts,
/// added at the end in parentheses by `text(_:)`. The application
/// translates `key`; the parentheses are the same in every language.
public enum ShortcutTooltip: String, Sendable, CaseIterable {
    case handTool, zoomTool, cropTool, ruleTool, basePipetteTool, greyPipetteTool
    case ruleButton, straightenRow, swapProportions, done, angle
    case prepareTab, developTab, outputTab
    case rotateCounterclockwise, rotateClockwise, gridButton
    case previewVirtual, previewReal, scanVirtual, scanReal, stopPreview, stopScan, export, reset
    case panelDivider
    /// The status bar's before / after menu (lot 3c, step D).
    case compareMenu

    public var key: String {
        switch self {
        case .handTool: "Hand: move the image, ⌥-click to freeze a measure point; hold %@ to use the Hand for a moment"
        case .zoomTool: "Zoom: click to zoom in, ⌥-click to zoom out; hold %@ to use the Zoom for a moment"
        case .cropTool: "Crop: draw and adjust the frame, in Prepare › Framing"
        case .ruleTool: "Straightening Rule: draw a line along what should be horizontal or vertical"
        case .basePipetteTool: "Base Pipette: click the clear edge of a negative to measure its film base"
        case .greyPipetteTool: "Grey Pipette: click what should be neutral grey to remove the colour cast"
        case .ruleButton: "Draw a line along what should be horizontal or vertical"
        case .straightenRow: "Straighten the image with the rule, or from the frame's edges in a later version"
        case .swapProportions: "Swap Width and Height"
        case .done: "Keep the changes and go back to the previous tool, or cancel them"
        case .angle: "Fine rotation of the image in degrees; in crop mode the arrows go to the next whole degree, to the next multiple of 5° with Shift"
        case .prepareTab: "Film, holder, framing, resolution and scale"
        case .developTab: "Film type and conversion of the image"
        case .outputTab: "Format, name and folder of the exported file"
        case .rotateCounterclockwise: "Rotate 90° Counterclockwise"
        case .rotateClockwise: "Rotate 90° Clockwise"
        case .gridButton: "Click: show or hide · Right click: kind, colour, opacity"
        case .previewVirtual: "Run a preview on the virtual X1"
        case .previewReal: "Run FlexColor's captured preview on the real X1"
        case .scanVirtual: "Run FlexColor's captured 2 000 ppi scan on the virtual X1"
        case .scanReal: "Run FlexColor's captured 2 000 ppi scan on the real X1"
        case .stopPreview: "Stop the preview"
        case .stopScan: "Stop the scan"
        case .export: "Export the image shown, turned, straightened and cropped, with its recipe. A saved scan is never replaced: its versions are named _v1, _v2…"
        case .reset: "Reset the orientation, proportions, angle and frame to the original; Edit › Undo cancels it"
        case .panelDivider: "Drag to resize the settings panel, or to the right to hide it; drag it back to the left to show it again"
        case .compareMenu: "Before and after mode: Simple (hold %@ to see the before), Side by Side or Split"
        }
    }

    public var shortcuts: [AppShortcut] {
        switch self {
        case .handTool: [.tool(.hand)]
        case .zoomTool: [.tool(.zoom), .temporaryZoomIn, .temporaryZoomOut]
        case .cropTool: [.tool(.crop)]
        case .ruleTool, .ruleButton, .straightenRow: [.tool(.straighten)]
        case .basePipetteTool: [.tool(.basePipette)]
        case .greyPipetteTool: [.tool(.greyPipette)]
        case .swapProportions: [.swapProportions]
        case .done: [.done, .escape]
        case .angle: [.angle, .angleLarge]
        case .prepareTab: [.panelTab(.prepare)]
        case .developTab: [.panelTab(.develop)]
        case .outputTab: [.panelTab(.output)]
        case .rotateCounterclockwise: [.rotateCounterclockwise]
        case .rotateClockwise: [.rotateClockwise]
        case .gridButton: [.toggleGrid]
        case .previewVirtual, .previewReal: [.preview]
        case .scanVirtual, .scanReal: [.scan]
        case .stopPreview, .stopScan: [.stop, .escape]
        case .export: [.export]
        case .reset: [.undo]
        case .panelDivider: [.toggleSettingsPanel]
        case .compareMenu: [.compareMode]
        }
    }

    /// The tooltip of a tool of the column.
    public static func tool(_ tool: Tool) -> ShortcutTooltip {
        switch tool {
        case .hand: .handTool
        case .zoom: .zoomTool
        case .crop: .cropTool
        case .straighten: .ruleTool
        case .basePipette: .basePipetteTool
        case .greyPipette: .greyPipetteTool
        }
    }

    /// The tooltip of a panel tab.
    public static func tab(_ tab: PanelTab) -> ShortcutTooltip? {
        switch tab {
        case .prepare: .prepareTab
        case .develop: .developTab
        case .output: .outputTab
        }
    }

    /// A shortcut named inside the sentence, at its "%@" (the hand's space
    /// bar: "hold Space to take it for a moment"), from the same source.
    public var inlineShortcut: AppShortcut? {
        switch self {
        case .handTool: .temporaryHand
        case .zoomTool: .tool(.zoom)
        case .compareMenu: .showBefore
        default: nil
        }
    }

    /// The translated sentence (its "%@" replaced by `inlineShortcut`), then
    /// its shortcuts, with the keys' names translated too: "Crop: … (C)",
    /// "Stop the preview (⌘., Esc)".
    public func text(_ translated: String, names: KeyShortcut.KeyNames) -> String {
        var sentence = translated
        if let inline = inlineShortcut?.shortcut?.display(names: names) {
            sentence = sentence.replacingOccurrences(of: "%@", with: inline)
        }
        let keys = shortcuts.compactMap { $0.shortcut?.display(names: names) }
        return keys.isEmpty ? sentence : "\(sentence) (\(keys.joined(separator: ", ")))"
    }
}
