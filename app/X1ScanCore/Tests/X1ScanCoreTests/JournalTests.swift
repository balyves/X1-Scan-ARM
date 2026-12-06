// SPDX-License-Identifier: MIT
import Foundation
import Testing
@testable import X1ScanCore
import X1Transport

/// Lot 2, step C: the scan journal (X1Scan-journal.csv).
struct JournalTests {
    static let utc = TimeZone(identifier: "UTC")!
    static let date = Date(timeIntervalSince1970: 1_795_000_000)  // 2026-11-18 11:06:40 UTC

    static func scan() -> JournalEntry {
        var entry = JournalEntry(date: date, kind: .scan, outcome: .completed)
        entry.master = "X1-001.dng"
        entry.recipe = "X1-001.x1recipe.json"
        entry.holder = "6×7 (50200401)"
        entry.resolution = 2_000
        entry.duration = 83.6
        return entry
    }

    @Test func lineFields() {
        let line = ScanJournal.line(Self.scan(), labels: .english, timeZone: Self.utc)
        #expect(line == "2026-11-18 11:06:40;scan;completed;;X1-001.dng;X1-001.x1recipe.json;;;6×7 (50200401);2000;84")
        var failed = JournalEntry(date: Self.date, kind: .scan, outcome: .error)
        failed.issue = "disk-full"
        #expect(ScanJournal.line(failed, labels: .english, timeZone: Self.utc) == "2026-11-18 11:06:40;scan;error;disk-full;;;;;;;")
    }

    @Test func quoting() {
        #expect(ScanJournal.quoted("a;b") == "\"a;b\"")
        #expect(ScanJournal.quoted("say \"hi\"") == "\"say \"\"hi\"\"\"")
        #expect(ScanJournal.quoted(" x") == "\" x\"")
        #expect(ScanJournal.quoted("plain") == "plain")
        var entry = Self.scan()
        entry.exports = ["X1-001_v1.tif", "X1;001_v2.tif"]
        let line = ScanJournal.line(entry, labels: .english, timeZone: Self.utc)
        #expect(line.contains(";\"X1-001_v1.tif, X1;001_v2.tif\";"))
    }

    /// Created with a byte order mark and its header once, then only appended to.
    @Test func appendsWithoutRewriting() throws {
        let folder = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = try ScanJournal.append(Self.scan(), in: folder, timeZone: Self.utc)
        #expect(url.lastPathComponent == "X1Scan-journal.csv")
        let first = try Data(contentsOf: url)
        var export = JournalEntry(date: Self.date, kind: .export, outcome: .completed)
        export.master = "X1-001_v1.tif"
        try ScanJournal.append(export, in: folder, timeZone: Self.utc)
        let second = try Data(contentsOf: url)
        #expect(second.prefix(first.count) == first, "the existing lines are not rewritten")
        #expect(Array(second.prefix(3)) == [0xEF, 0xBB, 0xBF])
        let text = String(decoding: second.dropFirst(3), as: UTF8.self)
        let lines = text.components(separatedBy: "\r\n").filter { !$0.isEmpty }
        #expect(lines.count == 3)
        #expect(lines[0] == "Date;Type;Result;Message;Master;Recipe;Raw TIFF;Exports;Holder;Resolution (ppi);Duration (s)")
        #expect(lines[2].hasPrefix("2026-11-18 11:06:40;export;completed;;X1-001_v1.tif;"))
    }

    @Test func labelsInTheHeader() throws {
        let folder = try temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: folder) }
        let french = JournalLabels(columns: ["Date", "Type", "Résultat", "Message", "Master", "Recette", "TIFF brut",
                                             "Exports", "Porte-film", "Résolution (ppp)", "Durée (s)"],
                                   scan: "numérisation", export: "export", completed: "réussi", stopped: "arrêté",
                                   error: "erreur")
        var entry = Self.scan()
        entry.outcome = .stopped
        entry.issue = "stopped-by-user"
        let url = try ScanJournal.append(entry, labels: french, in: folder, timeZone: Self.utc)
        let text = String(decoding: try Data(contentsOf: url).dropFirst(3), as: UTF8.self)
        #expect(text.hasPrefix("Date;Type;Résultat;"))
        #expect(text.contains(";numérisation;arrêté;stopped-by-user;"))
    }
}

/// Disk full and unwritable folders get their own messages (lot 2, step C).
struct WriteErrorTests {
    @Test func posixAndCocoaCodes() {
        #expect(ExportError(errno: ENOSPC) == .diskFull(String(cString: strerror(ENOSPC))))
        #expect(ExportError(errno: EACCES) == .folderUnwritable(String(cString: strerror(EACCES))))
        #expect(ExportError(errno: ENOTCONN) == .folderUnwritable(String(cString: strerror(ENOTCONN))))
        #expect(ExportError(errno: EIO) == .write(String(cString: strerror(EIO))))
        #expect(ExportError(errno: ENOTSUP) == .folderUnwritable(String(cString: strerror(ENOTSUP))))
        #expect(ExportError(errno: EOPNOTSUPP) == .folderUnwritable(String(cString: strerror(EOPNOTSUPP))))
        let full = CocoaError(.fileWriteOutOfSpace)
        guard case .diskFull = ExportError(writing: full) else { Issue.record("out of space"); return }
        guard case .folderUnwritable = ExportError(writing: CocoaError(.fileWriteVolumeReadOnly)) else {
            Issue.record("read-only volume"); return
        }
        let posix = NSError(domain: NSPOSIXErrorDomain, code: Int(EDQUOT))
        guard case .diskFull = ExportError(writing: posix) else { Issue.record("quota"); return }
        let wrapped = NSError(domain: NSCocoaErrorDomain, code: NSFileWriteUnknownError,
                              userInfo: [NSUnderlyingErrorKey: NSError(domain: NSPOSIXErrorDomain, code: Int(EHOSTDOWN))])
        guard case .folderUnwritable = ExportError(writing: wrapped) else { Issue.record("host down"); return }
        #expect(IssueClassifier.id(for: .diskFull("")) == .diskFull)
        #expect(IssueClassifier.id(for: .folderUnwritable("")) == .exportFolderUnwritable)
    }
}

/// The journal written by the app, the check before a scan and saving the
/// master again (lot 2, step C).
@MainActor
final class JournalAppTests {
    private var suites: [String] = []
    private var folders: [URL] = []

    deinit {
        for suite in suites { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
        for folder in folders {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path)
            MasterTests.remove(folder)
        }
    }

    private func model(folder: URL?) throws -> AppModel {
        let suite = "X1ScanCoreTests-\(UUID().uuidString)"
        suites.append(suite)
        let scanner = try TestFixtures.scanner()
        let model = AppModel(virtualScanner: { scanner }, inspector: ScannerInspector {
            FakeConnection(responses: [:], openError: TransportError.deviceBusy)
        }, defaults: UserDefaults(suiteName: suite)!, renderEngine: nil)
        model.exportSettings = ExportSettings(folder: folder, nameTemplate: "J-{n}")
        model.locksMasters = false
        return model
    }

    private func journalLines(_ folder: URL) throws -> [String] {
        let data = try Data(contentsOf: folder.appending(path: ScanJournal.fileName))
        return String(decoding: data.dropFirst(3), as: UTF8.self).components(separatedBy: "\r\n").filter { !$0.isEmpty }
    }

    @Test func scanThenExportAreJournaled() async throws {
        let folder = try temporaryDirectory()
        folders.append(folder)
        let model = try model(folder: folder)
        model.startScan()
        await model.session.waitUntilIdle()
        _ = try await model.export().get()
        let lines = try journalLines(folder)
        #expect(lines.count == 3)
        let scan = lines[1].components(separatedBy: ";")
        #expect(scan[1] == "scan" && scan[2] == "completed" && scan[3].isEmpty)
        #expect(scan[4] == "J-001.dng" && scan[5] == "J-001.x1recipe.json" && scan[9] == "2000")
        #expect(Int(scan[10]) != nil, "a duration in seconds")
        let export = lines[2].components(separatedBy: ";")
        #expect(export[1] == "export" && export[4] == "J-001.dng" && export[7] == "J-001_v1.tif")
    }

    /// Stopped while paused before its 6th command: one "stopped" line, not two.
    @Test func stoppedScanIsJournaledOnce() async throws {
        let folder = try temporaryDirectory()
        folders.append(folder)
        let suite = "X1ScanCoreTests-\(UUID().uuidString)"
        suites.append(suite)
        let gate = PreviewGate()
        let scanner = try TestFixtures.scanner(pausedAt: 5, gate: gate)
        let model = AppModel(virtualScanner: { scanner }, inspector: ScannerInspector {
            FakeConnection(responses: [:], openError: TransportError.deviceBusy)
        }, defaults: UserDefaults(suiteName: suite)!, renderEngine: nil)
        model.exportSettings = ExportSettings(folder: folder, nameTemplate: "J-{n}")
        model.startScan()
        await gate.waitUntilPaused()
        model.stop()
        await gate.release()
        await model.session.waitUntilIdle()
        let state = model.session.state
        guard case .stopped = state else {
            Issue.record("expected a stopped scan, got \(state)")
            return
        }
        model.recordScanEnd(state)
        model.recordScanEnd(state)
        let lines = try journalLines(folder)
        #expect(lines.count == 2)
        #expect(lines[1].contains(";scan;stopped;stopped-by-user;"))
    }

    /// A journal that cannot be written is said (status bar), and cleared by the next line written.
    @Test func journalFailureIsKept() async throws {
        let folder = try temporaryDirectory()
        folders.append(folder)
        let model = try model(folder: folder)
        // A directory where the journal file should be: the append fails.
        try FileManager.default.createDirectory(at: folder.appending(path: ScanJournal.fileName), withIntermediateDirectories: false)
        model.startScan()
        await model.session.waitUntilIdle()
        _ = try #require(try model.lastScanSave?.get())
        guard case .write? = model.lastJournalFailure else {
            Issue.record("expected a journal failure, got \(String(describing: model.lastJournalFailure))")
            return
        }
        model.startPreview()
        await model.session.waitUntilIdle()
        #expect(model.lastJournalFailure != nil, "a preview writes no line: the warning stays")
        try FileManager.default.removeItem(at: folder.appending(path: ScanJournal.fileName))
        _ = try await model.export().get()
        #expect(model.lastJournalFailure == nil)
    }

    /// No folder at all for the journal: said as such.
    @Test func journalWithoutFolder() async throws {
        let folder = try temporaryDirectory()
        folders.append(folder)
        let model = try model(folder: folder.appending(path: "gone"))
        model.startScan()
        await model.session.waitUntilIdle()
        #expect(model.lastJournalFailure == .noFolder)
    }

    @Test func checkBeforeTheScan() throws {
        #expect(try model(folder: nil).scanDestinationProblem() == ExportError.noFolder)
        let folder = try temporaryDirectory()
        folders.append(folder)
        let missing = folder.appending(path: "gone")
        #expect(try model(folder: missing).scanDestinationProblem() == ExportError.folderMissing(missing.path))
        let model = try model(folder: folder)
        #expect(model.scanDestinationProblem() == nil)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
        guard case .folderUnwritable? = model.scanDestinationProblem() else {
            Issue.record("a read-only folder must be refused")
            return
        }
    }

    /// The NAS case (2026-11-26): the rename is not supported there; the scan's
    /// master is written all the same, with its journal line.
    @Test func masterOnANetworkVolume() async throws {
        let folder = try temporaryDirectory()
        folders.append(folder)
        let model = try model(folder: folder)
        model.masterRenameExclusive = { _, _ in ENOTSUP }
        model.startScan()
        await model.session.waitUntilIdle()
        let master = try #require(try model.lastScanSave?.get())
        #expect(master.lastPathComponent == "J-001.dng")
        #expect(try journalLines(folder)[1].contains(";scan;completed;;J-001.dng;"))
    }

    /// A first folder that refuses the master, then another one: saved there.
    @Test func anotherFolderAfterARefusal() async throws {
        let refusing = try temporaryDirectory(), other = try temporaryDirectory()
        folders += [refusing, other]
        let model = try model(folder: refusing)
        let refusedPath = refusing.path
        model.masterRenameExclusive = { from, to in
            to.hasPrefix(refusedPath) ? EACCES : MasterWriter.renameExclusive(from, to)
        }
        model.startScan()
        await model.session.waitUntilIdle()
        guard case .failure(.folderUnwritable)? = model.lastScanSave else {
            Issue.record("expected folderUnwritable, got \(String(describing: model.lastScanSave))")
            return
        }
        model.exportSettings.folder = other
        model.saveScanAgain()
        let master = try #require(try model.lastScanSave?.get())
        #expect(master.deletingLastPathComponent().standardizedFileURL == other.standardizedFileURL)
    }

    /// Failing again keeps the image and the failure, for the message to come back.
    @Test func saveFailsTwice() async throws {
        let folder = try temporaryDirectory()
        folders.append(folder)
        let model = try model(folder: folder.appending(path: "gone"))
        model.startScan()
        await model.session.waitUntilIdle()
        model.exportSettings.folder = folder.appending(path: "also-gone")
        model.saveScanAgain()
        guard case .failure(.folderMissing(let path))? = model.lastScanSave else {
            Issue.record("expected a second failure")
            return
        }
        #expect(path.hasSuffix("also-gone"))
        model.exportSettings.folder = folder
        model.saveScanAgain()
        #expect(try model.lastScanSave?.get() != nil)
    }

    /// The master could not be written (folder gone): after choosing another
    /// folder, it is saved there from the image already received.
    @Test func saveTheMasterAgain() async throws {
        let folder = try temporaryDirectory()
        folders.append(folder)
        let model = try model(folder: folder.appending(path: "gone"))
        model.startScan()
        await model.session.waitUntilIdle()
        guard case .failure(.folderMissing)? = model.lastScanSave else {
            Issue.record("expected folderMissing, got \(String(describing: model.lastScanSave))")
            return
        }
        model.exportSettings.folder = folder
        model.saveScanAgain()
        let master = try #require(try model.lastScanSave?.get())
        #expect(master.deletingLastPathComponent().standardizedFileURL == folder.standardizedFileURL)
        let lines = try journalLines(folder)
        #expect(lines.count == 2 && lines[1].contains(";scan;completed;;J-001.dng;"))
        model.saveScanAgain()  // after a success: nothing more
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasSuffix(".dng") }.count == 1)
    }
}
