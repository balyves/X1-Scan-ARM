// SPDX-License-Identifier: MIT
import SwiftUI
import X1ScanCore

/// The Metadata button of the tool column (lot 3a+): opens the IPTC fields
/// of the image shown in a popover, to see and edit them, with lot 2's
/// templates. Written as lot 2 does: inside an export that has XMP, in a
/// sidecar .xmp for a master or a 3F; a master is never rewritten.
struct MetadataToolButton: View {
    @Bindable var model: AppModel
    @State private var shown = false

    var body: some View {
        let file = model.metadataFileURL
        Button {
            shown = true
        } label: {
            ToolIcon(icon: .metadata, highlighted: shown)
        }
        .buttonStyle(.plain)
        .disabled(file == nil)
        .help(file != nil ? Strings.metadataToolHelp
              : model.imageKind == .scan ? Strings.metadataToolNoMaster : Strings.metadataToolNoFile)
        .accessibilityLabel(Strings.metadataTool)
        .popover(isPresented: $shown, arrowEdge: .leading) {
            if let file { MetadataEditorView(model: model, file: file, shown: $shown) }
        }
    }
}

/// The fields of the image shown, a template to fill them from, Save.
private struct MetadataEditorView: View {
    @Bindable var model: AppModel
    let file: URL
    @Binding var shown: Bool
    @State private var fields = MetadataTemplate(id: "image", name: "")
    @State private var previous = MetadataTemplate(id: "image", name: "")
    @State private var keywords = ""
    @State private var failure: String?
    /// The film fields unfolded (lot 2c), remembered.
    @AppStorage("MetadataFilmExpanded") private var filmExpanded = true

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(Strings.metadataTool).font(.headline)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: file.lastPathComponent)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
            Form {
                TextField(String(localized: "Author", comment: "Settings > Metadata: IPTC creator"), text: $fields.creator)
                TextField(String(localized: "Copyright", comment: "Settings > Metadata: IPTC copyright notice"), text: $fields.copyright)
                TextField(String(localized: "Contact", comment: "Settings > Metadata: IPTC creator's e-mail"), text: $fields.contact)
                TextField(String(localized: "Keywords", comment: "Settings > Metadata: IPTC keywords"), text: $keywords,
                          prompt: Text("Separated by commas", comment: "Settings > Metadata: placeholder of the Keywords field"))
                TextField(String(localized: "Caption", comment: "Settings > Metadata: IPTC description"), text: $fields.caption,
                          axis: .vertical)
                    .lineLimit(1...3)
                TextField(String(localized: "Credit", comment: "Settings > Metadata: IPTC credit line"), text: $fields.credit)
            }
            .frame(width: 340)
            DisclosureGroup(isExpanded: $filmExpanded) {
                FilmFieldsSection(film: $fields.film)
                    .padding(.top, 4)
            } label: {
                Text(Strings.filmFieldsSection)
                    .font(.callout.weight(.semibold))
                    .help(Strings.filmFieldsSectionHelp)
            }
            .disclosureGroupStyle(CompactDisclosureStyle(texts: Strings.foldTexts, isHeader: true))
            .frame(width: 340, alignment: .leading)
            Text(ImageMetadata.writesSidecar(file) ? Strings.metadataWritesSidecar : Strings.metadataWritesInside)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if ImageMetadata.keptInFile(fields, file: file) {
                Text(Strings.metadataKeptInMaster)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let failure {
                Label(failure, systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Menu(Strings.metadataFillFromTemplate) {
                    ForEach(model.metadataTemplates.templates) { template in
                        Button(template.name.isEmpty ? Strings.metadataUntitled : template.name) {
                            fields.keywords = MetadataTemplate.keywords(from: keywords)
                            fields = ImageMetadata.filling(fields, from: template)
                            keywords = fields.keywords.joined(separator: ", ")
                        }
                    }
                }
                .fixedSize()
                .disabled(model.metadataTemplates.templates.isEmpty)
                .help(Strings.metadataFillHelp)
                Spacer()
                Button(String(localized: "Cancel", comment: "Button")) { shown = false }
                    .keyboardShortcut(.cancelAction)
                Button(Strings.metadataSave) { save() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(14)
        .onAppear {
            previous = ImageMetadata.read(file)
            fields = previous
            // The recipe's film fields, and the FlexColor preset's film (lot 2c).
            fields.film = model.filmFields(startingFrom: previous.film)
            keywords = previous.cleanKeywords.joined(separator: ", ")
        }
    }

    private func save() {
        fields.keywords = MetadataTemplate.keywords(from: keywords)
        switch ImageMetadata.save(fields, previous: previous, to: file) {
        case .embedded, .sidecar:
            // Kept with the image, for its exports (lot 2c).
            if file == model.metadataFileURL { model.setRecipeFilm(fields.film) }
            shown = false
        case .skipped:
            failure = Strings.metadataNotWritten
        case .failed(let reason):
            failure = switch reason {
            case .unreadableMetadata: Strings.metadataUnreadable
            case .file(let detail): detail
            }
        }
    }
}
