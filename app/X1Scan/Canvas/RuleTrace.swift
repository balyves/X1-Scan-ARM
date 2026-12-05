// SPDX-License-Identifier: MIT
import AppKit
import Foundation

/// The diagnostic journal of the Straightening Rule's drag (lot 3c, the
/// user's tests of 2026-12-05: at a high zoom the image did not scroll near
/// the edge, with the trackpad). One line per event, with the time in
/// milliseconds: the mouse down, each drag event, each tick of the
/// scrolling timer (pointer in the view, the part shown, the offset found,
/// the scroll done, the button as the system reports it), the stop and its
/// reason. Coordinates only: no image data, no path, no serial number.
/// Settings › Display, or `-RuleTrace YES` at launch; written to
/// ~/Library/Logs/X1 Scan/rule-trace.log, a new section per drag.
@MainActor
final class RuleTrace {
    static let shared = RuleTrace()

    static var url: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appending(path: "Library/Logs/X1 Scan/rule-trace.log")
    }

    private var handle: FileHandle?
    private var start = Date()

    /// A new drag: a header line, the clock restarted.
    func begin(_ text: String) {
        start = Date()
        write("--- \(Date().ISO8601Format()) \(text)")
    }

    func log(_ text: String) {
        let ms = Int(Date().timeIntervalSince(start) * 1000)
        write(String(format: "%6d ms ", ms) + text)
    }

    /// The folder and the file exist (empty if new).
    func prepare() {
        let url = Self.url
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if !FileManager.default.fileExists(atPath: url.path) { FileManager.default.createFile(atPath: url.path, contents: nil) }
    }

    /// Turned on: an empty journal.
    func reset() {
        close()
        prepare()
        try? Data().write(to: Self.url)
    }

    /// Turned off: the file is let go (deleted meanwhile, it is made again next time).
    func close() {
        try? handle?.close()
        handle = nil
    }

    private func write(_ line: String) {
        // Opened again when the file was deleted while the app ran.
        if handle != nil, !FileManager.default.fileExists(atPath: Self.url.path) { close() }
        if handle == nil {
            prepare()
            handle = try? FileHandle(forWritingTo: Self.url)
            _ = try? handle?.seekToEnd()
        }
        try? handle?.write(contentsOf: Data((line + "\n").utf8))
    }

    /// "x 12.3 y 45.6", short.
    static func point(_ p: CGPoint) -> String { String(format: "(%.1f, %.1f)", p.x, p.y) }
    static func rect(_ r: CGRect) -> String {
        String(format: "(%.1f, %.1f, %.1f × %.1f)", r.minX, r.minY, r.width, r.height)
    }
    static func size(_ s: CGSize) -> String { String(format: "(%.2f, %.2f)", s.width, s.height) }
}
