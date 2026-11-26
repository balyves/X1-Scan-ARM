// SPDX-License-Identifier: MIT
import Foundation

/// One line of the scan journal (lot 2, step C; docs/decisions.md, "File
/// names, batch sub-folder, journal"): a scan (completed, stopped or
/// failed) or an export.
public struct JournalEntry: Sendable, Hashable {
    public enum Kind: Sendable, Hashable { case scan, export }
    public enum Outcome: Sendable, Hashable { case completed, stopped, error }

    public var date: Date
    public var kind: Kind
    public var outcome: Outcome
    /// The message's stable identifier (`IssueID.rawValue`, e.g. "write-failed"); nil when it went well.
    public var issue: String?
    /// File names, in the journal's folder (no path).
    public var master: String?
    public var recipe: String?
    public var rawTIFF: String?
    public var exports: [String] = []
    /// "6×7 (50200401)"; nil when not specified.
    public var holder: String?
    /// Pixels per inch.
    public var resolution: Int?
    /// Seconds, from the start of the run to its end; nil for an export.
    public var duration: TimeInterval?

    public init(date: Date, kind: Kind, outcome: Outcome) {
        self.date = date
        self.kind = kind
        self.outcome = outcome
    }
}

/// Why a journal line could not be written.
public enum JournalFailure: Sendable, Hashable {
    /// Neither the file's folder nor the export folder exists.
    case noFolder
    /// macOS's reason.
    case write(String)
}

/// The words of the journal, in the app's language (the app sets them; the
/// header is written once, when the file is created).
public struct JournalLabels: Sendable, Hashable {
    public var columns: [String]
    public var scan: String
    public var export: String
    public var completed: String
    public var stopped: String
    public var error: String

    public init(columns: [String], scan: String, export: String, completed: String, stopped: String, error: String) {
        precondition(columns.count == Self.columnCount, "one label per column")
        self.columns = columns
        self.scan = scan
        self.export = export
        self.completed = completed
        self.stopped = stopped
        self.error = error
    }

    public static let columnCount = 11

    /// English, for tests and until the app sets its own.
    public static let english = JournalLabels(
        columns: ["Date", "Type", "Result", "Message", "Master", "Recipe", "Raw TIFF", "Exports", "Holder",
                  "Resolution (ppi)", "Duration (s)"],
        scan: "scan", export: "export", completed: "completed", stopped: "stopped", error: "error")
}

/// `X1Scan-journal.csv` in each folder where X1 Scan writes: one line per
/// scan or export, only ever appended to (never rewritten). CSV for Numbers
/// and Excel: UTF-8 with a byte order mark, ";" between fields, CRLF line
/// ends, fields quoted when needed (RFC 4180). The technical logs
/// `x1scan-*` are separate and unchanged.
public enum ScanJournal {
    public static let fileName = "X1Scan-journal.csv"
    static let separator = ";"
    static let lineEnd = "\r\n"
    static let byteOrderMark = Data([0xEF, 0xBB, 0xBF])

    /// Appends `entry` to the journal of `folder`, created with its header.
    @discardableResult
    public static func append(_ entry: JournalEntry, labels: JournalLabels = .english, in folder: URL,
                              timeZone: TimeZone = .current, fileManager: FileManager = .default) throws -> URL {
        let url = folder.appending(path: fileName)
        let line = Data((self.line(entry, labels: labels, timeZone: timeZone) + lineEnd).utf8)
        if !fileManager.fileExists(atPath: url.path) {
            let header = Data((labels.columns.map(quoted).joined(separator: separator) + lineEnd).utf8)
            do {
                // Without overwriting: if another write created it in between, append below.
                try (byteOrderMark + header + line).write(to: url, options: .withoutOverwriting)
                return url
            } catch let error as CocoaError where error.code == .fileWriteFileExists {
            }
        }
        // O_APPEND and one write per line. Two Macs on the same NAS folder never
        // writing over each other is a [hypothesis] on SMB (docs/hypotheses.md).
        let descriptor = open(url.path, O_WRONLY | O_APPEND)
        guard descriptor >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        defer { close(descriptor) }
        let written = line.withUnsafeBytes { write(descriptor, $0.baseAddress, $0.count) }
        guard written == line.count else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        return url
    }

    /// The fields of `entry`, joined.
    public static func line(_ entry: JournalEntry, labels: JournalLabels, timeZone: TimeZone = .current) -> String {
        let kind = entry.kind == .scan ? labels.scan : labels.export
        let outcome = switch entry.outcome {
        case .completed: labels.completed
        case .stopped: labels.stopped
        case .error: labels.error
        }
        let fields: [String] = [
            date(entry.date, timeZone), kind, outcome, entry.issue ?? "", entry.master ?? "", entry.recipe ?? "",
            entry.rawTIFF ?? "", entry.exports.joined(separator: ", "), entry.holder ?? "",
            entry.resolution.map(String.init) ?? "", entry.duration.map { String(Int($0.rounded())) } ?? "",
        ]
        return fields.map(quoted).joined(separator: separator)
    }

    /// Quoted when it holds the separator, a quote, a line break or outer spaces.
    static func quoted(_ field: String) -> String {
        let needs = field.contains(separator) || field.contains("\"") || field.contains("\n") || field.contains("\r")
            || field.first?.isWhitespace == true || field.last?.isWhitespace == true
        return needs ? "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : field
    }

    /// "2026-11-26 19:50:03", local time: read as a date by Numbers and Excel.
    static func date(_ date: Date, _ timeZone: TimeZone) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let p = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        return String(format: "%04d-%02d-%02d %02d:%02d:%02d", p.year ?? 0, p.month ?? 0, p.day ?? 0,
                      p.hour ?? 0, p.minute ?? 0, p.second ?? 0)
    }
}
