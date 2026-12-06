// SPDX-License-Identifier: MIT
import CoreGraphics
import Foundation
import Testing
@testable import X1ScanCore
import X1Image

/// Lot 4, step A: FlexColor's settings (tag 50457, presets) and the IPTC
/// fields of a 3F, read only. Every property list here is synthetic, built
/// from dictionaries of our own (CLAUDE.md, rule 1): no FlexColor file, no
/// excerpt of one.
@MainActor
struct FlexColorSettingsTests {
    /// One synthetic version: the keys the reader knows, with plain values.
    /// Gamma for a master Gray of 112 as FlexColor stores it: 2 × 142/127, a float32.
    static let gamma112 = Double(Float(2.0 * 142 / 127))

    static func version(name: String = "test", gamma: Double = 2, gray: [Int] = [128, 128, 128, 128],
                        crop: [Double] = [0, 0, 0, 0], rotation: Int = 0, resolution: Int = 300) -> [String: Any] {
        let correction: [String: Any] = [
            "FilmType": 1, "Mode": 0, "Gamma": gamma,
            "Shadow": [320, 320, 3_200, 6_400], "Highlight": [15_040, 10_240, 12_800, 15_040], "Gray": gray,
            "Contrast": 0, "Brightness": -20, "Lightness": 0, "Saturation": 15, "EnhancedShadow": false,
            "AutoShadow": 0, "AutoHighlight": 0, "RemoveCastShadow": true, "RemoveCastHighlight": true,
            "ColorCorr": [Int](repeating: 0, count: 36), "ApplyCurves": false, "ApplyHistogram": true,
            "Gradations": [["Points": [["X": 0, "Y": 0, "DY": 1], ["X": 255, "Y": 255, "DY": 1]]]],
            "USMAmount": 100, "USMRadius": 10, "USMNoiseLimit": 0, "USMDarkLimit": 10,
            "RGBProfile": ["Name": "Some RGB"], "CMYKProfile": false,
        ]
        let description: [String: Any] = [
            "CropLeft": crop[0], "CropTop": crop[1], "CropRight": crop[2], "CropBottom": crop[3],
            "Rotation": rotation, "Mirror": false, "Resolution": resolution, "Zoom": 100.0,
        ]
        return ["Name": name, "ImageCorrection": correction, "ImageDescription": description]
    }

    /// A 3F's tag value: a length on 4 bytes, then the XML property list.
    static func tagValue(_ root: [String: Any]) throws -> Data {
        let xml = try PropertyListSerialization.data(fromPropertyList: root, format: .xml, options: 0)
        var out = Data([0, 0, UInt8((xml.count >> 8) & 0xFF), UInt8(xml.count & 0xFF)])
        out.append(xml)
        return out
    }

    // MARK: Versions

    @Test func theCurrentVersionIsTheOneCurrentIxNames() throws {
        let root: [String: Any] = ["CurrentIx": 1,
                                   "ImageSettings": [Self.version(name: "first"), Self.version(name: "second", gamma: 2.2)]]
        let block = try #require(FlexColorSettingsBlock.read(tagValue: try Self.tagValue(root)))
        #expect(block.versions.count == 2)
        #expect(block.currentIndex == 1)
        #expect(block.current?.name == "second")
        #expect(block.current?.gamma == 2.2)
    }

    @Test func anIndexOutsideTheVersionsIsIgnored() throws {
        let two: [String: Any] = ["CurrentIx": 5, "ImageSettings": [Self.version(), Self.version()]]
        let block = try #require(FlexColorSettingsBlock.read(tagValue: try Self.tagValue(two)))
        #expect(block.currentIndex == nil)
        #expect(block.current == nil, "two versions and no valid index: none is chosen")
        let one: [String: Any] = ["ImageSettings": [Self.version(name: "only")]]
        let single = try #require(FlexColorSettingsBlock.read(tagValue: try Self.tagValue(one)))
        #expect(single.current?.name == "only")
    }

    /// A preset file holds one `ImageSetting`.
    @Test func aPresetHoldsOneVersion() throws {
        let root: [String: Any] = ["ImageSetting": Self.version(name: "")]
        let xml = try PropertyListSerialization.data(fromPropertyList: root, format: .xml, options: 0)
        let block = try #require(FlexColorSettingsBlock.read(tagValue: xml))
        #expect(block.versions.count == 1)
        #expect(block.current?.film == .colorNegative)
    }

    @Test func notAPropertyListReadsAsNothing() throws {
        #expect(FlexColorSettingsBlock.read(tagValue: Data("<plist>broken".utf8)) == nil)
        #expect(FlexColorSettingsBlock.read(tagValue: Data()) == nil)
        let other: [String: Any] = ["Something": 1]
        #expect(FlexColorSettingsBlock.read(tagValue: try Self.tagValue(other)) == nil)
    }

    /// Through a 3F: the tag found in the TIFF.
    @Test func readsTheTagOfA3F() throws {
        let root: [String: Any] = ["CurrentIx": 0, "ImageSettings": [Self.version(name: "in a file")]]
        let xml = try PropertyListSerialization.data(fromPropertyList: root, format: .xml, options: 0)
        let data = FlexColorGammaTests.threeF(width: 2, height: 1, values: [0, 0], settings: String(decoding: xml, as: UTF8.self))
        let file = try TIFFFile(data)
        #expect(FlexColorSettingsBlock.read(file)?.current?.name == "in a file")
        let none = try TIFFFile(FlexColorGammaTests.threeF(width: 2, height: 1, values: [0, 0], settings: nil))
        #expect(FlexColorSettingsBlock.read(none) == nil)
    }

    // MARK: Typed values

    @Test func valuesAreTyped() throws {
        let settings = FlexColorSettings(Self.version())
        #expect(settings.shadow == [320, 320, 3_200, 6_400])
        #expect(settings.highlight == [15_040, 10_240, 12_800, 15_040])
        #expect(settings.brightness == -20)
        #expect(settings.saturation == 15)
        #expect(settings.enhancedShadow == false)
        #expect(settings.removeCastShadow == true)
        #expect(settings.colorCorrection?.count == 36)
        #expect(settings.applyCurves == false)
        #expect(settings.curves == [[.init(x: 0, y: 0), .init(x: 255, y: 255)]])
        #expect(settings.sharpeningAmount == 100)
        #expect(settings.rgbProfile == "Some RGB")
        #expect(settings.resolution == 300)
        #expect(settings.mirror == false)
    }

    /// A key of another type, or an array of the wrong length, reads as nil.
    @Test func wrongTypesReadAsNil() {
        let correction: [String: Any] = ["FilmType": true, "Gamma": "2", "Shadow": [1, 2, 3], "Gray": [1, 2, 3, "x"],
                                         "EnhancedShadow": 1, "Saturation": 1.5, "RGBProfile": false]
        let settings = FlexColorSettings(["ImageCorrection": correction])
        #expect(settings.filmType == nil, "a boolean is not an integer")
        #expect(settings.gamma == nil)
        #expect(settings.shadow == nil)
        #expect(settings.gray == nil)
        #expect(settings.enhancedShadow == nil, "an integer is not a boolean")
        #expect(settings.saturation == nil, "a fraction is not an integer")
        #expect(settings.rgbProfile == nil)
        #expect(settings.cropLeft == nil)
    }

    // MARK: Units

    @Test func levelsAreSixtyFourthsOfAn8BitLevel() {
        #expect(FlexColorSettings.level(16_320) == 255)
        #expect(FlexColorSettings.level(256) == 4)
        #expect(FlexColorSettings.level(15_040) == 235)
        #expect(FlexColorSettings.level(0) == 0)
        #expect(FlexColorSettings.level(783) == 783.0 / 64)
    }

    /// The relation found in the user's archive (docs/format-3f.md): Gamma
    /// is 2 × the master Gray's factor, stored as a float32. Synthetic greys.
    @Test func midtoneFactorFromGray() {
        let pairs: [(gray: Int, gamma: Double)] = [(112, Double(Float(2.0 * 142 / 127))), (117, Double(Float(2.0 * 137 / 127))),
                                                   (124, Double(Float(2.0 * 130 / 127))), (140, Double(Float(2.0 * 244 / 256)))]
        for pair in pairs {
            let factor: Double = FlexColorSettings.midtoneFactor(gray: pair.gray)
            #expect(abs(2 * factor - pair.gamma) < 1e-6, "Gray \(pair.gray)")
        }
        #expect(FlexColorSettings.midtoneFactor(gray: 128) == 1)
        #expect(FlexColorSettings.midtoneFactor(gray: 127) == 1)
        #expect(FlexColorSettings.midtoneFactor(gray: 0) == 2)
        #expect(FlexColorSettings.midtoneFactor(gray: 999) == FlexColorSettings.midtoneFactor(gray: 255))
    }

    @Test func encodingGammaIsGammaOverTheFactor() {
        let shifted = FlexColorSettings(Self.version(gamma: Self.gamma112, gray: [112, 120, 126, 117]))
        #expect(abs((shifted.encodingGamma ?? 0) - 2) < 1e-6)
        #expect(shifted.encodingGamma == 2, "rounded to 4 decimals: the float32's 2.0000001 is 2")
        #expect(abs(shifted.midtoneFactor - 142.0 / 127) < 1e-12)
        let neutral = FlexColorSettings(Self.version(gamma: 2))
        #expect(neutral.encodingGamma == 2)
        #expect(neutral.midtoneFactor == 1)
        // Without a master Gray, the whole Gamma is the encoding (lot 3b's behaviour).
        var noGray = FlexColorSettings(Self.version(gamma: 1.8))
        noGray.gray = nil
        #expect(noGray.encodingGamma == 1.8)
        noGray.gamma = nil
        #expect(noGray.encodingGamma == nil)
    }

    @Test func midtonesSettingIsALogarithm() {
        #expect(FlexColorSettings.midtonesSetting(factor: 1) == 0)
        #expect(FlexColorSettings.midtonesSetting(factor: 2) == 100)
        #expect(FlexColorSettings.midtonesSetting(factor: 0.5) == -100)
        let shifted: Double = FlexColorSettings.midtonesSetting(factor: 142.0 / 127)
        #expect(abs(shifted - 16.10) < 0.01)
        #expect(FlexColorSettings.midtonesSetting(factor: 8) == 100, "clamped")
        #expect(FlexColorSettings.midtonesSetting(factor: 0) == 0)
        #expect(FlexColorSettings.midtonesSetting(factor: .nan) == 0)
    }

    /// Centimetres at the output resolution (docs/format-3f.md): 40.64 cm
    /// (16 in) at 300 ppi is 4 800 px. Synthetic values.
    @Test func cropCentimetresToPixels() {
        let width: Double = FlexColorSettings.pixels(centimetres: 40.64, resolution: 300)
        let height: Double = FlexColorSettings.pixels(centimetres: 33.02, resolution: 300)
        #expect(abs(width - 4_800) < 1e-9)
        #expect(height.rounded() == 3_900)
    }

    @Test func cropIsNormalisedInTheUnturnedImage() throws {
        let settings = FlexColorSettings(Self.version(crop: [0, 12.345, 40.64, 45.365]))
        let rect = try #require(settings.normalizedCrop(imageWidth: 4_800, imageHeight: 9_000))
        // On whole pixels: 12.345 cm at 300 ppi is 1 458.07 px.
        #expect(rect.minX == 0)
        #expect(rect.maxX == 1)
        #expect(abs(rect.minY * 9_000 - 1_458) < 1e-6)
        #expect(abs(rect.height * 9_000 - 3_900) < 1e-6)
    }

    @Test func noCropWhenRightAndBottomAreZeroOrTheWholeImage() {
        let none = FlexColorSettings(Self.version(crop: [0, 0, 0, 0]))
        #expect(none.normalizedCrop(imageWidth: 100, imageHeight: 100) == nil)
        // 100 px at 254 ppi is 1 cm: a crop of the whole image is no crop.
        let whole = FlexColorSettings(Self.version(crop: [0, 0, 1, 1], resolution: 254))
        #expect(whole.normalizedCrop(imageWidth: 100, imageHeight: 100) == nil)
        let beyond = FlexColorSettings(Self.version(crop: [-1, -1, 5, 5], resolution: 254))
        #expect(beyond.normalizedCrop(imageWidth: 100, imageHeight: 100) == nil, "clamped to the whole image")
        let half = FlexColorSettings(Self.version(crop: [0.5, 0, 1, 1], resolution: 254))
        #expect(half.normalizedCrop(imageWidth: 100, imageHeight: 100) == CGRect(x: 0.5, y: 0, width: 0.5, height: 1))
        let noResolution = FlexColorSettings(Self.version(crop: [0.5, 0, 1, 1], resolution: 0))
        #expect(noResolution.normalizedCrop(imageWidth: 100, imageHeight: 100) == nil)
    }

    @Test func rotationInQuarterTurns() {
        let turns: [(degrees: Int, quarters: Int?)] = [(0, 0), (90, 1), (180, 2), (270, 3), (360, 0), (-90, 3), (45, nil)]
        for turn in turns {
            #expect(FlexColorSettings(Self.version(rotation: turn.degrees)).quarterTurnsClockwise == turn.quarters, "\(turn.degrees)°")
        }
    }

    @Test func filmTypes() {
        var settings = FlexColorSettings()
        let types: [(stored: Int?, film: FilmType?)] = [(0, .positive), (1, .colorNegative), (2, .blackAndWhiteNegative),
                                                        (3, nil), (nil, nil)]
        for type in types {
            settings.filmType = type.stored
            #expect(settings.film == type.film)
        }
    }
}

/// The IPTC fields of a 3F (Signature, Copyright, Caption).
struct IPTCRecordsTests {
    static func dataset(_ record: UInt8, _ number: UInt8, _ value: [UInt8]) -> [UInt8] {
        [0x1C, record, number, UInt8(value.count >> 8), UInt8(value.count & 0xFF)] + value
    }

    @Test func readsSignatureCopyrightAndCaption() {
        var bytes: [UInt8] = Self.dataset(2, 0, [0, 2])
        bytes += Self.dataset(2, 116, [])
        bytes += Self.dataset(2, 80, Array("A. Photographer".utf8))
        bytes += Self.dataset(2, 120, Array("  A caption \n".utf8))
        bytes += Self.dataset(2, 55, Array("20260101".utf8))
        bytes += [0, 0, 0]  // padding
        let records = IPTCRecords.read(Data(bytes))
        #expect(records.byline == "A. Photographer")
        #expect(records.copyright == nil, "empty")
        #expect(records.caption == "A caption")
    }

    @Test func macRomanUnlessUTF8() {
        // "é" is 0x8E in Mac OS Roman, not valid UTF-8 alone.
        let roman = IPTCRecords.read(Data(Self.dataset(2, 120, [0x43, 0x61, 0x66, 0x8E])))
        #expect(roman.caption == "Café")
        let utf8 = IPTCRecords.read(Data(Self.dataset(1, 90, [0x1B, 0x25, 0x47]) + Self.dataset(2, 120, Array("Café".utf8))))
        #expect(utf8.caption == "Café")
    }

    @Test func aTruncatedDatasetStopsTheRead() {
        let bytes: [UInt8] = Self.dataset(2, 80, Array("Name".utf8)) + [0x1C, 2, 120, 0, 50, 0x41]
        let records = IPTCRecords.read(Data(bytes))
        #expect(records.byline == "Name")
        #expect(records.caption == nil)
        #expect(IPTCRecords.read(Data()).isEmpty)
    }
}
