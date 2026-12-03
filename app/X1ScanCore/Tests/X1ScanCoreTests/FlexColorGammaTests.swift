// SPDX-License-Identifier: MIT
import Foundation
import Testing
@testable import X1ScanCore
import X1Image

/// Lot 3b, step B3: the gamma a 3F declares is read and undone at opening.
/// The files are synthetic: a big-endian RGB 16-bit TIFF with a settings
/// tag holding a small property list of our own (no FlexColor material).
@MainActor
struct FlexColorGammaTests {
    /// A synthetic 3F: `values` (one per pixel, the same in R, G, B), and the
    /// settings tag when `settings` is given.
    static func threeF(width: Int, height: Int, values: [UInt16], settings: String?) -> Data {
        var out = Data()
        func u16(_ v: Int) { out.append(UInt8((v >> 8) & 0xFF)); out.append(UInt8(v & 0xFF)) }
        func u32(_ v: Int) { u16((v >> 16) & 0xFFFF); u16(v & 0xFFFF) }
        let settingsBytes = settings.map { [UInt8](repeating: 0, count: 4) + Array($0.utf8) } ?? []
        let pixelBytes = width * height * 6
        // Layout: header (8), settings, bits per sample (6), pixels, IFD.
        let settingsOffset = 8
        let bitsOffset = settingsOffset + settingsBytes.count
        let pixelOffset = bitsOffset + 6
        let ifdOffset = pixelOffset + pixelBytes
        out.append(contentsOf: [0x4D, 0x4D])
        u16(42)
        u32(ifdOffset)
        out.append(contentsOf: settingsBytes)
        u16(16); u16(16); u16(16)
        for value in values { u16(Int(value)); u16(Int(value)); u16(Int(value)) }
        var entries: [(tag: Int, type: Int, count: Int, value: Int)] = [
            (256, 4, 1, width), (257, 4, 1, height), (258, 3, 3, bitsOffset), (259, 3, 1, 1), (262, 3, 1, 2),
            (273, 4, 1, pixelOffset), (277, 3, 1, 3), (278, 4, 1, height), (279, 4, 1, pixelBytes),
        ]
        if !settingsBytes.isEmpty { entries.append((Int(FlexColorGamma.settingsTag), 1, settingsBytes.count, settingsOffset)) }
        u16(entries.count)
        for e in entries {
            u16(e.tag); u16(e.type); u32(e.count)
            if e.type == 3 && e.count == 1 { u16(e.value); u16(0) } else { u32(e.value) }
        }
        u32(0)
        return out
    }

    static func plist(_ gamma: String) -> String {
        """
        <?xml version="1.0" encoding="UTF-8"?>
        <plist version="1.0"><dict><key>Other</key><real>7</real><key>Gamma</key>\(gamma)</dict></plist>
        """
    }

    @Test func readsTheDeclaredGamma() throws {
        let file = try TIFFFile(Self.threeF(width: 2, height: 1, values: [0, 0], settings: Self.plist("<real>2</real>")))
        #expect(FlexColorGamma.gamma(in: file) == 2)
        let integer = try TIFFFile(Self.threeF(width: 2, height: 1, values: [0, 0], settings: Self.plist("<integer>2</integer>")))
        #expect(FlexColorGamma.gamma(in: integer) == 2)
        let fraction = try TIFFFile(Self.threeF(width: 2, height: 1, values: [0, 0], settings: Self.plist(" <real>1.8</real>")))
        #expect(FlexColorGamma.gamma(in: fraction) == 1.8)
    }

    /// Without the setting, or with a value out of range or not a number, the file is linear.
    @Test func noGammaMeansLinear() throws {
        let none = try TIFFFile(Self.threeF(width: 2, height: 1, values: [0, 0], settings: nil))
        #expect(FlexColorGamma.gamma(in: none) == nil)
        for value in ["<real>0.4</real>", "<real>9</real>", "<string>2</string>", "<real>two</real>"] {
            let file = try TIFFFile(Self.threeF(width: 2, height: 1, values: [0, 0], settings: Self.plist(value)))
            #expect(FlexColorGamma.gamma(in: file) == nil, "\(value)")
        }
    }

    @Test func linearizationIsAPower() {
        let out = FlexColorGamma.linearized([0, 32_768, 65_535, 13_107], gamma: 2)
        #expect(out[0] == 0 && out[2] == 65_535)
        #expect(abs(Int(out[1]) - 16_384) <= 1, "0.5² = 0.25")
        #expect(abs(Int(out[3]) - 2_621) <= 1, "0.2² = 0.04")
        #expect(FlexColorGamma.linearized([123], gamma: 1) == [123])
    }

    /// Opening: the pixels linearised, the gamma in the opened image and the recipe.
    @Test func openingUndoesTheGammaAndRecordsIt() async throws {
        let folder = try OpenImageTests.folder()
        let encoded = folder.appending(path: "encoded 001.fff")
        try Self.threeF(width: 4, height: 2, values: [0, 16_384, 32_768, 65_535, 0, 16_384, 32_768, 65_535],
                        settings: Self.plist("<real>2</real>")).write(to: encoded)
        let opened = try OpenedImage.read(encoded)
        #expect(opened.sourceGamma == 2 && opened.recipe.sourceGamma == 2)
        let g = opened.image.corrected
        let middle: Int = Int(g[2 * 3 + 1]), quarter: Int = Int(g[3])
        #expect(abs(middle - 16_384) <= 1)
        #expect(g[3 * 3] == 65_535)
        #expect(abs(quarter - 4_096) <= 1)
        // Without the setting: as stored.
        let linear = folder.appending(path: "linear 001.fff")
        try Self.threeF(width: 2, height: 1, values: [16_384, 32_768], settings: nil).write(to: linear)
        let plain = try OpenedImage.read(linear)
        #expect(plain.sourceGamma == nil && plain.recipe.sourceGamma == nil && plain.image.corrected[3] == 32_768)
        // The model's recipe carries it, and so does an export's.
        let model = OpenImageTests.model()
        model.exportSettings.folder = folder
        _ = await model.openImage(at: encoded)
        #expect(model.recipe.sourceGamma == 2 && model.openedImage?.sourceGamma == 2)
        guard case .success(let exported) = await model.export() else { Issue.record("export failed"); return }
        let recipe = try Recipe.decode(from: Data(contentsOf: Recipe.fileURL(forImage: exported)))
        #expect(recipe.sourceGamma == 2)
        // The reduced copy shown first is linearised too.
        let tall = folder.appending(path: "tall 001.fff")
        let values: [UInt16] = (0..<(2 * 3_100)).map { _ in 32_768 }
        try Self.threeF(width: 2, height: 3_100, values: values, settings: Self.plist("<real>2</real>")).write(to: tall)
        let reduced = try #require(OpenedImage.readReduced(tall))
        #expect(abs(Int(reduced.image.samples[0]) - 16_384) <= 1)
    }

    /// A recipe's gamma out of range is dropped, not fatal.
    @Test func recipeGammaIsChecked() throws {
        let bad = try Recipe.decode(from: Data(#"{"version":4,"sourceGamma":12}"#.utf8))
        #expect(bad.sourceGamma == nil)
        let good = try Recipe.decode(from: Data(#"{"version":4,"sourceGamma":2}"#.utf8))
        #expect(good.sourceGamma == 2)
    }
}
