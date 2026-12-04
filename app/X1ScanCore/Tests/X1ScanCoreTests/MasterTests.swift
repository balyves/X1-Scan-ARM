// SPDX-License-Identifier: MIT
import CryptoKit
import Foundation
import ImageIO
import Testing
@testable import X1ScanCore
import X1Image

/// Lot 2, step A: the master DNG, written once, never overwritten, locked,
/// its SHA-256 in the recipe (docs/decisions.md, "Master DNG").
struct MasterTests {
    static let image: RGB16Image = {
        let width = 40, height = 30
        let samples: [UInt16] = (0..<(width * height * 3)).map { (index: Int) -> UInt16 in
            UInt16(truncatingIfNeeded: index * 37 + 1_000)
        }
        return RGB16Image(width: width, height: height, samples: samples)
    }()

    static let date = Date(timeIntervalSince1970: 1_795_000_000)

    static func info() -> MasterInfo {
        var info = MasterInfo(source: .virtual, resolution: 2_000, appVersion: "0.2", date: date)
        info.holderFormat = "6×7"
        info.holderReference = "12345"
        info.holderCode = [1, 0, 1]
        info.windowFirstColumn = 812
        info.windowWidth = 609
        info.windowBinning = 1
        info.lines = 30
        info.lens = MasterInfo.lens(for: Holder(reference: "12345", format: "6×7", apertures: []))
        return info
    }

    static func settings() -> ExportSettings { ExportSettings(nameTemplate: "Scan-{n}") }

    /// Unlocks and removes a test folder.
    static func remove(_ folder: URL) {
        let manager = FileManager.default
        for name in (try? manager.contentsOfDirectory(atPath: folder.path)) ?? [] {
            try? manager.setAttributes([.immutable: false], ofItemAtPath: folder.appending(path: name).path)
        }
        try? manager.removeItem(at: folder)
    }

    @Test func writesTheDNGItsRecipeAndLocksIt() throws {
        let folder = try temporaryDirectory()
        defer { Self.remove(folder) }
        let save = try MasterWriter.write(Self.image, info: Self.info(), recipe: Recipe(), settings: Self.settings(),
                                          folder: folder)
        #expect(save.url.lastPathComponent == "Scan-001.dng")
        #expect(save.recipeURL.lastPathComponent == "Scan-001.x1recipe.json")
        // Read back: same size, 16 bits, same pixels.
        let data = try Data(contentsOf: save.url)
        let file = try MiniDNG(data)
        #expect(try file.uints(256) == [40] && file.uints(257) == [30] && file.uints(258) == [16, 16, 16])
        #expect(try file.samples() == Self.image.samples)
        // The fingerprint, stable, in the recipe.
        let expected = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        #expect(save.sha256 == expected)
        #expect(try MasterWriter.sha256(of: save.url) == expected)
        let recipe = try Recipe.decode(from: Data(contentsOf: save.recipeURL))
        #expect(recipe.master == MasterReference(file: "Scan-001.dng", sha256: expected))
        // Locked ("Locked" in the Finder): it cannot be replaced.
        #expect(save.locked)
        let attributes = try FileManager.default.attributesOfItem(atPath: save.url.path)
        #expect(attributes[.immutable] as? Bool == true)
        #expect(throws: (any Error).self) { try Data("x".utf8).write(to: save.url) }
        // No temporary file left.
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        #expect(Set(names) == ["Scan-001.dng", "Scan-001.x1recipe.json"])
    }

    @Test func sameInputsSameFingerprint() throws {
        let first = try temporaryDirectory(), second = try temporaryDirectory()
        defer { Self.remove(first); Self.remove(second) }
        let a = try MasterWriter.write(Self.image, info: Self.info(), recipe: Recipe(), settings: Self.settings(),
                                       folder: first, timeZone: TimeZone(identifier: "UTC")!)
        let b = try MasterWriter.write(Self.image, info: Self.info(), recipe: Recipe(), settings: Self.settings(),
                                       folder: second, timeZone: TimeZone(identifier: "UTC")!)
        #expect(a.sha256 == b.sha256)
    }

    /// Never overwritten: a name taken by a DNG, a recipe or a stray file moves to the next number.
    @Test func neverOverwrites() throws {
        let folder = try temporaryDirectory()
        defer { Self.remove(folder) }
        let first = try MasterWriter.write(Self.image, info: Self.info(), recipe: Recipe(), settings: Self.settings(),
                                           folder: folder)
        try Data("not mine".utf8).write(to: folder.appending(path: "Scan-002.x1recipe.json"))
        let second = try MasterWriter.write(Self.image, info: Self.info(), recipe: Recipe(), settings: Self.settings(),
                                            folder: folder)
        #expect(first.url.lastPathComponent == "Scan-001.dng")
        #expect(second.url.lastPathComponent == "Scan-003.dng", "002 has a recipe already")
        #expect(try String(contentsOf: folder.appending(path: "Scan-002.x1recipe.json"), encoding: .utf8) == "not mine")
        // A template without {n}: "-002" is added rather than replacing.
        let plain = ExportSettings(nameTemplate: "Scan")
        let a = try MasterWriter.write(Self.image, info: Self.info(), recipe: Recipe(), settings: plain, folder: folder)
        let b = try MasterWriter.write(Self.image, info: Self.info(), recipe: Recipe(), settings: plain, folder: folder)
        #expect(a.url.lastPathComponent == "Scan.dng")
        #expect(b.url.lastPathComponent == "Scan-004.dng", "-002 and -003 are taken by the files above")
    }

    /// A network volume refuses the rename without replacing (ENOTSUP, seen on a
    /// Synology share): the master is created exclusively instead, same bytes,
    /// no temporary file left, an existing name never replaced.
    @Test func networkVolumeWithoutExclusiveRename() throws {
        let folder = try temporaryDirectory()
        defer { Self.remove(folder) }
        let unsupported: @Sendable (String, String) -> Int32 = { _, _ in ENOTSUP }
        let first = try MasterWriter.write(Self.image, info: Self.info(), recipe: Recipe(), settings: Self.settings(),
                                           folder: folder, renameExclusive: unsupported)
        let second = try MasterWriter.write(Self.image, info: Self.info(), recipe: Recipe(), settings: Self.settings(),
                                            folder: folder, renameExclusive: unsupported)
        #expect(first.url.lastPathComponent == "Scan-001.dng" && second.url.lastPathComponent == "Scan-002.dng")
        #expect(try MiniDNG(Data(contentsOf: first.url)).samples() == Self.image.samples)
        #expect(try MasterWriter.sha256(of: first.url) == first.sha256)
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        #expect(!names.contains { $0.hasSuffix(".tmp") }, "no temporary file left")
        #expect(names.count == 4)
    }

    /// On the fallback, a file that appears under the chosen name in between is
    /// not replaced: the next name is taken.
    @Test func fallbackMovesOnWhenTheNameAppears() throws {
        let folder = try temporaryDirectory()
        defer { Self.remove(folder) }
        let appearing: @Sendable (String, String) -> Int32 = { _, to in
            if !FileManager.default.fileExists(atPath: to) { try? Data("x".utf8).write(to: URL(filePath: to)) }
            return ENOTSUP
        }
        let save = try MasterWriter.write(Self.image, info: Self.info(), recipe: Recipe(), settings: Self.settings(),
                                          folder: folder, renameExclusive: appearing)
        #expect(save.url.lastPathComponent == "Scan-002.dng")
        #expect(try String(contentsOf: folder.appending(path: "Scan-001.dng"), encoding: .utf8) == "x")
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        #expect(!names.contains { $0.hasSuffix(".tmp") })
    }

    /// The exclusive creation refuses an existing file and leaves it as it was.
    @Test func exclusiveCreationNeverReplaces() throws {
        let folder = try temporaryDirectory()
        defer { Self.remove(folder) }
        let path = folder.appending(path: "a.dng").path
        try Data("mine".utf8).write(to: URL(filePath: path))
        #expect(MasterWriter.createExclusive(path, with: Data("new".utf8)) == EEXIST)
        #expect(try String(contentsOfFile: path, encoding: .utf8) == "mine")
        let fresh = folder.appending(path: "b.dng").path
        #expect(MasterWriter.createExclusive(fresh, with: Data("new".utf8)) == 0)
        #expect(try String(contentsOfFile: fresh, encoding: .utf8) == "new")
    }

    /// Another failure of the rename is reported, and the temporary file removed.
    @Test func otherRenameFailure() throws {
        let folder = try temporaryDirectory()
        defer { Self.remove(folder) }
        let failing: @Sendable (String, String) -> Int32 = { _, _ in EACCES }
        #expect(throws: ExportError.folderUnwritable(String(cString: strerror(EACCES)))) {
            try MasterWriter.write(Self.image, info: Self.info(), recipe: Recipe(), settings: Self.settings(),
                                   folder: folder, renameExclusive: failing)
        }
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)
    }

    @Test func rawTIFFNameCountsAsTaken() throws {
        let folder = try temporaryDirectory()
        defer { Self.remove(folder) }
        try Data("old".utf8).write(to: folder.appending(path: "Scan-001.tif"))
        let save = try MasterWriter.write(Self.image, info: Self.info(), recipe: Recipe(), settings: Self.settings(),
                                          folder: folder, rawTIFF: true)
        #expect(save.url.lastPathComponent == "Scan-002.dng")
        #expect(try save.rawTIFF?.get().lastPathComponent == "Scan-002.tif")
    }

    @Test func missingFolder() {
        let folder = FileManager.default.temporaryDirectory.appending(path: "X1ScanCoreTests-missing-\(UUID().uuidString)")
        #expect(throws: ExportError.folderMissing(folder.path)) {
            try MasterWriter.write(Self.image, info: Self.info(), recipe: Recipe(), settings: Self.settings(), folder: folder)
        }
    }

    /// Lot 3c: the focus position, when a master records it, is read back for the histogram's info line.
    @Test func focusPositionIsReadBack() throws {
        var info = Self.info()
        info.focusPosition = 16_651
        let packet = XMPPacket.master(info, timeZone: TimeZone(identifier: "UTC")!)
        let blank = MasterInfo(source: .real, resolution: 72, appVersion: "0.2", date: Self.date)
        let read = blank.reading(masterPacket: packet)
        #expect(read.focusPosition == 16_651 && read.holderFormat == "6×7" && read.resolution == 2_000)
        let without = blank.reading(masterPacket: XMPPacket.master(Self.info(), timeZone: TimeZone(identifier: "UTC")!))
        #expect(without.focusPosition == nil)
    }

    @Test func xmpCarriesTheScanAndNothingPersonal() throws {
        var info = Self.info()
        info.sample = true
        info.creator = "A <b> & c"
        let xmp = String(decoding: XMPPacket.master(info, timeZone: TimeZone(identifier: "UTC")!), as: UTF8.self)
        #expect(xmp.contains("<x1scan:HolderFormat>6×7</x1scan:HolderFormat>"))
        #expect(xmp.contains("<x1scan:HolderCode>1,0,1</x1scan:HolderCode>"))
        #expect(xmp.contains("<x1scan:WindowWidth>609</x1scan:WindowWidth>"))
        #expect(xmp.contains("<x1scan:Sample>True</x1scan:Sample>"))
        #expect(xmp.contains(#"xmp:CreateDate="2026-11-18T11:06:40Z""#))
        #expect(xmp.contains("<rdf:li>A &lt;b&gt; &amp; c</rdf:li>"))
        #expect(!xmp.contains("dc:rights"), "empty: not written")
        #expect(!xmp.contains("FocusPosition"), "not recorded: not written")
        #expect(xmp.contains("<aux:Lens>Film holder 6×7 (12345)</aux:Lens>"))
        #expect(xmp.contains("<exifEX:LensModel>Film holder 6×7 (12345)</exifEX:LensModel>"))
        // Well-formed XML.
        _ = try XMLDocument(data: Data(xmp.utf8))
    }

    /// The scanner's owner: EXIF CameraOwnerName and XMP aux:OwnerName; nothing when empty.
    @Test func ownerInTheMaster() throws {
        let folder = try temporaryDirectory()
        defer { Self.remove(folder) }
        var info = Self.info()
        info.owner = "Atelier Exemple"
        let samples: [UInt16] = (0..<(300 * 200 * 3)).map { (index: Int) -> UInt16 in UInt16(truncatingIfNeeded: index * 3) }
        let save = try MasterWriter.write(RGB16Image(width: 300, height: 200, samples: samples), info: info,
                                          recipe: Recipe(), settings: Self.settings(), folder: folder)
        let source = try #require(CGImageSourceCreateWithURL(save.url as CFURL, nil))
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let exif = properties?[kCGImagePropertyExifDictionary] as? [CFString: Any]
        #expect(exif?[kCGImagePropertyExifCameraOwnerName] as? String == "Atelier Exemple")
        let text = String(decoding: try Data(contentsOf: save.url), as: UTF8.self)
        #expect(text.contains("<aux:OwnerName>Atelier Exemple</aux:OwnerName>"))
        info.owner = "  "
        #expect(!String(decoding: XMPPacket.master(info), as: UTF8.self).contains("OwnerName"), "empty: nothing")
    }

    /// Software "X1 Scan <version> by <publisher>", the publisher read from the
    /// app's copyright line (an invented one here: no real name in the tests).
    @Test func softwareAndPublisher() {
        let line = "© 2026 Example Studio Sàrl. Code: MIT licence; icon not under the MIT licence"
        #expect(MasterInfo.publisher(fromCopyright: line) == "Example Studio")
        #expect(MasterInfo.publisher(fromCopyright: "© Example Labs GmbH") == "Example Labs")
        #expect(MasterInfo.publisher(fromCopyright: "©2026 Solo.") == "Solo")
        #expect(MasterInfo.publisher(fromCopyright: "no symbol") == nil)
        #expect(MasterInfo.publisher(fromCopyright: nil) == nil)
        var info = Self.info()
        #expect(info.software == "X1 Scan 0.2")
        info.publisher = MasterInfo.publisher(fromCopyright: line)
        #expect(info.software == "X1 Scan 0.2 by Example Studio")
    }

    /// The holder also as EXIF LensModel (ASCII), read by ImageIO.
    @Test func lensModelInTheMaster() throws {
        let folder = try temporaryDirectory()
        defer { Self.remove(folder) }
        let samples: [UInt16] = (0..<(300 * 200 * 3)).map { (index: Int) -> UInt16 in UInt16(truncatingIfNeeded: index * 5) }
        let save = try MasterWriter.write(RGB16Image(width: 300, height: 200, samples: samples), info: Self.info(),
                                          recipe: Recipe(), settings: Self.settings(), folder: folder)
        let source = try #require(CGImageSourceCreateWithURL(save.url as CFURL, nil))
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let exif = properties?[kCGImagePropertyExifDictionary] as? [CFString: Any]
        #expect(exif?[kCGImagePropertyExifLensModel] as? String == "Film holder 6x7 (12345)")
    }

    /// ImageIO (Preview's engine) decodes the master. 300 × 200: on macOS 26,
    /// ImageIO decoded none of our small DNGs (150 × 150, 257 × 30…;
    /// docs/decisions.md, "Master DNG"); a scan is far larger.
    @Test func imageIODecodesTheMaster() throws {
        let folder = try temporaryDirectory()
        defer { Self.remove(folder) }
        let samples: [UInt16] = (0..<(300 * 200 * 3)).map { (index: Int) -> UInt16 in UInt16(truncatingIfNeeded: index * 11) }
        let wide = RGB16Image(width: 300, height: 200, samples: samples)
        let save = try MasterWriter.write(wide, info: Self.info(), recipe: Recipe(), settings: Self.settings(),
                                          folder: folder)
        let source = try #require(CGImageSourceCreateWithURL(save.url as CFURL, nil))
        let image = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
        #expect(image.width == 300 && image.height == 200)
    }
}

/// Reads back what `DNGWriter` writes (one IFD, lossless JPEG tiles); the
/// same reader as X1Kit's DNG tests, kept small.
struct MiniDNG {
    struct Entry { var type: UInt16; var count: Int; var valueOffset: Int }
    let bytes: [UInt8]
    let entries: [UInt16: Entry]

    init(_ data: Data) throws {
        let bytes = [UInt8](data)
        self.bytes = bytes
        func u16(_ o: Int) -> Int { Int(bytes[o]) | Int(bytes[o + 1]) << 8 }
        func u32(_ o: Int) -> Int { u16(o) | u16(o + 2) << 16 }
        let ifd = u32(4)
        var found: [UInt16: Entry] = [:]
        for i in 0..<u16(ifd) {
            let at = ifd + 2 + 12 * i
            let type = UInt16(u16(at + 2)), count = u32(at + 4)
            let size: Int = [1: 1, 2: 1, 3: 2, 4: 4, 5: 8, 7: 1, 10: 8][Int(type)] ?? 1
            found[UInt16(u16(at))] = Entry(type: type, count: count, valueOffset: size * count <= 4 ? at + 8 : u32(at + 8))
        }
        entries = found
    }

    func uints(_ tag: UInt16) throws -> [Int] {
        let e = try #require(entries[tag])
        return (0..<e.count).map { (i: Int) -> Int in
            let o = e.valueOffset
            return switch e.type {
            case 3: Int(bytes[o + 2 * i]) | Int(bytes[o + 2 * i + 1]) << 8
            case 4: (0..<4).reduce(0) { (sum: Int, k: Int) -> Int in
                let byte: Int = Int(bytes[o + 4 * i + k])
                return sum | byte << (8 * k)
            }
            default: Int(bytes[o + i])
            }
        }
    }

    func samples() throws -> [UInt16] {
        let width = try uints(256)[0], height = try uints(257)[0], tile = try uints(322)[0]
        let offsets = try uints(324), counts = try uints(325)
        let across = (width + tile - 1) / tile
        var out = [UInt16](repeating: 0, count: width * height * 3)
        for (index, (offset, count)) in zip(offsets, counts).enumerated() {
            let decoded = try Self.decodeJPEG(Array(bytes[offset..<(offset + count)]))
            let x0 = (index % across) * tile, y0 = (index / across) * tile
            for y in 0..<tile where y0 + y < height {
                for x in 0..<tile where x0 + x < width {
                    for c in 0..<3 { out[((y0 + y) * width + x0 + x) * 3 + c] = decoded[(y * tile + x) * 3 + c] }
                }
            }
        }
        return out
    }

    struct JPEGError: Error {}

    /// One DHT, SOF3 (16 bits), SOS with predictor 1.
    static func decodeJPEG(_ b: [UInt8]) throws -> [UInt16] {
        var at = 2, width = 0, height = 0, components = 0
        var lookup: [Int: [Int: Int]] = [:]
        while true {
            let marker = b[at + 1], length = Int(b[at + 2]) << 8 | Int(b[at + 3])
            let body = Array(b[(at + 4)..<(at + 2 + length)])
            at += 2 + length
            if marker == 0xC4 {
                var code = 0, k = 17
                for length in 1...16 {
                    for _ in 0..<Int(body[length]) { lookup[length, default: [:]][code] = Int(body[k]); code += 1; k += 1 }
                    code <<= 1
                }
            } else if marker == 0xC3 {
                height = Int(body[1]) << 8 | Int(body[2])
                width = Int(body[3]) << 8 | Int(body[4])
                components = Int(body[5])
            } else if marker == 0xDA {
                break
            } else {
                throw JPEGError()
            }
        }
        var position = at, buffer = 0, available = 0
        func bit() -> Int {
            if available == 0 {
                buffer = Int(b[position])
                position += b[position] == 0xFF ? 2 : 1
                available = 8
            }
            available -= 1
            return buffer >> available & 1
        }
        var out = [UInt16](repeating: 0, count: width * height * components)
        let row = width * components
        for index in out.indices {
            var code = 0, length = 0, size = -1
            while size < 0 {
                code = code << 1 | bit()
                length += 1
                guard length <= 16 else { throw JPEGError() }
                size = lookup[length]?[code] ?? -1
            }
            var difference = 0
            if size == 16 {
                difference = 32_768
            } else if size > 0 {
                for _ in 0..<size { difference = difference << 1 | bit() }
                if difference < 1 << (size - 1) { difference -= (1 << size) - 1 }
            }
            let x = (index % row) / components, y = index / row
            let predicted = x > 0 ? Int(out[index - components]) : y > 0 ? Int(out[index - row]) : 32_768
            out[index] = UInt16(truncatingIfNeeded: predicted + difference)
        }
        return out
    }
}
