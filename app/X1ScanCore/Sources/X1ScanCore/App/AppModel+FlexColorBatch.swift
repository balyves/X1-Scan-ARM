// SPDX-License-Identifier: MIT
import CoreGraphics
import X1Image
import Foundation

/// Lot 4, step D: FlexColor 3F files exported one after the other with
/// their settings taken, without being shown (docs/decisions.md, "Lot 4:
/// FlexColor heritage", step D). The image shown and its recipe are not
/// touched; the files read are never written.
extension AppModel {
    /// What a batch did, file by file, in the order of the files.
    public struct FlexColorBatchReport: Sendable, Equatable {
        public struct Exported: Sendable, Equatable {
            /// The 3F's file name.
            public var source: String
            public var file: URL
            /// The FlexColor settings of that file not reproduced.
            public var notApplied: [FlexColorNote]
            /// No FlexColor settings were taken (a recipe next to the file decided, or it has none).
            public var settingsTaken: Bool
        }
        public struct Failed: Sendable, Equatable {
            public enum Reason: Sendable, Equatable {
                /// Not read as a 3F (its detail, in English, for the record).
                case unreadable(String)
                case export(ExportError)
            }
            public var source: String
            public var reason: Reason
        }
        public var exported: [Exported] = []
        public var failed: [Failed] = []
        /// Why nothing was done, when nothing was.
        public enum NotStarted: Sendable, Equatable {
            /// No .fff / .3f file in the selection.
            case noFiles
            /// An export, a run or a file being read: try again after it.
            case busy
        }
        public var notStarted: NotStarted?
        /// Stopped before its end (File › Stop).
        public var stopped = false
        /// Files not reached because the batch was stopped.
        public var skipped = 0

        public init() {}
    }

    /// The 3F files among `urls`: files as they are, folders searched
    /// recursively; hidden files left out; in the Finder's order.
    public static func flexColorFiles(in urls: [URL], fileManager: FileManager = .default) -> [URL] {
        let extensions: Set<String> = ["fff", "3f"]
        var files: [URL] = []
        for url in urls {
            var isFolder: ObjCBool = false
            guard fileManager.fileExists(atPath: url.path(percentEncoded: false), isDirectory: &isFolder) else { continue }
            if !isFolder.boolValue {
                if extensions.contains(url.pathExtension.lowercased()) { files.append(url) }
                continue
            }
            guard let enumerator = fileManager.enumerator(at: url, includingPropertiesForKeys: [.isRegularFileKey],
                                                          options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { continue }
            var found: [URL] = []
            for case let file as URL in enumerator where extensions.contains(file.pathExtension.lowercased()) {
                if (try? file.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true { found.append(file) }
            }
            files += found.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
        }
        var seen: Set<String> = []
        return files.filter { seen.insert($0.standardizedFileURL.path).inserted }
    }

    /// The recipe a batch renders `opened` with: its own recipe when one lies
    /// next to it, otherwise its FlexColor settings taken (whatever Settings
    /// › Develop says: the batch is asked for that), otherwise as scanned.
    static func batchRecipe(for opened: OpenedImage) -> (recipe: Recipe, reprise: FlexColorReprise?) {
        guard let reprise = flexColorReprise(for: opened) else { return (opened.recipe, nil) }
        return (reprise.applied(to: opened.recipe), reprise)
    }

    /// The region Auto measures, in source pixels, for `recipe` on an image
    /// of `width` × `height`: its crop turned back to the source (as the
    /// panel's analysis frame), nil without one.
    static func batchAnalysisFrame(_ recipe: Recipe, width: Int, height: Int) -> PixelRect? {
        guard let frame = recipe.crop.frame, width > 0, height > 0 else { return nil }
        let unit = CGSize(width: 1, height: 1)
        let a = recipe.orientation.sourcePoint(CGPoint(x: frame.minX, y: frame.minY), sourceSize: unit)
        let b = recipe.orientation.sourcePoint(CGPoint(x: frame.maxX, y: frame.maxY), sourceSize: unit)
        let x0 = max(Int((min(a.x, b.x) * Double(width)).rounded(.down)), 0)
        let y0 = max(Int((min(a.y, b.y) * Double(height)).rounded(.down)), 0)
        let x1 = min(Int((max(a.x, b.x) * Double(width)).rounded(.up)), width)
        let y1 = min(Int((max(a.y, b.y) * Double(height)).rounded(.up)), height)
        return histogramRegion(of: PixelRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0))
    }

    /// The name of a batch's export: the 3F's name, a literal template
    /// (braces would read as tokens); the export folder's counter adds "-2"…
    /// when the name is taken.
    static func batchNameTemplate(for source: URL) -> String {
        let base = source.deletingPathExtension().lastPathComponent
            .replacingOccurrences(of: "{", with: "(").replacingOccurrences(of: "}", with: ")")
        return ExportService.sanitizedFileName(base) ?? "X1"
    }

    /// A batch can start: no export, no run, no file being read.
    public var canExportFlexColorBatch: Bool {
        !isExporting && !session.isBusy && !isOpening && realStatus != .reading
    }

    /// File › Stop the FlexColor export: the file being written ends, the next ones are left.
    public func stopFlexColorBatch() {
        guard flexColorBatch != nil else { return }
        flexColorBatchStopRequested = true
    }

    /// Stop was asked and the file being written is still going.
    public var flexColorBatchStopping: Bool { flexColorBatch != nil && flexColorBatchStopRequested }

    /// File › Export FlexColor Files…: each 3F of `urls` (folders searched)
    /// read, given its settings, rendered and written as Output says (type,
    /// folder, DNG content), named after itself; one file at a time, off
    /// the main actor. Progress in the status bar; a notification at the
    /// end when it lasted long enough; the errors in the report.
    public func exportFlexColorBatch(_ urls: [URL], date: Date = Date()) async -> FlexColorBatchReport {
        var report = FlexColorBatchReport()
        let files = Self.flexColorFiles(in: urls)
        guard !files.isEmpty else {
            report.notStarted = .noFiles
            return report
        }
        guard canExportFlexColorBatch else {
            report.notStarted = .busy
            return report
        }
        let started = ContinuousClock.now
        // Output as it is now, for the whole batch: a change in Output meanwhile is for later exports.
        let output = exportSettings
        let baseTemplate = metadataTemplates.defaultTemplate
        isExporting = true
        flexColorBatchStopRequested = false
        exportDoneTask?.cancel()
        exportDone = nil
        defer {
            isExporting = false
            exportProgress = nil
            flexColorBatch = nil
            flexColorBatchStopRequested = false
        }
        for (index, source) in files.enumerated() {
            if flexColorBatchStopRequested {
                report.stopped = true
                report.skipped = files.count - index
                break
            }
            flexColorBatch = FlexColorBatchProgress(index: index, count: files.count)
            // The status bar: the file; the application adds where the batch is (`flexColorBatch`).
            exportProgress = ExportProgress(fileName: source.lastPathComponent, fraction: 0.02)
            let read = await Task.detached(priority: .userInitiated) {
                Result { () throws(OpenedImage.OpenError) -> OpenedImage in try OpenedImage.read(source) }
            }.value
            guard case .success(let opened) = read else {
                if case .failure(let error) = read {
                    report.failed.append(.init(source: source.lastPathComponent, reason: .unreadable(String(describing: error))))
                }
                continue
            }
            switch await exportBatchFile(opened, output: output, baseTemplate: baseTemplate, date: date) {
            case .success(let exported): report.exported.append(exported)
            case .failure(let error):
                report.failed.append(.init(source: source.lastPathComponent, reason: .export(error)))
            }
        }
        if let last = report.exported.last?.file, ContinuousClock.now - started >= exportNotificationThreshold {
            exportToNotify = FinishedExport(url: last, duration: ContinuousClock.now - started)
        }
        return report
    }

    /// One file of a batch: rendered and written off the main actor.
    private func exportBatchFile(_ opened: OpenedImage, output: ExportSettings, baseTemplate base: MetadataTemplate?,
                                 date: Date) async -> Result<FlexColorBatchReport.Exported, ExportError> {
        let (recipe, reprise) = Self.batchRecipe(for: opened)
        var settings = output
        settings.nameTemplate = Self.batchNameTemplate(for: opened.url)
        guard let destination = settings.destination(date: date) else { return .failure(.noFolder) }
        let minimum = rememberedCounter(in: destination)
        var info = openedInfo(opened)
        info.filmStock = recipe.flexColor?.filmStock
        let taken: MetadataTemplate? = recipe.flexColor?.metadata.map {
            ImageMetadata.merged(base ?? MetadataTemplate(id: "flexcolor", name: "FlexColor"), with: $0)
        } ?? base
        let fileURL = opened.url
        let context = NameContext(holder: "", ppi: opened.statedResolution)
        let software = info.software
        let image = opened.image
        let resolution = opened.resolution
        let aspect = ScanDecoding.pixelAspectRatio
        let frame = Self.batchAnalysisFrame(recipe, width: image.width, height: image.height)
        let progress: @Sendable (Double) -> Void = { [weak self] fraction in
            Task { @MainActor in self?.reportExportProgress(fraction) }
        }
        let written = await Task.detached(priority: .userInitiated) {
            Result { () throws(ExportError) -> (url: URL, counter: Int?) in
                // The film fields (lot 2c): those of the 3F's sidecar .xmp, then the
                // recipe's; read here, off the main thread.
                let template = MetadataTemplate.withFilm(taken, recipe: recipe, stored: ImageMetadata.read(fileURL).film)
                let conversion: ConversionParameters = recipe.conversion.map { (settings: ConversionSettings) -> ConversionParameters in
                    guard settings.enabled else { return .off }
                    return ConversionAnalysis.parameters(for: image.exportImage, settings: settings, frame: frame)
                        .developed(recipe.appliedTones, color: recipe.appliedColor)
                } ?? .off
                if settings.fileType == .dng {
                    let content: ConversionParameters = settings.dngContent == .negative ? .off : conversion
                    return try ExportService.exportDNG(image.exportImage, info: info, recipe: recipe, settings: settings,
                                                       date: date, context: context, minimumCounter: minimum,
                                                       template: template, conversion: content, progress: progress)
                }
                let xmp = XMPPacket.export(software: software, date: date, template: template, device: info,
                                           filmStock: info.filmStock)
                return try ExportService.exportFile(image, settings: settings, date: date, resolution: resolution,
                                                    recipe: recipe, applyRecipe: true, pixelAspectRatio: aspect,
                                                    context: context, minimumCounter: minimum, xmp: xmp, writesDevice: true,
                                                    camera: template?.film,
                                                    conversion: conversion, progress: progress)
            }
        }.value
        var entry = JournalEntry(date: date, kind: .export, outcome: .completed)
        entry.resolution = opened.statedResolution
        switch written {
        case .success(let file):
            remember(file.counter, in: destination)
            entry.exports = [file.url.lastPathComponent]
            entry.recipe = Recipe.fileURL(forImage: file.url).lastPathComponent
            writeJournal(entry, preferring: destination)
            return .success(.init(source: opened.url.lastPathComponent, file: file.url,
                                  notApplied: reprise?.heritage.notApplied ?? [], settingsTaken: reprise != nil))
        case .failure(let error):
            entry.outcome = .error
            entry.issue = IssueClassifier.id(for: error).rawValue
            writeJournal(entry, preferring: destination)
            return .failure(error)
        }
    }
}

/// Where a batch is: the file being written (0-based) of how many.
public struct FlexColorBatchProgress: Sendable, Equatable {
    public var index: Int
    public var count: Int
}
