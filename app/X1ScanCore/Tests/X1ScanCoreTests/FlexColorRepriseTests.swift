// SPDX-License-Identifier: MIT
import CoreGraphics
import Foundation
import Testing
@testable import X1ScanCore
import X1Image

/// Lot 4, step B: FlexColor's settings taken into the recipe, its levels in
/// the conversion, the encoding gamma, the metadata. Synthetic settings only
/// (CLAUDE.md, rule 1).
@MainActor
@Suite(.serialized)
struct FlexColorRepriseTests {
    // MARK: Levels

    @Test func levelsBoundsAndExponents() {
        let levels = FlexColorLevels(shadow: [10, 10, 60, 120], highlight: [240, 180, 220, 240], gray: [128, 96, 128, 150])
        let red = levels.bounds(channel: 0)
        #expect(red.black == 10.0 / 255 && red.white == 180.0 / 255)
        #expect(levels.bounds(channel: 2).black == 120.0 / 255)
        // Gray 96: factor (254 − 96) / 127; 128: 1; 150: (384 − 150) / 256.
        #expect(abs(levels.exponent(channel: 0) - 2 * 127.0 / 158) < 1e-12)
        #expect(levels.exponent(channel: 1) == 2)
        #expect(abs(levels.exponent(channel: 2) - 2 * 256.0 / 234) < 1e-12)
    }

    @Test func levelsAreKeptInRange() {
        let odd = FlexColorLevels(shadow: [-5, 300, .nan], highlight: [255, 10], gray: [128])
        #expect(odd.shadow == [0, 255, 0, 0])
        #expect(odd.highlight == [255, 10, 255, 255])
        #expect(odd.gray == [128, 128, 128, 128])
        // A white under the black: one level above it.
        let crossed = odd.bounds(channel: 0)
        #expect(crossed.black == 254.0 / 255 && crossed.white == 1)
    }

    @Test func levelsFromSettings() throws {
        var settings = FlexColorSettings()
        #expect(FlexColorLevels(settings) == nil)
        settings.shadow = [768, 768, 1_536, 64]
        settings.highlight = [16_320, 16_320, 15_040, 16_320]
        let levels = try #require(FlexColorLevels(settings))
        #expect(levels.shadow == [12, 12, 24, 1])
        #expect(levels.highlight == [255, 255, 235, 255])
        #expect(levels.gray == [128, 128, 128, 128])
    }

    // MARK: Engine

    static func parameters(_ mode: ConversionParameters.Mode, _ levels: FlexColorLevels) -> ConversionParameters {
        var p = ConversionParameters(mode: mode)
        p.levelExponents = (0..<3).map { levels.exponent(channel: $0) }
        let bounds = (0..<3).map { levels.bounds(channel: $0) }
        p.low = bounds.map(\.black)
        p.high = bounds.map(\.white)
        return p
    }

    /// Neutral levels on a positive give the transmission back: (√T)² = T.
    @Test func neutralLevelsOnAPositiveAreTheIdentity() {
        let p = Self.parameters(.positive, FlexColorLevels(shadow: [0, 0, 0, 0], highlight: [255, 255, 255, 255]))
        for t in [0.0, 0.01, 0.25, 0.5, 0.9, 1.0] {
            let out = p.apply((t, t, t))
            #expect(abs(out.0 - t) < 1e-12 && abs(out.2 - t) < 1e-12, "T = \(t)")
        }
    }

    /// A negative: inverted in FlexColor's encoding, 1 − √T, then squared.
    @Test func aNegativeIsInvertedInTheEncodedValue() {
        let p = Self.parameters(.colorNegative, FlexColorLevels(shadow: [0, 0, 0, 0], highlight: [255, 255, 255, 255]))
        let t = 0.36
        let expected: Double = (1 - t.squareRoot()) * (1 - t.squareRoot())
        #expect(abs(p.apply((t, t, t)).1 - expected) < 1e-12)
        // A B&W negative uses the mean of the channels.
        let bw = Self.parameters(.blackAndWhiteNegative, FlexColorLevels(shadow: [0, 0, 0, 0], highlight: [255, 255, 255, 255]))
        let mean: Double = (0.16 + 0.36 + 0.56) / 3
        let grey: Double = (1 - mean.squareRoot()) * (1 - mean.squareRoot())
        let out = bw.apply((0.16, 0.36, 0.56))
        #expect(abs(out.0 - grey) < 1e-12 && abs(out.2 - grey) < 1e-12)
    }

    /// Black, white and grey of a channel, as FlexColor's histogram applies them.
    @Test func levelsStretchAndRaise() {
        let levels = FlexColorLevels(shadow: [12, 12, 12, 12], highlight: [243, 243, 243, 243], gray: [128, 108, 128, 128])
        let p = Self.parameters(.positive, levels)
        let t = 0.3
        let n: Double = (t.squareRoot() - 12.0 / 255) / (231.0 / 255)
        let factor = FlexColorSettings.midtoneFactor(gray: 108)
        let out = p.apply((t, t, t))
        #expect(abs(out.0 - pow(n, 2 / factor)) < 1e-12, "red: grey 108")
        #expect(abs(out.1 - n * n) < 1e-12, "green: grey 128")
        #expect(p.apply((0.001, 0.001, 0.001)).0 == 0, "under the black: clipped")
        #expect(p.apply((0.99, 0.99, 0.99)).1 == 1, "over the white: clipped")
    }

    /// With FlexColor's levels, neither the density window nor Density move them.
    @Test func noWindowNorDensityWithLevels() {
        let p = Self.parameters(.colorNegative, FlexColorLevels(shadow: [10, 10, 60, 120], highlight: [240, 180, 220, 240]))
        var tones = ToneSettings()
        tones.window = DensityWindow(low: 0.2, high: 1.5)
        tones.density = 0.3
        tones.midtones = 20
        let developed = p.developed(tones)
        #expect(developed.low == p.low && developed.high == p.high)
        #expect(developed.densityWindow == nil)
        #expect(developed.tones.midtoneExponent != 1, "the other tones still apply")
    }

    /// Auto's analysis gives FlexColor's levels instead of its own, and no base.
    @Test func analysisUsesTheLevels() {
        var settings = ConversionSettings(filmType: .colorNegative)
        settings.flexColorLevels = FlexColorLevels(shadow: [10, 10, 60, 120], highlight: [240, 180, 220, 240])
        let image = RenderEngineTests.noise(width: 64, height: 48)
        let p = ConversionAnalysis.parameters(for: image, settings: settings, frame: nil)
        #expect(p.usesFlexColorLevels)
        let low: [Double] = [10, 60, 120].map { (v: Double) -> Double in v / 255 }
        let high: [Double] = [180, 220, 240].map { (v: Double) -> Double in v / 255 }
        #expect(p.low == low)
        #expect(p.high == high)
        #expect(p.base == [1, 1, 1])
        #expect(p.histograms?.range == 0...1)
        // Off: Auto again.
        settings.flexColorLevels?.enabled = false
        let auto = ConversionAnalysis.parameters(for: image, settings: settings, frame: nil)
        #expect(!auto.usesFlexColorLevels && auto.base != [1, 1, 1])
    }

    @Test(.enabled(if: RenderEngine.shared != nil, "no Metal device"))
    func gpuMatchesTheCPUWithLevels() throws {
        let engine = try #require(RenderEngine.shared)
        let image = RenderEngineTests.noise(width: 257, height: 131)
        let levels = FlexColorLevels(shadow: [10, 10, 60, 120], highlight: [240, 180, 220, 240], gray: [128, 96, 90, 142])
        var tones = ToneSettings()
        tones.midtones = 18
        tones.contrast = 20
        for mode in [ConversionParameters.Mode.positive, .colorNegative, .blackAndWhiteNegative] {
            for developed in [Self.parameters(mode, levels), Self.parameters(mode, levels).developed(tones)] {
                let gpu = try #require(engine.convert(image.samples, parameters: developed))
                let cpu = ConversionCPU.render(image, parameters: developed).samples
                var worst = 0
                for (a, b) in zip(gpu, cpu) { worst = max(worst, abs(Int(a) - Int(b))) }
                #expect(worst <= 2, "\(mode): \(worst) steps")
            }
        }
    }

    // MARK: Reprise

    static func settings(rotation: Int = 270, crop: [Double] = [0, 0, 40.64, 30.48], gray: [Int] = [112, 120, 126, 117],
                         gamma: Double = FlexColorSettingsTests.gamma112) -> FlexColorSettings {
        var version = FlexColorSettingsTests.version(name: "a version", gamma: gamma, gray: gray, crop: crop, rotation: rotation)
        var correction = version["ImageCorrection"] as? [String: Any] ?? [:]
        correction["Contrast"] = 10
        correction["ColorCorr"] = [0, 0, 0, 0, 0, 0, 15, -40] + [Int](repeating: 0, count: 28)
        correction["ApplyCC"] = true
        version["ImageCorrection"] = correction
        return FlexColorSettings(version)
    }

    @Test func repriseTakesWhatHasAnEquivalent() throws {
        // 40.64 × 30.48 cm at 300 ppi: the whole of a 4 800 × 3 600 px 3F; turned 270°.
        let reprise = FlexColorReprise(Self.settings(), version: 2, width: 4_800, height: 3_600)
        #expect(reprise.filmType == .colorNegative)
        #expect(reprise.orientation == Orientation(quarterTurns: 3, mirrored: false))
        #expect(reprise.cropFrame == nil, "the whole image: no crop")
        #expect(reprise.levels?.gray == [112, 120, 126, 117])
        let midtones = try #require(reprise.midtones)
        #expect(abs(midtones - 100 * log2(142.0 / 127)) < 1e-9)
        #expect(reprise.saturation == 15)
        #expect(reprise.heritage.origin == .file && reprise.heritage.version == 2 && reprise.heritage.name == "a version")
        let noted = reprise.heritage.notApplied.map(\.setting)
        #expect(noted.contains(.colorCorrection) && noted.contains(.contrast) && noted.contains(.brightness))
        #expect(noted.contains(.sharpening) && noted.contains(.neutralize))
        #expect(!noted.contains(.curves), "a straight curve is no curve")
        #expect(reprise.heritage.notApplied.first { $0.setting == .contrast }?.value == "10")
        #expect(reprise.taken == [.filmType, .orientation, .levels, .midtones, .saturation])
    }

    /// The crop, in the unturned 3F, lands in the turned image as the recipe keeps it.
    @Test func cropIsTurnedWithTheImage() throws {
        // 1 cm at 254 ppi is 100 px: the left half of a 200 × 100 image, turned 90° clockwise: the top half.
        let settings = Self.settings(rotation: 90, crop: [0, 0, 1, 1])
        var ppi = settings
        ppi.resolution = 254
        let reprise = FlexColorReprise(ppi, width: 200, height: 100)
        let frame = try #require(reprise.cropFrame)
        #expect(abs(frame.minX) < 1e-12 && abs(frame.width - 1) < 1e-12)
        #expect(abs(frame.minY) < 1e-12 && abs(frame.height - 0.5) < 1e-12)
    }

    /// Levels are read on the film type's encoding: none, and none listed, without it.
    @Test func noLevelsWithoutAFilmType() {
        var settings = Self.settings()
        settings.filmType = 7
        let reprise = FlexColorReprise(settings, width: 100, height: 100)
        #expect(reprise.filmType == nil && reprise.levels == nil)
        #expect(!reprise.taken.contains(.levels))
        #expect(reprise.applied(to: Recipe()).conversion == nil)
    }

    @Test func histogramOffTakesNoLevels() {
        var settings = Self.settings()
        settings.applyHistogram = false
        let reprise = FlexColorReprise(settings, width: 100, height: 100)
        #expect(reprise.levels == nil && reprise.midtones == nil)
        #expect(reprise.heritage.notApplied.first?.setting == .levelsOff)
    }

    @Test func aPresetIgnoresTheGeometry() {
        let reprise = FlexColorReprise(Self.settings(), origin: .preset, name: "Film 06-231", width: 100, height: 100)
        #expect(reprise.orientation == nil && reprise.cropFrame == nil)
        #expect(reprise.heritage.origin == .preset && reprise.heritage.name == "Film 06-231")
    }

    @Test func appliedFillsTheRecipeAndKeepsTheRest() throws {
        var recipe = Recipe()
        recipe.sourceGamma = 2
        var tones = ToneSettings()
        tones.exposure = 0.5
        recipe.tones = tones
        var metadata = MetadataTemplate(id: "x", name: "x")
        metadata.creator = "A. Photographer"
        metadata.caption = "A caption"
        let reprise = FlexColorReprise(Self.settings(), version: 0, width: 4_800, height: 3_600, metadata: metadata)
        let out = reprise.applied(to: recipe)
        #expect(out.sourceGamma == 2)
        #expect(out.conversion?.filmType == .colorNegative && out.conversion?.enabled == true)
        #expect(out.conversion?.flexColorLevels == reprise.levels)
        #expect(out.orientation.quarterTurns == 3)
        #expect(out.tones?.exposure == 0.5, "kept")
        #expect(out.tones?.midtones == reprise.midtones)
        #expect(out.color?.saturation == 15)
        #expect(out.flexColor?.creator == "A. Photographer" && out.flexColor?.copyright == nil)
        #expect(out.flexColor?.metadata?.caption == "A caption")
        // The recipe written and read back (version 5).
        let data = try out.jsonData()
        #expect(String(decoding: data, as: UTF8.self).contains(#""version" : 6"#))
        #expect(try Recipe.decode(from: data) == out)
    }

    // MARK: Gamma and metadata

    static func threeF(_ root: [String: Any], values: [UInt16] = [0, 16_384, 32_768, 65_535]) throws -> Data {
        let xml = try PropertyListSerialization.data(fromPropertyList: root, format: .xml, options: 0)
        return FlexColorGammaTests.threeF(width: values.count, height: 1, values: values,
                                          settings: String(decoding: xml, as: UTF8.self))
    }

    /// The current version's Gamma ÷ its factor: 2.0, not 2.24 (lot 3b read the whole Gamma, or the first version's).
    @Test func encodingGammaOfTheCurrentVersion() throws {
        let root: [String: Any] = ["CurrentIx": 1, "ImageSettings": [
            FlexColorSettingsTests.version(gamma: 1.8),
            FlexColorSettingsTests.version(gamma: FlexColorSettingsTests.gamma112, gray: [112, 128, 128, 128])]]
        let file = try TIFFFile(Self.threeF(root))
        let block = FlexColorSettingsBlock.read(file)
        let gamma = try #require(FlexColorGamma.encodingGamma(in: file, settings: block))
        #expect(gamma == 2)
        // Without a block: lot 3b's reading.
        let old = try TIFFFile(FlexColorGammaTests.threeF(width: 1, height: 1, values: [0],
                                                          settings: FlexColorGammaTests.plist("<real>2.2</real>")))
        #expect(FlexColorGamma.encodingGamma(in: old, settings: nil) == 2.2)
    }

    @Test func metadataFromTheSidecarFirst() throws {
        let folder = try OpenImageTests.folder()
        let sidecar = folder.appending(path: "file.xmp")
        let iptc = IPTCRecords(byline: "From IPTC", copyright: "IPTC rights", caption: "IPTC caption")
        #expect(OpenedImage.flexColorMetadata(sidecar: sidecar, iptc: iptc)?.creator == "From IPTC")
        let packet = """
        <x:xmpmeta xmlns:x="adobe:ns:meta/"><rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
        <rdf:Description xmlns:dc="http://purl.org/dc/elements/1.1/">
        <dc:creator><rdf:Seq><rdf:li>From XMP</rdf:li></rdf:Seq></dc:creator>
        </rdf:Description></rdf:RDF></x:xmpmeta>
        """
        try Data(packet.utf8).write(to: sidecar)
        let fields = try #require(OpenedImage.flexColorMetadata(sidecar: sidecar, iptc: iptc))
        #expect(fields.creator == "From XMP")
        #expect(fields.caption.isEmpty, "the sidecar wins whole, as the user last edited it")
        #expect(OpenedImage.flexColorMetadata(sidecar: folder.appending(path: "none.xmp"), iptc: nil) == nil)
    }

    // MARK: Opening

    static func open(_ setting: FlexColorRepriseSetting) async throws -> (AppModel, UndoManager) {
        let folder = try OpenImageTests.folder()
        let url = folder.appending(path: "old 001.fff")
        let root: [String: Any] = ["CurrentIx": 0, "ImageSettings": [
            FlexColorSettingsTests.version(gamma: FlexColorSettingsTests.gamma112, gray: [112, 120, 126, 117], rotation: 180)]]
        try Self.threeF(root, values: (0..<64).map { UInt16($0 * 1_000) }).write(to: url)
        let model = OpenImageTests.model()
        let undo = UndoManager()
        undo.groupsByEvent = false
        model.undoManager = undo
        model.settings.flexColorReprise = setting
        undo.beginUndoGrouping()
        _ = await model.openImage(at: url)
        undo.endUndoGrouping()
        return (model, undo)
    }

    @Test func askThenTakeThenUndo() async throws {
        let (model, undo) = try await Self.open(.ask)
        #expect(model.openedImage?.sourceGamma == 2, "encoding 2, not 2.24")
        #expect(model.pendingFlexColorReprise != nil)
        #expect(model.recipe.flexColor == nil, "nothing taken before the answer")
        undo.beginUndoGrouping()
        model.acceptFlexColorReprise()
        undo.endUndoGrouping()
        #expect(model.pendingFlexColorReprise == nil)
        #expect(model.recipe.conversion?.filmType == .colorNegative)
        #expect(model.recipe.orientation.quarterTurns == 2)
        #expect(model.usesFlexColorLevels)
        #expect(model.recipe.flexColor?.origin == .file)
        undo.undo()
        #expect(model.recipe.flexColor == nil && model.recipe.conversion == nil)
        #expect(model.recipe.orientation.quarterTurns == 0)
    }

    @Test func alwaysTakesAndNeverLeaves() async throws {
        let (always, _) = try await Self.open(.always)
        #expect(always.pendingFlexColorReprise == nil && always.recipe.flexColor != nil)
        let (never, _) = try await Self.open(.never)
        #expect(never.pendingFlexColorReprise == nil && never.recipe.flexColor == nil)
        let (ask, _) = try await Self.open(.ask)
        ask.declineFlexColorReprise()
        #expect(ask.pendingFlexColorReprise == nil && ask.recipe.flexColor == nil)
    }

    @Test func levelsSwitchAndReset() async throws {
        let (model, undo) = try await Self.open(.always)
        undo.beginUndoGrouping()
        model.setFlexColorLevelsEnabled(false)
        undo.endUndoGrouping()
        #expect(!model.usesFlexColorLevels && model.flexColorLevels?.enabled == false)
        undo.beginUndoGrouping()
        model.setFlexColorLevelsEnabled(true)
        undo.endUndoGrouping()
        #expect(model.usesFlexColorLevels)
        undo.beginUndoGrouping()
        model.resetFlexColorLevels(actionName: "Reset")
        undo.endUndoGrouping()
        #expect(model.flexColorLevels == nil && model.recipe.flexColor != nil)
        undo.undo()
        #expect(model.flexColorLevels != nil)
    }

    /// The metadata taken go over the default template at export.
    @Test func exportTemplateTakesTheMetadata() async throws {
        let (model, _) = try await Self.open(.never)
        var heritage = FlexColorHeritage(origin: .file)
        heritage.creator = "A. Photographer"
        var recipe = model.recipe
        recipe.flexColor = heritage
        model.undoManager = nil
        model.setRecipeUndoably(recipe, actionName: nil)
        #expect(model.exportBaseTemplate?.creator == "A. Photographer")
    }
}
