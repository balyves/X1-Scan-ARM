// SPDX-License-Identifier: MIT
import Foundation
import Testing
import X1Image
@testable import X1ScanCore

/// Lot 2c, step B: the film fields, in templates, recipes and XMP. Every
/// value is written by the test (CLAUDE.md, rule 2: no client, no serial).
@MainActor
struct FilmFieldsTests {
    static let date = Date(timeIntervalSince1970: 1_795_000_000)

    static func film() -> FilmFields {
        var film = FilmFields()
        film.brand = "BRANDCO"
        film.stock = "Colour 400"
        film.boxSpeed = 400
        film.exposureIndex = 800
        film.developer = "C-41"
        film.pushPull = 1
        film.cameraMake = "CamCo"
        film.cameraModel = "Model 6"
        film.lens = "Lens 80 mm"
        film.roll = "R-12"
        film.frame = "7"
        film.shotDate = "2026-11-30"
        return film
    }

    static func template(_ film: FilmFields) -> MetadataTemplate {
        var template = MetadataTemplate(id: "t", name: "T")
        template.film = film
        return template
    }

    static func text(_ data: Data) -> String { String(decoding: data, as: UTF8.self) }

    /// The value of `name` (element or attribute) in `namespace`.
    static func value(_ packet: Data, _ name: String, _ namespace: String) throws -> [String] {
        let document = try XMLDocument(data: packet, options: [])
        let description = try #require(try document.nodes(forXPath: "//*[local-name()='Description']").first as? XMLElement)
        if let found = XMPMerge.value(of: name, uri: namespace, in: description) {
            let list = XMPMerge.items(of: name, uri: namespace, in: description)
            return list.isEmpty ? [found] : list
        }
        return []
    }

    static let tiff = "http://ns.adobe.com/tiff/1.0/"
    static let aux = "http://ns.adobe.com/exif/1.0/aux/"
    static let exif = "http://ns.adobe.com/exif/1.0/"
    static let lr = "http://ns.adobe.com/lightroom/1.0/"

    // MARK: Model

    @Test func savedTemplatesAndRecipesStillRead() throws {
        let old = #"{"id":"a","name":"Studio","creator":"Someone","copyright":"","contact":"","keywords":[],"caption":"","credit":""}"#
        let template = try JSONDecoder().decode(MetadataTemplate.self, from: Data(old.utf8))
        #expect(template.creator == "Someone" && template.film.isEmpty, "a template from before lot 2c")
        let again = try JSONDecoder().decode(MetadataTemplate.self, from: JSONEncoder().encode(Self.template(Self.film())))
        #expect(again.film == Self.film())
        var recipe = Recipe()
        #expect(!(Self.text(try recipe.jsonData())).contains("\"film\""), "no film block when empty")
        recipe.film = Self.film()
        let read = try Recipe.decode(from: recipe.jsonData())
        #expect(read.film == Self.film() && read.version == 6)
        let five = Self.text(try Recipe().jsonData()).replacingOccurrences(of: "\"version\" : 6", with: "\"version\" : 5")
        #expect(five.contains("\"version\" : 5"))
        let fromFive = try Recipe.decode(from: Data(five.utf8))
        #expect(fromFive.film == nil && fromFive.version == 6, "a version 5 recipe")
    }

    @Test func valuesAreCheckedBeforeBeingWritten() {
        var film = FilmFields()
        #expect(film.isEmpty)
        film.boxSpeed = 0
        film.pushPull = 9
        film.shotDate = "2026-02-30"
        #expect(film.isEmpty, "no ISO 0, no push of 9 stops, no 30 February")
        film.boxSpeed = 400
        #expect(film.isoSpeed == 400, "shot at box speed without an exposure index")
        film.exposureIndex = 1_600
        #expect(film.isoSpeed == 1_600)
        #expect(FilmFields.day(from: "2026-11-30") != nil && FilmFields.text(of: FilmFields.day(from: "2026-11-30")!) == "2026-11-30")
    }

    @Test func thePresetsFilmFillsAnEmptyFilm() {
        let filled = FilmFields().prefilled(stock: "Portra 400", brand: nil)
        #expect(filled.stock == "Portra 400" && filled.brand == "KODAK", "the brand from the film's name")
        var named = FilmFields()
        named.stock = "Own film"
        #expect(named.prefilled(stock: "Portra 400", brand: nil).stock == "Own film", "a film typed stays")
        var recipe = Recipe()
        recipe.film = { var f = FilmFields(); f.lens = "Recipe lens"; return f }()
        var base = MetadataTemplate(id: "d", name: "D")
        base.film.lens = "Template lens"
        base.film.cameraModel = "Template camera"
        let template = MetadataTemplate.withFilm(base, recipe: recipe)
        #expect(template?.film.lens == "Recipe lens" && template?.film.cameraModel == "Template camera")
        #expect(MetadataTemplate.withFilm(nil, recipe: Recipe()) == nil, "nothing to write")
    }

    // MARK: XMP

    @Test func everyFieldIsWrittenAndReadBack() throws {
        let packet = try XMPMerge.apply(Self.template(Self.film()), to: nil, date: Self.date, keywordRoot: "Film")
        #expect(try XMLDocument(data: packet, options: []).rootElement() != nil)
        #expect(XMPFields.read(packet).film == Self.film())
        #expect(try Self.value(packet, "ISOSpeedRatings", Self.exif) == ["800"])
        #expect(try Self.value(packet, "DateTimeOriginal", Self.exif) == ["2026-11-30"])
        #expect(try Self.value(packet, "TransmissionReference", "http://ns.adobe.com/photoshop/1.0/") == ["R-12"])
        #expect(try Self.value(packet, "Make", Self.tiff) == ["CamCo"] && Self.value(packet, "Model", Self.tiff) == ["Model 6"])
        #expect(try Self.value(packet, "Lens", Self.aux) == ["Lens 80 mm"])
        #expect(try Self.value(packet, "PushPull", XMPPacket.namespace) == ["+1"])
        #expect(try Self.value(packet, "hierarchicalSubject", Self.lr) == ["Film|BRANDCO|Colour 400"])
        #expect(!MetadataEditor.isMasterPacket(packet))
    }

    @Test func theCameraReplacesTheScannerOnlyWhenGiven() throws {
        let info = MasterInfo(source: .virtual, resolution: 2_000, appVersion: "0.2", date: Self.date)
        var device = info
        device.lens = "Holder 6x6"
        var noCamera = Self.film()
        noCamera.cameraMake = ""
        noCamera.cameraModel = ""
        noCamera.lens = ""
        let plain = XMPPacket.export(software: "X1 Scan test", date: Self.date, template: Self.template(noCamera), device: device)
        #expect(try Self.value(plain, "Make", Self.tiff) == [DNGMetadata.make], "no camera: the scanner stays")
        #expect(try Self.value(plain, "Lens", Self.aux) == ["Holder 6x6"])
        #expect(try Self.value(plain, "ScannerMake", XMPPacket.namespace).isEmpty)

        let packet = XMPPacket.export(software: "X1 Scan test", date: Self.date, template: Self.template(Self.film()), device: device)
        #expect(try Self.value(packet, "Make", Self.tiff) == ["CamCo"])
        #expect(try Self.value(packet, "ScannerMake", XMPPacket.namespace) == [DNGMetadata.make], "the scanner kept aside")
        #expect(try Self.value(packet, "ScannerModel", XMPPacket.namespace) == [DNGMetadata.model])
        #expect(try Self.value(packet, "Lens", Self.aux) == ["Lens 80 mm"])
        #expect(try Self.value(packet, "Holder", XMPPacket.namespace) == ["Holder 6x6"])

        // The camera and lens emptied later: the scanner and holder come back.
        let previous = XMPFields.read(packet)
        var emptied = previous
        emptied.film.cameraMake = ""
        emptied.film.cameraModel = ""
        emptied.film.lens = ""
        let cleared = previous.writtenProperties.filter { written in
            !emptied.writtenProperties.contains { $0.prefix == written.prefix && $0.name == written.name }
        }
        let back = try XMPMerge.apply(emptied, to: packet, date: Self.date, clearing: cleared, keywordRoot: "Film")
        #expect(try Self.value(back, "Make", Self.tiff) == [DNGMetadata.make])
        #expect(try Self.value(back, "Model", Self.tiff) == [DNGMetadata.model])
        #expect(try Self.value(back, "Lens", Self.aux) == ["Holder 6x6"])
        #expect(try Self.value(back, "ScannerMake", XMPPacket.namespace).isEmpty)
        #expect(try Self.value(back, "CameraMake", XMPPacket.namespace).isEmpty)
    }

    @Test func onlyTheFilmKeywordIsReplaced() throws {
        let existing = try XMPMerge.apply(Self.template(Self.film()), to: nil, date: Self.date, keywordRoot: "Pellicule")
        // A hierarchical keyword of the user's, written by another application.
        let text = Self.text(existing).replacingOccurrences(
            of: "<rdf:li>Pellicule|BRANDCO|Colour 400</rdf:li>",
            with: "<rdf:li>Places|Studio</rdf:li><rdf:li>Pellicule|BRANDCO|Colour 400</rdf:li>")
        var other = Self.film()
        other.stock = "Mono 100"
        let changed = try XMPMerge.apply(Self.template(other), to: Data(text.utf8), date: Self.date, keywordRoot: "Film")
        #expect(try Self.value(changed, "hierarchicalSubject", Self.lr) == ["Places|Studio", "Film|BRANDCO|Mono 100"])
        #expect(FilmFields.keywordRoot(languages: ["fr-CH"]) == "Pellicule" && FilmFields.keywordRoot(languages: ["en"]) == "Film")
    }

    @Test func aDNGExportKeepsTheScannerInIFD0AndTheHolderAside() throws {
        var info = MasterInfo(source: .virtual, resolution: 2_000, appVersion: "0.2", date: Self.date)
        info.lens = "Holder 6x6"
        info.filmStock = "Preset film"
        let packet = XMPPacket.master(info, template: Self.template(Self.film()))
        #expect(try XMLDocument(data: packet, options: []).rootElement() != nil)
        #expect(try Self.value(packet, "Lens", Self.aux) == ["Lens 80 mm"])
        #expect(try Self.value(packet, "Holder", XMPPacket.namespace) == ["Holder 6x6"])
        #expect(try Self.value(packet, "ScannerMake", XMPPacket.namespace) == [DNGMetadata.make])
        #expect(try Self.value(packet, "FilmStock", XMPPacket.namespace) == ["Colour 400"], "the film fields' film, once")
        #expect(ExportService.lensModel(info, Self.template(Self.film())) == "Lens 80 mm")
        #expect(ExportService.lensModel(info, nil) == "Holder 6x6")
        let master = Self.text(XMPPacket.master(info))
        #expect(!master.contains("xmlns:lr") && master.contains("<aux:Lens>Holder 6x6</aux:Lens>"), "a master as before")
    }

    @Test func theMetadataToolSavesFilmFieldsInASidecar() throws {
        let folder = try OpenImageTests.folder()
        let file = folder.appending(path: "old.fff")
        try Data("not read".utf8).write(to: file)
        let previous = ImageMetadata.read(file)
        var fields = previous
        fields.film = Self.film()
        let outcome = ImageMetadata.save(fields, previous: previous, to: file, date: Self.date)
        #expect(outcome == .sidecar(folder.appending(path: "old.xmp")))
        let read = ImageMetadata.read(file)
        #expect(read.film == Self.film())
        var less = read
        less.film.developer = ""
        less.film.pushPull = nil
        _ = ImageMetadata.save(less, previous: read, to: file, date: Self.date)
        let after = ImageMetadata.read(file)
        #expect(after.film.developer.isEmpty && after.film.pushPull == nil && after.film.stock == "Colour 400",
                "a field emptied is removed, the others stay")
    }

    @Test func aRollIsNumberedInTheFilesOrder() {
        let base = Self.template(Self.film())
        let numbering = RollNumbering(enabled: true, start: 12)
        #expect(numbering.template(base, at: 0).film.frame == "12" && numbering.template(base, at: 3).film.frame == "15")
        #expect(RollNumbering(enabled: false, start: 12).template(base, at: 3).film.frame == "7", "off: as the template has it")
    }

    @Test func theToolStartsFromThePresetsFilmAndSavingKeepsUndo() async throws {
        let (model, undo) = try await FlexColorRepriseTests.open(.never)
        let (_, folder) = try FlexColorPresetTests.library([("KODAK/Portra 400 06-231.xml", (6, 231))])
        model.flexColorPresetsFolder = folder
        model.reloadFlexColorPresets()
        undo.beginUndoGrouping()
        model.chooseFlexColorPreset(try #require(model.flexColorPresets.presets.first))
        undo.endUndoGrouping()
        #expect(undo.canUndo)
        let start = model.filmFields(startingFrom: FilmFields())
        #expect(start.stock == "Portra 400" && start.brand == "KODAK")
        var read = FilmFields()
        read.stock = "Typed film"
        #expect(model.filmFields(startingFrom: read).stock == "Typed film")
        model.setRecipeFilm(Self.film())
        #expect(model.recipe.film == Self.film() && undo.canUndo, "metadata saved: the Undo steps stay")
        model.setRecipeFilm(FilmFields())
        #expect(model.recipe.film == nil)
    }

    @Test func aPartialCameraStaysAsideThroughOtherEdits() throws {
        var device = MasterInfo(source: .virtual, resolution: 2_000, appVersion: "0.2", date: Self.date)
        device.lens = "Holder 6x6"
        var modelOnly = FilmFields()
        modelOnly.cameraModel = "F3"
        let packet = XMPPacket.export(software: "X1 Scan test", date: Self.date, template: Self.template(modelOnly), device: device)
        #expect(try Self.value(packet, "Make", Self.tiff).isEmpty && Self.value(packet, "Model", Self.tiff) == ["F3"])
        // A caption alone, later: the scanner does not come back half.
        var caption = MetadataTemplate(id: "c", name: "")
        caption.caption = "A caption"
        let edited = try XMPMerge.apply(caption, to: packet, date: Self.date, keywordRoot: "Film")
        #expect(try Self.value(edited, "Make", Self.tiff).isEmpty && Self.value(edited, "Model", Self.tiff) == ["F3"])
        #expect(try Self.value(edited, "ScannerMake", XMPPacket.namespace) == [DNGMetadata.make])
    }

    @Test func aUsersFilmKeywordIsKept() throws {
        var film = FilmFields()
        film.brand = "BRANDCO"
        film.stock = "Colour 400"
        let first = try XMPMerge.apply(Self.template(film), to: nil, date: Self.date, keywordRoot: "Film")
        let text = Self.text(first).replacingOccurrences(
            of: "<rdf:li>Film|BRANDCO|Colour 400</rdf:li>",
            with: "<rdf:li>Film|Black and white</rdf:li><rdf:li>Film|BRANDCO|Colour 400</rdf:li>")
        film.stock = "A|B"
        let changed = try XMPMerge.apply(Self.template(film), to: Data(text.utf8), date: Self.date, keywordRoot: "Film")
        #expect(try Self.value(changed, "hierarchicalSubject", Self.lr) == ["Film|Black and white", "Film|BRANDCO|A/B"],
                "only X1 Scan's former film keyword is replaced; | inside a name becomes /")
    }

    @Test func filesOfTheSameNameAreOneFrame() {
        let files: [URL] = ["X1-001.dng", "X1-001.tif", "X1-002.dng", "X1-003.tif"].map { URL(filePath: "/tmp/roll/\($0)") }
        #expect(RollNumbering.frameIndices(files) == [0, 0, 1, 2])
    }

    /// A classic little-endian TIFF whose only IFD entry is the XMP packet (tag 700).
    static func tiff(with packet: Data) -> Data {
        var data = Data([0x49, 0x49, 42, 0, 8, 0, 0, 0])
        func u16(_ v: Int) { data.append(contentsOf: [UInt8(v & 0xFF), UInt8(v >> 8 & 0xFF)]) }
        func u32(_ v: Int) { data.append(contentsOf: [UInt8(v & 0xFF), UInt8(v >> 8 & 0xFF), UInt8(v >> 16 & 0xFF), UInt8(v >> 24 & 0xFF)]) }
        u16(1)
        u16(700); u16(7); u32(packet.count); u32(26)
        u32(0)
        data.append(packet)
        return data
    }

    /// A file that takes a sidecar (here a master named by its recipe) and
    /// carries a camera in its own XMP: emptied in the Metadata tool, the
    /// camera must not come back from the file when the image is read again.
    @Test func aCameraEmptiedInASidecarDoesNotComeBack() throws {
        let folder = try OpenImageTests.folder()
        var device = MasterInfo(source: .virtual, resolution: 2_000, appVersion: "0.2", date: Self.date)
        device.lens = "Holder 6x6"
        let packet = XMPPacket.export(software: "X1 Scan test", date: Self.date, template: Self.template(Self.film()), device: device)
        let file = folder.appending(path: "X1-001.tif")
        try Self.tiff(with: packet).write(to: file)
        var recipe = Recipe()
        recipe.master = MasterReference(file: "X1-001.tif", sha256: "0")
        try recipe.jsonData().write(to: Recipe.fileURL(forImage: file))
        #expect(ImageMetadata.writesSidecar(file), "protected: a sidecar")

        let previous = ImageMetadata.read(file)
        #expect(previous.film.cameraModel == "Model 6" && previous.film.lens == "Lens 80 mm")
        var fields = previous
        fields.film.cameraMake = ""
        fields.film.cameraModel = ""
        fields.film.lens = ""
        fields.film.developer = ""
        let before = try Data(contentsOf: file)
        _ = ImageMetadata.save(fields, previous: previous, to: file, date: Self.date)
        #expect(try Data(contentsOf: file) == before, "the file itself is never rewritten")
        let read = ImageMetadata.read(file)
        #expect(read.film.cameraMake.isEmpty && read.film.cameraModel.isEmpty && read.film.lens.isEmpty && read.film.developer.isEmpty,
                "emptied: it does not come back from the file")
        #expect(read.film.stock == "Colour 400" && read.film.roll == "R-12", "the other fields stay")
        // Filled again later: the sidecar's value shows.
        var again = read
        again.film.cameraModel = "Model 7"
        _ = ImageMetadata.save(again, previous: read, to: file, date: Self.date)
        #expect(ImageMetadata.read(file).film.cameraModel == "Model 7")

        // No longer protected (its recipe gone): edited inside, the blanks of the
        // old sidecar no longer hide what is typed.
        var blank = ImageMetadata.read(file)
        blank.film.cameraModel = ""
        _ = ImageMetadata.save(blank, previous: ImageMetadata.read(file), to: file, date: Self.date)
        #expect(ImageMetadata.read(file).film.cameraModel.isEmpty)
        try FileManager.default.removeItem(at: Recipe.fileURL(forImage: file))
        #expect(!ImageMetadata.writesSidecar(file))
        var typed = ImageMetadata.read(file)
        let typedPrevious = typed
        typed.film.lens = "Lens 50 mm"
        #expect(ImageMetadata.save(typed, previous: typedPrevious, to: file, date: Self.date) == .embedded)
        #expect(ImageMetadata.read(file).film.lens == "Lens 50 mm", "typed inside the file: it shows")
        let attribute = Data(#"<x:xmpmeta xmlns:x="adobe:ns:meta/"><rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"><rdf:Description xmlns:x1scan="\#(XMPPacket.namespace)" x1scan:Lens=""/></rdf:RDF></x:xmpmeta>"#.utf8)
        #expect(XMPFields.blankFilmProperties(attribute) == ["Lens"], "a blank written as an attribute")
    }

    // MARK: End to end (user's tests of lot 2c, 2026-12-09)

    /// A 3F whose film fields are in its sidecar .xmp, reopened (no recipe of
    /// its own), exported as TIFF and DNG: every film field reaches both, and
    /// a camera make alone replaces the scanner in the header and in XMP.
    @Test func aThreeFsSidecarReachesItsTIFFAndDNGExports() async throws {
        let (first, _) = try await FlexColorRepriseTests.open(.never)
        let file = try #require(first.metadataFileURL)
        var film = FilmFields()
        film.brand = "FUJI"
        film.stock = "Fuji NHG II 800"
        film.exposureIndex = 150
        film.developer = "Agfa"
        film.pushPull = 1
        film.cameraMake = "Sony"
        film.lens = "Lens 50 mm"
        film.roll = "2"
        film.frame = "8"
        film.shotDate = "2026-12-09"
        let previous = ImageMetadata.read(file)
        var fields = previous
        fields.film = film
        #expect(ImageMetadata.save(fields, previous: previous, to: file, date: Self.date)
                == .sidecar(file.deletingPathExtension().appendingPathExtension("xmp")))

        // Reopened: the recipe has no film fields, only the sidecar does.
        let model = OpenImageTests.model()
        _ = await model.openImage(at: file)
        #expect(model.recipe.film == nil)
        model.exportSettings = ExportSettings(folder: try OpenImageTests.folder())
        let tiffURL = try await model.export().get()
        model.exportSettings.fileType = .dng
        let dngURL = try await model.export().get()
        for url in [tiffURL, dngURL] {
            let data = try Data(contentsOf: url)
            let packet = try #require(TIFFXMP.packet(in: data), "\(url.lastPathComponent)")
            let read = XMPFields.read(packet).film
            #expect(read.stock == "Fuji NHG II 800" && read.brand == "FUJI" && read.cameraMake == "Sony", "\(url.lastPathComponent)")
            #expect(try Self.value(packet, "hierarchicalSubject", Self.lr).first?.hasSuffix("|FUJI|Fuji NHG II 800") == true)
            let subject = try Self.value(packet, "subject", "http://purl.org/dc/elements/1.1/")
            #expect(subject.contains("FUJI") && subject.contains("Fuji NHG II 800"), "the levels in dc:subject, for Lightroom")
            #expect(XMPFields.read(packet).cleanKeywords.isEmpty, "not shown as the user's keywords")
            #expect(try Self.value(packet, "TransmissionReference", "http://ns.adobe.com/photoshop/1.0/") == ["2"])
            #expect(try Self.value(packet, "ISOSpeedRatings", Self.exif) == ["150"])
            #expect(try Self.value(packet, "DateTimeOriginal", Self.exif) == ["2026-12-09"])
            #expect(try Self.value(packet, "Lens", Self.aux) == ["Lens 50 mm"])
            #expect(try Self.value(packet, "Make", Self.tiff) == ["Sony"] && Self.value(packet, "Model", Self.tiff) == ["Sony"],
                    "a make alone: the model is the make (\(url.lastPathComponent))")
            #expect(try Self.value(packet, "ScannerMake", XMPPacket.namespace) == [DNGMetadata.make])
            // The file's own header, read by Lightroom and Photoshop before the XMP
            // (read directly: ImageIO does not decode a DNG this small).
            let header = try TIFFFile(data)
            #expect(header.ascii(271) == "Sony" && header.ascii(272) == "Sony", "\(url.lastPathComponent)")
        }
        let dng = try TIFFFile(Data(contentsOf: dngURL))
        #expect(dng.ascii(50_708) == DNGMetadata.uniqueCameraModel, "the DNG's colour matrix keeps the scanner's name")
    }

    @Test func theFilmKeywordGoesInDCSubjectBesideTheUsersKeywords() throws {
        var user = MetadataTemplate(id: "u", name: "")
        user.keywords = ["Studio", "Portrait"]
        let first = try XMPMerge.apply(user, to: nil, date: Self.date, keywordRoot: "Film")
        var film = FilmFields()
        film.brand = "BRANDCO"
        film.stock = "Colour 400"
        // A film alone: the user's keywords stay, the film's levels are added.
        let withFilm = try XMPMerge.apply(Self.template(film), to: first, date: Self.date, keywordRoot: "Film")
        #expect(try Self.value(withFilm, "subject", "http://purl.org/dc/elements/1.1/") == ["Studio", "Portrait", "Film", "BRANDCO", "Colour 400"])
        #expect(XMPFields.read(withFilm).cleanKeywords == ["Studio", "Portrait"])
        // Another film: the former levels leave, the user's keywords stay.
        film.stock = "Mono 100"
        let other = try XMPMerge.apply(Self.template(film), to: withFilm, date: Self.date, keywordRoot: "Film")
        #expect(try Self.value(other, "subject", "http://purl.org/dc/elements/1.1/") == ["Studio", "Portrait", "Film", "BRANDCO", "Mono 100"])
        // A new packet (a master's sidecar, a DNG export) writes them too.
        let dng = XMPPacket.master(MasterInfo(source: .virtual, resolution: 2_000, appVersion: "0.2", date: Self.date),
                                   template: Self.template(film))
        #expect(try Self.value(dng, "subject", "http://purl.org/dc/elements/1.1/").contains("Mono 100"))
    }

    @Test func aModelAloneReplacesTheScanner() throws {
        var film = FilmFields()
        film.cameraModel = "F3"
        #expect(film.fileMake == nil && film.fileModel == "F3")
        #expect(ExportService.deviceNames(film).make == nil && ExportService.deviceNames(film).model == "F3")
        var make = FilmFields()
        make.cameraMake = "Zeiß"
        #expect(ExportService.deviceNames(make).make == "Zeiss" || ExportService.deviceNames(make).make == DNGMetadata.asciiName("Zeiß"),
                "the TIFF names the camera as the DNG does")
        #expect(ExportService.deviceNames(nil).make == DNGMetadata.make)
        let packet = XMPPacket.export(software: "X1 Scan test", date: Self.date, template: Self.template(film),
                                      device: MasterInfo(source: .virtual, resolution: 2_000, appVersion: "0.2", date: Self.date))
        #expect(try Self.value(packet, "Make", Self.tiff).isEmpty && Self.value(packet, "Model", Self.tiff) == ["F3"])
    }

    @Test func aUsersOwnFilmKeywordIsNotTakenForTheFilmsLevels() throws {
        // "Film" and "FUJI" typed by the user, with film fields naming that brand
        // but no film keyword written by X1 Scan in the packet.
        var user = MetadataTemplate(id: "u", name: "")
        user.keywords = ["Film", "FUJI"]
        user.film.brand = "FUJI"
        user.film.stock = "Old stock"
        var packet = try XMPMerge.apply(user, to: nil, date: Self.date, keywordRoot: "Film")
        let text = Self.text(packet).replacingOccurrences(of: "<rdf:li>Film|FUJI|Old stock</rdf:li>", with: "<rdf:li>Elsewhere</rdf:li>")
        packet = Data(text.utf8)
        var other = FilmFields()
        other.brand = "BRANDCO"
        other.stock = "Mono 100"
        let changed = try XMPMerge.apply(Self.template(other), to: packet, date: Self.date, keywordRoot: "Film")
        let subject = try Self.value(changed, "subject", "http://purl.org/dc/elements/1.1/")
        #expect(subject.contains("FUJI") && subject.filter { $0 == "Film" }.count == 1 && subject.contains("Mono 100"),
                "the user's Film and FUJI stay when no matching film keyword was written")
        // Keywords emptied with a film: only the film's levels remain.
        var emptied = MetadataTemplate(id: "e", name: "")
        emptied.film = other
        let cleared = try XMPMerge.apply(emptied, to: changed, date: Self.date, clearing: [("dc", "subject")], keywordRoot: "Film")
        #expect(try Self.value(cleared, "subject", "http://purl.org/dc/elements/1.1/") == ["Film", "BRANDCO", "Mono 100"])
    }
}
