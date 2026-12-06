// SPDX-License-Identifier: MIT
import AppKit
import SwiftUI

/// A menu with submenus that fills the control column of a compact row,
/// like `CompactPopUp` (same width, truncation, control size, tooltip and
/// VoiceOver label), for a choice too long for one flat menu (lot 4, step
/// C: brand › film). A native pull-down button whose title is the current
/// choice (`title`); the menu is rebuilt from `entries` when they change.
/// Titles come already translated.
public struct CompactMenuPopUp<Value: Hashable>: NSViewRepresentable {
    public indirect enum Entry {
        case item(String, Value)
        case submenu(String, [Entry])
        case separator
        /// An item that runs `action` instead of choosing a value.
        case action(String, @MainActor () -> Void)
        /// An action shown with a tick when `on` (an option of the menu).
        case toggle(String, Bool, @MainActor () -> Void)
    }

    let label: String
    let help: String?
    let title: String
    let entries: [Entry]
    let selection: Value?
    let choose: (Value) -> Void

    /// `selection` is ticked in the menu; `choose` receives the item picked.
    public init(_ label: String, help: String? = nil, title: String, entries: [Entry], selection: Value?,
                choose: @escaping (Value) -> Void) {
        self.label = label
        self.help = help
        self.title = title
        self.entries = entries
        self.selection = selection
        self.choose = choose
    }

    /// The titles of `entries`, depth first, nil for a separator, with a
    /// tick for `selection` (the menu is rebuilt when this changes).
    nonisolated static func signature(of entries: [Entry], selection: Value?) -> [String?] {
        var out: [String?] = []
        for entry in entries {
            switch entry {
            case .item(let title, let value): out.append((value == selection ? "✓" : "") + title)
            case .submenu(let title, let children): out.append(">" + title); out += signature(of: children, selection: selection); out.append("<")
            case .separator: out.append(nil)
            case .action(let title, _): out.append("!" + title)
            case .toggle(let title, let on, _): out.append((on ? "!✓" : "!") + title)
            }
        }
        return out
    }

    /// Whether `entries` hold `value` anywhere (a submenu holding the choice is ticked too).
    nonisolated static func contains(_ value: Value?, in entries: [Entry]) -> Bool {
        guard let value else { return false }
        return entries.contains { entry in
            switch entry {
            case .item(_, let v): v == value
            case .submenu(_, let children): contains(value, in: children)
            default: false
            }
        }
    }

    public func makeCoordinator() -> Coordinator { Coordinator(self) }

    public func makeNSView(context: Context) -> NSPopUpButton {
        let button = NSPopUpButton(frame: .zero, pullsDown: true)
        button.setContentHuggingPriority(.defaultLow, for: .horizontal)
        button.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        (button.cell as? NSPopUpButtonCell)?.lineBreakMode = .byTruncatingMiddle
        return button
    }

    public func updateNSView(_ button: NSPopUpButton, context: Context) {
        context.coordinator.parent = self
        let size: NSControl.ControlSize = switch context.environment.controlSize {
        case .mini: .mini
        case .small: .small
        case .large: .large
        case .extraLarge: .extraLarge
        default: .regular
        }
        button.controlSize = size
        let font = NSFont.systemFont(ofSize: NSFont.systemFontSize(for: size))
        button.font = font
        button.isEnabled = context.environment.isEnabled
        button.setAccessibilityLabel(label)
        button.setAccessibilityValue(title)
        button.toolTip = help
        button.setAccessibilityHelp(help)

        let signature = Self.signature(of: entries, selection: selection)
        if context.coordinator.shown != signature {
            let menu = NSMenu()
            menu.font = font
            // A pull-down button shows its first item as its title.
            menu.addItem(NSMenuItem(title: title, action: nil, keyEquivalent: ""))
            context.coordinator.actions = []
            context.coordinator.values = []
            for item in context.coordinator.items(entries) { menu.addItem(item) }
            button.menu = menu
            context.coordinator.shown = signature
        }
        button.item(at: 0)?.title = title
        button.setTitle(title)
    }

    public func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSPopUpButton, context: Context) -> CGSize? {
        let natural = nsView.intrinsicContentSize
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? natural.width
        return CGSize(width: width, height: natural.height)
    }

    @MainActor
    public final class Coordinator: NSObject {
        var parent: CompactMenuPopUp
        var shown: [String?] = []
        var values: [Value] = []
        var actions: [@MainActor () -> Void] = []

        init(_ parent: CompactMenuPopUp) { self.parent = parent }

        func items(_ entries: [Entry]) -> [NSMenuItem] {
            entries.map { entry in
                switch entry {
                case .item(let title, let value):
                    let item = NSMenuItem(title: title, action: #selector(picked(_:)), keyEquivalent: "")
                    item.target = self
                    item.tag = values.count
                    item.state = value == parent.selection ? .on : .off
                    values.append(value)
                    return item
                case .submenu(let title, let children):
                    let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
                    let submenu = NSMenu(title: title)
                    for child in items(children) { submenu.addItem(child) }
                    item.submenu = submenu
                    item.state = CompactMenuPopUp.contains(parent.selection, in: children) ? .mixed : .off
                    return item
                case .separator:
                    return .separator()
                case .action(let title, let action):
                    let item = NSMenuItem(title: title, action: #selector(acted(_:)), keyEquivalent: "")
                    item.target = self
                    item.tag = actions.count
                    actions.append(action)
                    return item
                case .toggle(let title, let on, let action):
                    let item = NSMenuItem(title: title, action: #selector(acted(_:)), keyEquivalent: "")
                    item.target = self
                    item.tag = actions.count
                    item.state = on ? .on : .off
                    actions.append(action)
                    return item
                }
            }
        }

        @objc func picked(_ sender: NSMenuItem) {
            guard values.indices.contains(sender.tag) else { return }
            parent.choose(values[sender.tag])
        }

        @objc func acted(_ sender: NSMenuItem) {
            guard actions.indices.contains(sender.tag) else { return }
            actions[sender.tag]()
        }
    }
}
