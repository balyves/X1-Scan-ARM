// SPDX-License-Identifier: MIT
import AppKit
import SwiftUI
import X1ScanCore

/// Settings > Metadata (lot 2, step E): IPTC templates, the default one
/// (exports; author and copyright in the master), and the editing of files
/// already scanned.
struct MetadataSettings: View {
    @Bindable var model: AppModel
    @State private var editedID: String?
    /// The keywords as typed; split into the template on Return or leaving the field.
    @State private var keywordsText = ""
    @FocusState private var keywordsFocused: Bool

    var body: some View {
        Form {
            Section(String(localized: "Templates", comment: "Settings > Metadata: section title")) {
                HStack {
                    Picker(String(localized: "Template", comment: "Settings > Metadata: the template being edited"),
                           selection: edited) {
                        if model.metadataTemplates.templates.isEmpty {
                            Text("metadata.none", comment: "Settings > Metadata: no template").tag(String?.none)
                        }
                        ForEach(model.metadataTemplates.templates) { Text(verbatim: Self.title($0)).tag(Optional($0.id)) }
                    }
                    .help(Text("The template whose fields are shown below.", comment: "Tooltip of Settings > Metadata > Template"))
                    Button {
                        let name = String(localized: "New Template", comment: "Settings > Metadata: name of a template just added")
                        editedID = model.metadataTemplates.add(named: name)
                    } label: { Image(systemName: "plus") }
                        .help(Text("Adds a template.", comment: "Tooltip of the + button of Settings > Metadata"))
                        .accessibilityLabel(Text("Add Template", comment: "VoiceOver label of the + button of Settings > Metadata"))
                    Button {
                        if let id = currentID { model.metadataTemplates.remove(id: id) }
                        editedID = model.metadataTemplates.templates.first?.id
                    } label: { Image(systemName: "minus") }
                        .disabled(currentID == nil)
                        .help(Text("Removes the template shown.", comment: "Tooltip of the − button of Settings > Metadata"))
                        .accessibilityLabel(Text("Remove Template", comment: "VoiceOver label of the − button of Settings > Metadata"))
                }
                Picker(String(localized: "Default", comment: "Settings > Metadata: the template applied to exports and, for author and copyright, to the master"),
                       selection: $model.metadataTemplates.defaultID) {
                    Text("metadata.none", comment: "Settings > Metadata: no template").tag(String?.none)
                    ForEach(model.metadataTemplates.templates) { Text(verbatim: Self.title($0)).tag(Optional($0.id)) }
                }
                .help(Text("Applied to every export; its author and copyright are also written in each master, once. The first template created becomes the default.",
                           comment: "Tooltip of Settings > Metadata > Default"))
            }
            if let index = currentIndex {
                Section(String(localized: "Fields", comment: "Settings > Metadata: section title, the fields of the template shown")) {
                    TextField(String(localized: "Name", comment: "Settings > Metadata: the template's name"),
                              text: $model.metadataTemplates.templates[index].name,
                              prompt: Text("Untitled", comment: "Settings > Metadata: placeholder of an empty template name"))
                        .help(Text("The template's name, in the menus.", comment: "Tooltip of Settings > Metadata > Name"))
                    TextField(String(localized: "Author", comment: "Settings > Metadata: IPTC creator"),
                              text: $model.metadataTemplates.templates[index].creator, prompt: notWritten)
                        .help(Text("Written as the creator (dc:creator; Creator in Lightroom).", comment: "Tooltip of Settings > Metadata > Author"))
                    TextField(String(localized: "Copyright", comment: "Settings > Metadata: IPTC copyright notice"),
                              text: $model.metadataTemplates.templates[index].copyright, prompt: notWritten)
                        .help(Text("Written as the copyright notice (dc:rights; Copyright in Lightroom).", comment: "Tooltip of Settings > Metadata > Copyright"))
                    TextField(String(localized: "Contact", comment: "Settings > Metadata: IPTC creator's e-mail"),
                              text: $model.metadataTemplates.templates[index].contact,
                              prompt: Text("E-mail", comment: "Settings > Metadata: placeholder of the Contact field"))
                        .help(Text("Written as the creator's work e-mail (Iptc4xmpCore:CiEmailWork; Email in Lightroom's IPTC Contact).",
                                   comment: "Tooltip of Settings > Metadata > Contact"))
                    TextField(String(localized: "Keywords", comment: "Settings > Metadata: IPTC keywords"),
                              text: $keywordsText,
                              prompt: Text("Separated by commas", comment: "Settings > Metadata: placeholder of the Keywords field"))
                        .focused($keywordsFocused)
                        .onSubmit { commitKeywords(index) }
                        .onChange(of: keywordsFocused) { _, focused in if !focused { commitKeywords(index) } }
                        .help(Text("Written as keywords (dc:subject; Keywords in Lightroom), separated by commas or semicolons.",
                                   comment: "Tooltip of Settings > Metadata > Keywords"))
                    TextField(String(localized: "Caption", comment: "Settings > Metadata: IPTC description"),
                              text: $model.metadataTemplates.templates[index].caption, prompt: notWritten, axis: .vertical)
                        .lineLimit(1...3)
                        .help(Text("Written as the caption (dc:description; Caption in Lightroom).",
                                   comment: "Tooltip of Settings > Metadata > Caption"))
                    TextField(String(localized: "Credit", comment: "Settings > Metadata: IPTC credit line"),
                              text: $model.metadataTemplates.templates[index].credit, prompt: notWritten)
                        .help(Text("Written as the credit line (photoshop:Credit; Credit Line in Lightroom).", comment: "Tooltip of Settings > Metadata > Credit"))
                }
                // The film fields a template may give (lot 2c): a camera, a developer…
                Section {
                    // No frame number in a template: it would go on every image.
                    FilmFieldsSection(film: $model.metadataTemplates.templates[index].film, showsFrame: false)
                        .controlSize(.small)
                } header: {
                    Text(Strings.filmFieldsSection).help(Strings.filmFieldsSectionHelp)
                }
            }
            Section(String(localized: "Files already scanned", comment: "Settings > Metadata: section title")) {
                Button(String(localized: "Edit Metadata of Files…", comment: "Menu item and button: apply a template to files already saved")) {
                    MetadataBatch.run(model: model, window: NSApp.keyWindow)
                }
                .help(Strings.rollButtonHelp)
            }
        }
        .formStyle(.grouped)
        .onAppear {
            if currentID == nil { editedID = model.metadataTemplates.templates.first?.id }
            loadKeywords()
        }
        .onChange(of: currentID) { _, _ in loadKeywords() }
    }

    private var notWritten: Text {
        Text("Not written", comment: "Placeholder of an empty field whose value is not written: Settings > Export > Scanner owner, Settings > Metadata fields")
    }

    private var currentID: String? {
        model.metadataTemplates.template(id: editedID)?.id ?? model.metadataTemplates.templates.first?.id
    }

    private var currentIndex: Int? {
        currentID.flatMap { id in model.metadataTemplates.templates.firstIndex { $0.id == id } }
    }

    private var edited: Binding<String?> {
        Binding { currentID } set: { editedID = $0 }
    }

    /// The keywords of the template shown, as one text.
    private func loadKeywords() {
        keywordsText = currentIndex.map { model.metadataTemplates.templates[$0].cleanKeywords.joined(separator: ", ") } ?? ""
    }

    private func commitKeywords(_ index: Int) {
        guard model.metadataTemplates.templates.indices.contains(index) else { return }
        model.metadataTemplates.templates[index].keywords = MetadataTemplate.keywords(from: keywordsText)
    }

    /// A template's name in the menus; "Untitled" when empty.
    static func title(_ template: MetadataTemplate) -> String {
        let name = template.name.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? String(localized: "Untitled", comment: "Settings > Metadata: placeholder of an empty template name") : name
    }
}

/// File > Edit Metadata of Files…: choose files or a folder, then a template;
/// the files are edited off the main thread, with a progress window and Cancel.
@MainActor
enum MetadataBatch {
    static func run(model: AppModel, window: NSWindow?) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = String(localized: "Choose", comment: "Open panel button")
        panel.message = String(localized: "Files (TIFF, DNG, FFF, 3F) or folders whose metadata to edit. Sub-folders are not gone into.",
                               comment: "Open panel message of Edit Metadata of Files…")
        guard panel.runModal() == .OK else { return }
        let files = MetadataEditor.files(in: panel.urls)
        guard !files.isEmpty else {
            summary(String(localized: "No TIFF, DNG, FFF or 3F file was chosen (sub-folders are not gone into).",
                           comment: "Result of Edit Metadata of Files…"))
            return
        }
        let alert = NSAlert()
        alert.messageText = Strings.rollTitle(files.count)
        alert.informativeText = Strings.rollMessage
        // A template (or none), the film fields of the roll and the frames' numbering (lot 2c).
        let templates = model.metadataTemplates.templates
        let choice = RollChoice(templateID: model.metadataTemplates.defaultID ?? templates.first?.id)
        let accessory = NSHostingView(rootView: RollAccessory(templates: templates, choice: choice))
        accessory.frame.size = accessory.fittingSize
        alert.accessoryView = accessory
        alert.addButton(withTitle: String(localized: "Apply", comment: "Button of Edit Metadata of Files…"))
        alert.addButton(withTitle: String(localized: "Cancel", comment: "Button"))
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        var template = templates.first { $0.id == choice.templateID } ?? MetadataTemplate(id: "roll", name: "")
        template.film = template.film.merged(with: choice.film)
        let numbering = RollNumbering(enabled: choice.numbers, start: RollChoice.clamped(choice.start))
        guard !template.isEmpty || numbering.enabled else {
            summary(Strings.rollNothingToWrite)
            return
        }
        Progress.run(files: files, template: template, numbering: numbering, window: window)
    }

    fileprivate static func report(embedded: Int, sidecars: Int, failed: [(String, MetadataEditor.Failure)], stopped: Bool) {
        var text = String(localized: "In the file: \(embedded). In a sidecar .xmp: \(sidecars).",
                          comment: "Result of Edit Metadata of Files…; the numbers of files")
        if stopped {
            text += "\n" + String(localized: "Stopped before the end.", comment: "Result of Edit Metadata of Files… after Cancel")
        }
        if !failed.isEmpty {
            text += "\n" + String(localized: "Not written: \(failed.count).", comment: "Result of Edit Metadata of Files…; the number of failures")
            for (name, failure) in failed.prefix(5) {
                let reason: String = switch failure {
                case .unreadableMetadata:
                    String(localized: "its XMP metadata cannot be read", comment: "Result of Edit Metadata of Files…: why a file was not written")
                case .file(let detail): detail
                }
                text += "\n" + String(localized: "\(name): \(reason)", comment: "Result of Edit Metadata of Files…: a file name and why it was not written")
            }
        }
        summary(text)
    }

    private static func summary(_ text: String) {
        let alert = NSAlert()
        alert.messageText = String(localized: "Edit Metadata of Files", comment: "Title of the result of Edit Metadata of Files…")
        alert.informativeText = text
        alert.runModal()
    }

    /// A small window: the file being written, a bar, and Cancel.
    @MainActor
    private final class Progress {
        private static var current: Progress?
        private let panel: NSPanel
        private let bar = NSProgressIndicator()
        private let label = NSTextField(labelWithString: "")
        private var cancelled = false

        static func run(files: [URL], template: MetadataTemplate, numbering: RollNumbering, window: NSWindow?) {
            let progress = Progress(count: files.count, window: window)
            current = progress
            Task { await progress.work(files: files, template: template, numbering: numbering) }
        }

        private init(count: Int, window: NSWindow?) {
            panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 360, height: 110), styleMask: [.titled], backing: .buffered, defer: false)
            panel.title = String(localized: "Edit Metadata of Files", comment: "Title of the result of Edit Metadata of Files…")
            bar.isIndeterminate = false
            bar.minValue = 0
            bar.maxValue = Double(count)
            label.lineBreakMode = .byTruncatingMiddle
            let cancel = NSButton(title: String(localized: "Cancel", comment: "Button"), target: nil, action: nil)
            let stack = NSStackView(views: [label, bar, cancel])
            stack.orientation = .vertical
            stack.alignment = .leading
            stack.edgeInsets = NSEdgeInsets(top: 16, left: 20, bottom: 16, right: 20)
            panel.contentView = stack
            bar.widthAnchor.constraint(equalToConstant: 320).isActive = true
            cancel.target = self
            cancel.action = #selector(cancel(_:))
            if let window { panel.setFrameOrigin(NSPoint(x: window.frame.midX - 180, y: window.frame.midY)) } else { panel.center() }
            panel.makeKeyAndOrderFront(nil)
        }

        @objc private func cancel(_ sender: Any?) { cancelled = true }

        private func work(files: [URL], template: MetadataTemplate, numbering: RollNumbering) async {
            var embedded = 0, sidecars = 0, failed: [(String, MetadataEditor.Failure)] = []
            // One frame per name: a master and its raw TIFF share a number.
            let frames = RollNumbering.frameIndices(files)
            for (index, file) in files.enumerated() {
                if cancelled { break }
                label.stringValue = file.lastPathComponent
                // The frame's number in the files' order (they are sorted by name).
                let fileTemplate = numbering.template(template, at: frames[index])
                let outcome = await Task.detached(priority: .userInitiated) { MetadataEditor.apply(fileTemplate, to: file) }.value
                switch outcome {
                case .embedded: embedded += 1
                case .sidecar: sidecars += 1
                case .skipped: break
                case .failed(let failure): failed.append((file.lastPathComponent, failure))
                }
                bar.doubleValue = Double(index + 1)
            }
            panel.orderOut(nil)
            Progress.current = nil
            let done = embedded + sidecars + failed.count
            MetadataBatch.report(embedded: embedded, sidecars: sidecars, failed: failed,
                                 stopped: cancelled && done < files.count)
        }
    }
}

/// What Edit Metadata of Files… applies (lot 2c): a template or none, the
/// roll's film fields, the frames numbered from `start`.
@MainActor
@Observable
final class RollChoice {
    var templateID: String?
    var film = FilmFields()
    var numbers = false
    var start = 1

    static let startRange = 0...9_999
    static func clamped(_ value: Int) -> Int { min(max(value, startRange.lowerBound), startRange.upperBound) }

    init(templateID: String?) { self.templateID = templateID }
}

/// The alert's accessory of Edit Metadata of Files….
private struct RollAccessory: View {
    let templates: [MetadataTemplate]
    @Bindable var choice: RollChoice

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker(String(localized: "Template", comment: "Settings > Metadata: the template being edited"), selection: $choice.templateID) {
                Text(Strings.rollTemplateNone).tag(String?.none)
                ForEach(templates) { Text(verbatim: MetadataSettings.title($0)).tag(Optional($0.id)) }
            }
            .frame(width: FilmFieldsSection.width)
            .help(Strings.rollTemplateHelp)
            Text(Strings.filmFieldsSection)
                .font(.callout.weight(.semibold))
                .help(Strings.filmFieldsSectionHelp)
                .accessibilityAddTraits(.isHeader)
            FilmFieldsSection(film: $choice.film, showsFrame: false)
            HStack(spacing: 6) {
                Toggle(Strings.rollNumbering, isOn: $choice.numbers)
                    .toggleStyle(.checkbox)
                // Applied at each keystroke: Apply may be clicked without leaving the field.
                TextField(Strings.rollNumberingStart, text: Binding {
                    String(choice.start)
                } set: { text in
                    let digits = text.filter(\.isNumber)
                    choice.start = RollChoice.clamped(Int(digits.prefix(4)) ?? 0)
                })
                    .textFieldStyle(.roundedBorder)
                    .monospacedDigit()
                    .frame(width: 52)
                    .disabled(!choice.numbers)
                    .accessibilityLabel(Strings.rollNumberingStart)
                Stepper(Strings.rollNumberingStart, value: $choice.start, in: RollChoice.startRange)
                    .labelsHidden()
                    .disabled(!choice.numbers)
            }
            .help(Strings.rollNumberingHelp)
        }
        .controlSize(.small)
        .padding(.vertical, 4)
    }
}
