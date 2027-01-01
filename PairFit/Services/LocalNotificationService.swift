import Foundation
import UserNotifications

enum LocalNotificationService {
    static func apply(_ settings: NotificationSettings) async -> Bool {
        let center = UNUserNotificationCenter.current()
        guard let components = NotificationSchedule.dateComponents(for: settings) else {
            center.removePendingNotificationRequests(withIdentifiers: [NotificationConst.requestIdentifier])
            return true
        }
        let granted = await requestPermission(center: center)
        guard granted else { return false }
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
            return true
        } catch {
            return false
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
