// SPDX-License-Identifier: MIT
import Foundation
import Testing
@testable import X1ScanCore
import X1Transport

/// Lot 2, step B: {holder}, {ppi}, {batch}, the batch sub-folder and the
/// counter remembered for each folder.
struct NamingTests {
    private let date = Date(timeIntervalSince1970: 1_794_441_600)  // 2026-11-12 UTC
    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func name(_ template: String, context: NameContext = NameContext(), minimum: Int? = nil,
                      taken: Set<String> = [], configure: (inout ExportSettings) -> Void = { _ in }) -> String {
        var settings = ExportSettings(nameTemplate: template)
        configure(&settings)
        return ExportService.fileName(settings: settings, date: date, calendar: utc, context: context,
                                      minimumCounter: minimum) { taken.contains($0) }
    }

    @Test func holderPpiAndBatchTokens() {
        let context = NameContext(holder: "6×7", ppi: 2_000)
        #expect(name("{holder}_{ppi}_{n}", context: context) == "6×7_2000_001.tif")
        #expect(name("X1-{holder}-{ppi}-{n}") == "X1-001.tif", "empty values go with their separators")
        let batch: (inout ExportSettings) -> Void = { $0.usesBatchFolder = true; $0.batchName = "Lot A" }
        #expect(name("{batch}-{n}", configure: batch) == "Lot A-001.tif")
        #expect(name("{batch}-{n}") == "001.tif", "no batch sub-folder: removed")
        let dated: (inout ExportSettings) -> Void = { $0.usesBatchFolder = true; $0.batchNaming = .date }
        #expect(name("{batch}_{n}", configure: dated) == "2026-11-12_001.tif")
        #expect(name("{holder}", context: NameContext(holder: "{n}")) == "{n}.tif", "a free text is kept as typed")
    }

    @Test func batchFolderName() {
        var settings = ExportSettings(folder: URL(filePath: "/tmp/x"))
        #expect(settings.batchFolderName(date: date, calendar: utc) == nil)
        #expect(settings.destination(date: date, calendar: utc) == URL(filePath: "/tmp/x"))
        settings.usesBatchFolder = true
        settings.batchName = " a/b "
        #expect(settings.batchFolderName(date: date, calendar: utc) == "a-b", "sanitised")
        settings.batchName = "  "
        #expect(settings.batchFolderName(date: date, calendar: utc) == "2026-11-12", "empty name: the date")
        settings.batchNaming = .date
        settings.batchName = "Lot"
        #expect(settings.batchFolderName(date: date, calendar: utc) == "2026-11-12")
        #expect(settings.destination(date: date, calendar: utc)?.lastPathComponent == "2026-11-12")
    }

    @Test func minimumCounter() {
        #expect(name("S-{n}", minimum: 8) == "S-008.tif")
        #expect(name("S-{n}", minimum: 8, configure: { $0.counterStart = 20 }) == "S-020.tif", "the higher wins")
        #expect(name("S-{n}", minimum: 8, taken: ["S-008.tif"]) == "S-009.tif")
        #expect(name("S", minimum: 8) == "S.tif", "no {n}: not used")
    }

    @Test func settingsRoundTrip() throws {
        var settings = ExportSettings(folder: URL(filePath: "/tmp/x"))
        settings.usesBatchFolder = true
        settings.batchNaming = .date
        settings.batchName = "Lot"
        let decoded = try JSONDecoder().decode(ExportSettings.self, from: JSONEncoder().encode(settings))
        #expect(decoded.usesBatchFolder && decoded.batchNaming == .date && decoded.batchName == "Lot")
        var owned = settings
        owned.scannerOwner = "Atelier Exemple"
        #expect(try JSONDecoder().decode(ExportSettings.self, from: JSONEncoder().encode(owned)).scannerOwner == "Atelier Exemple")
        let old = try JSONDecoder().decode(ExportSettings.self, from: Data(#"{"nameTemplate":"A-{n}"}"#.utf8))
        #expect(!old.usesBatchFolder && old.batchNaming == .name && old.batchName.isEmpty && old.scannerOwner.isEmpty)
    }
}

@MainActor
final class BatchFolderTests {
    private var suites: [String] = []
    private var folders: [URL] = []

    deinit {
        for suite in suites { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
        for folder in folders { MasterTests.remove(folder) }
    }

    private func model(folder: URL, defaults suite: String? = nil) throws -> AppModel {
        let suite = suite ?? "X1ScanCoreTests-\(UUID().uuidString)"
        suites.append(suite)
        let scanner = try TestFixtures.scanner()
        let model = AppModel(virtualScanner: { scanner }, inspector: ScannerInspector {
            FakeConnection(responses: [:], openError: TransportError.deviceBusy)
        }, defaults: UserDefaults(suiteName: suite)!, renderEngine: nil)
        model.exportSettings = ExportSettings(folder: folder, nameTemplate: "Scan-{ppi}-{n}")
        model.locksMasters = false
        return model
    }

    /// The master goes into the batch sub-folder, created with it; Export of
    /// a preview too; the next names say where.
    @Test func filesGoIntoTheBatchFolder() async throws {
        let folder = try temporaryDirectory()
        folders.append(folder)
        let model = try model(folder: folder)
        model.exportSettings.usesBatchFolder = true
        model.exportSettings.batchName = "Lot A"
        #expect(model.nextScanFileName() == "Lot A/Scan-2000-001.dng")
        model.startScan()
        await model.session.waitUntilIdle()
        let master = try #require(try model.lastScanSave?.get())
        #expect(master.deletingLastPathComponent().lastPathComponent == "Lot A")
        #expect(master.lastPathComponent == "Scan-2000-001.dng")
        #expect(model.nextScanFileName() == "Lot A/Scan-2000-002.dng")
        model.startPreview()
        await model.session.waitUntilIdle()
        #expect(model.nextExportFileName() == "Lot A/Scan-002.tif", "a preview has no {ppi}; the counter moves on")
        let exported = try await model.export().get()
        #expect(exported.deletingLastPathComponent().lastPathComponent == "Lot A")
        #expect(exported.lastPathComponent == "Scan-002.tif")
    }

    /// A number is never used twice in a folder, even after its file was removed.
    @Test func counterRememberedPerFolder() async throws {
        let folder = try temporaryDirectory()
        folders.append(folder)
        let suite = "X1ScanCoreTests-\(UUID().uuidString)"
        let model = try model(folder: folder, defaults: suite)
        model.exportSettings.nameTemplate = "P-{n}"
        model.startPreview()
        await model.session.waitUntilIdle()
        let first = try await model.export().get()
        #expect(first.lastPathComponent == "P-001.tif")
        try FileManager.default.removeItem(at: first)
        try FileManager.default.removeItem(at: Recipe.fileURL(forImage: first))
        #expect(try await model.export().get().lastPathComponent == "P-002.tif", "001 is not used again")
        // Another launch (same defaults): still remembered.
        let again = try self.model(folder: folder, defaults: suite)
        again.exportSettings.nameTemplate = "P-{n}"
        again.startPreview()
        await again.session.waitUntilIdle()
        #expect(again.nextExportFileName() == "P-003.tif")
        // Another folder has its own counter.
        let other = try temporaryDirectory()
        folders.append(other)
        again.exportSettings.folder = other
        #expect(again.nextExportFileName() == "P-001.tif")
    }

    /// The export folder itself is never recreated: only the batch sub-folder.
    @Test func missingExportFolderIsNotCreated() async throws {
        let folder = try temporaryDirectory()
        folders.append(folder)
        let model = try model(folder: folder.appending(path: "gone"))
        model.exportSettings.usesBatchFolder = true
        model.startPreview()
        await model.session.waitUntilIdle()
        let result = await model.export()
        guard case .failure(.folderMissing) = result else {
            Issue.record("expected folderMissing, got \(result)")
            return
        }
        #expect(!FileManager.default.fileExists(atPath: folder.appending(path: "gone").path))
    }
}
