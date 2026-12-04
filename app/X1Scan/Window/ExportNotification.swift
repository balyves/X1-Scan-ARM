// SPDX-License-Identifier: MIT
import AppKit
import UserNotifications
import X1ScanCore

/// A macOS notification at the end of an export that lasted more than a few
/// seconds (user's tests of 2026-12-04; `AppModel.exportToNotify`): its
/// file's name; a click shows the file in the Finder. Permission is asked
/// the first time; refused, nothing is posted (the status bar still says it).
@MainActor
final class ExportNotifier: NSObject, UNUserNotificationCenterDelegate {
    static let shared = ExportNotifier()
    private let center = UNUserNotificationCenter.current()
    private nonisolated static let fileKey = "file"

    override private init() {
        super.init()
        center.delegate = self
    }

    func post(_ export: AppModel.FinishedExport) {
        let content = UNMutableNotificationContent()
        content.title = Strings.exportNotificationTitle
        content.body = export.url.lastPathComponent
        content.userInfo = [Self.fileKey: export.url.path(percentEncoded: false)]
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        let center = center
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            center.add(request)
        }
    }

    /// Shown also while X1 Scan is in front: the export may end behind another window of it.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }

    /// A click on the notification: the file in the Finder.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        if let path = response.notification.request.content.userInfo[Self.fileKey] as? String {
            let url = URL(filePath: path)
            DispatchQueue.main.async { NSWorkspace.shared.activateFileViewerSelecting([url]) }
        }
        completionHandler()
    }
}
