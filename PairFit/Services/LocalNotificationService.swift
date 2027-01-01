import Foundation
import UserNotifications

enum NotificationApplyResult: Equatable {
    case applied
    case permissionDenied
    case scheduleFailed
    case cancelled
}

enum LocalNotificationService {
    static var lastAppliedForTests: NotificationSettings?

    static func apply(_ settings: NotificationSettings) async -> NotificationApplyResult {
        if ProcessInfo.processInfo.environment[ApiConst.testEnvKey] != nil {
            lastAppliedForTests = settings
            return .applied
        }
        let center = UNUserNotificationCenter.current()
        guard let components = NotificationSchedule.dateComponents(for: settings) else {
            center.removePendingNotificationRequests(withIdentifiers: [NotificationConst.requestIdentifier])
            lastAppliedForTests = settings
            return .applied
        }
        let granted = await requestPermission(center: center)
        guard granted else { return .permissionDenied }
        let content = UNMutableNotificationContent()
        content.title = AppIdentity.displayName
        content.body = NotificationConst.body
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        let request = UNNotificationRequest(
            identifier: NotificationConst.requestIdentifier,
            content: content,
            trigger: trigger
        )
        do {
            try await center.add(request)
            lastAppliedForTests = settings
            return .applied
        } catch {
            return .scheduleFailed
        }
    }

    private static func requestPermission(center: UNUserNotificationCenter) async -> Bool {
        do {
            return try await center.requestAuthorization(options: [.alert, .sound])
        } catch {
            return false
        }
    }
}
