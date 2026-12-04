// SPDX-License-Identifier: MIT
import SwiftUI
import X1ScanCore

/// The narrow tool bar between the image and the settings panel (lot 1b),
/// in groups separated by a thin line, from the top: Navigate (hand, zoom),
/// Frame (crop, rule; they open Prepare > Framing), Measure (the base
/// pipette, lot 3a), then Show (grid, exposure zones) (user's request of
/// 2026-11-21; the order may change). Only tools that work are shown (the
/// neutral grey pipette came with lot 3b; the densitometer comes with lot 3c).
struct ToolColumnView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(spacing: 6) {
            tool(.hand)
            tool(.zoom)
            separator
            tool(.crop)
            tool(.straighten)
            separator
            // Measure: the base pipette (lot 3a) and the grey pipette (lot 3b), one button.
            PipetteGroupButton(model: model)
            separator
            gridButton
            zonesButton
            separator
            // File (lot 3a+): the metadata of the image shown.
            MetadataToolButton(model: model)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 10)
        .frame(width: 36)
        .frame(maxHeight: .infinity)
    }

    /// Between two groups.
    private var separator: some View {
        Divider()
            .frame(width: 22)
            .padding(.vertical, 2)
            .accessibilityHidden(true)
    }

    private func tool(_ tool: Tool) -> some View {
        let selected = model.tools.effective == tool
        return Button {
            model.tools.selected = tool
        } label: {
            ToolIcon(icon: .tool(tool), highlighted: selected)
        }
        .buttonStyle(.plain)
        .help(Strings.tooltip(.tool(tool)))
        .accessibilityLabel(Strings.toolName(tool))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// Exposure zones over the preview: the same setting as the checkbox of
    /// the Scan exposure section; available once a preview has been measured.
    private var zonesButton: some View {
        // What is drawn, not only the saved setting: no measured preview, no zones.
        let shown = model.showsExposureZones && model.exposure != nil
        return Button {
            model.showsExposureZones.toggle()
        } label: {
            ToolIcon(icon: .exposureZones, highlighted: shown)
        }
        .buttonStyle(.plain)
        .disabled(model.exposure == nil)
        .help(Strings.exposureZonesHelp)
        .accessibilityLabel(Strings.exposureZonesTool)
        .accessibilityValue(shown ? Strings.exposureZonesShown : Strings.exposureZonesHidden)
        .accessibilityAddTraits(shown ? .isSelected : [])
    }

    /// Shows or hides the grid (⌘'); the kind is chosen in its menu (right click) or in Image > Grid.
    private var gridButton: some View {
        let shown = model.grid.isVisible
        return Button {
            model.toggleGrid()
        } label: {
            ToolIcon(icon: .grid, highlighted: shown)
        }
        .buttonStyle(.plain)
        .help(Strings.tooltip(.gridButton))
        .accessibilityLabel(Strings.gridTool)
        .accessibilityValue(shown ? Strings.gridKind(model.grid.kind) : Strings.gridHidden)
        .accessibilityAddTraits(shown ? .isSelected : [])
        .contextMenu {
            ForEach(GridKind.allCases, id: \.self) { kind in
                Toggle(Strings.gridKind(kind), isOn: Binding {
                    model.grid.isVisible && model.grid.kind == kind
                } set: { _ in
                    model.showGrid(kind)
                })
            }
            Divider()
            Menu(Strings.gridColorMenu) {
                ForEach(GridColor.allCases, id: \.self) { color in
                    Toggle(Strings.gridColor(color), isOn: Binding { model.grid.color == color } set: { _ in
                        model.grid.color = color
                    })
                }
            }
            Menu(Strings.gridOpacityMenu) {
                ForEach(GridSettings.opacityChoices, id: \.self) { opacity in
                    Toggle(Strings.gridOpacity(opacity), isOn: Binding { abs(model.grid.opacity - opacity) < 1e-9 } set: { _ in
                        model.grid.opacity = opacity
                    })
                }
            }
            Divider()
            Button(model.grid.isVisible ? Strings.hideGrid : Strings.showGrid) { model.toggleGrid() }
        }
    }
}

/// The two pipettes in one button of the column, as a tool group (user's
/// tests of 2026-12-04): it shows the pipette selected, or the last one
/// used, with a small triangle in its corner; a click takes it; a long
/// press or a right click opens the menu of both, with their keys.
struct PipetteGroupButton: View {
    @Bindable var model: AppModel
    static let pipettes: [Tool] = [.basePipette, .greyPipette]

    var body: some View {
        let shown = model.shownPipette
        let other: Tool = shown == .basePipette ? .greyPipette : .basePipette
        let selected = model.tools.effective == shown
        Menu {
            ForEach(Self.pipettes, id: \.self) { tool in
                Toggle(isOn: Binding { model.tools.selected == tool } set: { _ in model.tools.selected = tool }) {
                    Text(Strings.pipetteMenuItem(tool))
                }
                .disabled(!model.pipetteAvailable(tool))
            }
        } label: {
            ToolIcon(icon: .tool(shown), highlighted: selected, available: model.pipetteAvailable(shown))
                .overlay(alignment: .bottomTrailing) {
                    // The group's mark, as in image editors.
                    Image(systemName: "arrowtriangle.right.fill")
                        .font(.system(size: 5))
                        .rotationEffect(.degrees(45))
                        .foregroundStyle(.secondary)
                        .padding(2)
                        .accessibilityHidden(true)
                }
        } primaryAction: {
            model.tools.selected = shown
            if model.tools.selected != shown { NSSound.beep() }
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .disabled(!Self.pipettes.contains { model.pipetteAvailable($0) })
        .help(Strings.tooltip(.tool(shown)) + " " + Strings.pipetteGroupHint)
        .accessibilityLabel(Strings.toolName(shown))
        .accessibilityHint(Strings.pipetteGroupHint)
        .accessibilityAddTraits(selected ? .isSelected : [])
        // VoiceOver: the other pipette as a named action (the long press and the right click are gestures).
        .accessibilityAction(named: Strings.toolName(other)) { model.tools.selected = other }
        .contextMenu {
            ForEach(Self.pipettes, id: \.self) { tool in
                Toggle(isOn: Binding { model.tools.selected == tool } set: { _ in model.tools.selected = tool }) {
                    Text(Strings.pipetteMenuItem(tool))
                }
                .disabled(!model.pipetteAvailable(tool))
            }
        }
    }
}

/// A button of the column: its symbol, tinted with a light background when
/// the tool is selected or the display it shows is on; dimmed when disabled.
struct ToolIcon: View {
    let icon: AppIcon
    let highlighted: Bool
    /// False: drawn dimmed though the button stays enabled (the pipette group, whose menu offers the other).
    var available = true
    @Environment(\.isEnabled) private var environmentEnabled
    private var isEnabled: Bool { environmentEnabled && available }

    var body: some View {
        Image(icon)
            .font(.system(size: 14))
            .frame(width: 28, height: 28)
            .contentShape(.rect)
            .foregroundStyle(highlighted ? Color.accentColor : Color.primary)
            .opacity(isEnabled ? 1 : 0.35)
            .background { if highlighted { RoundedRectangle(cornerRadius: 6).fill(Color.accentColor.opacity(0.18)) } }
    }
}
