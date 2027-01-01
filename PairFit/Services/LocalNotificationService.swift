import Foundation
import UserNotifications

enum NotificationApplyResult: Equatable {
    case applied
    case permissionDenied
    case scheduleFailed
    case cancelled
}

protocol NotificationCentering: AnyObject {
    func authorizationStatus() async -> UNAuthorizationStatus
    func requestAuthorization() async throws -> Bool
    func add(_ request: UNNotificationRequest) async throws
    func removePendingNotificationRequests(withIdentifiers identifiers: [String])
    func removeDeliveredNotifications(withIdentifiers identifiers: [String])
}

final class SystemNotificationCenter: NotificationCentering {
    private let center = UNUserNotificationCenter.current()

    func authorizationStatus() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    func requestAuthorization() async throws -> Bool {
        try await center.requestAuthorization(options: [.alert, .sound])
    }

    func add(_ request: UNNotificationRequest) async throws {
        try await center.add(request)
    }

    func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
    }

    func removeDeliveredNotifications(withIdentifiers identifiers: [String]) {
        center.removeDeliveredNotifications(withIdentifiers: identifiers)
    }
}

enum LocalNotificationService {
    static var lastAppliedForTests: NotificationSettings?
    static var center: NotificationCentering = SystemNotificationCenter()

    static func apply(
        _ settings: NotificationSettings,
        requestPermission: Bool
    ) async -> NotificationApplyResult {
        if usesSystemCenterDuringTests {
            lastAppliedForTests = settings
            return .applied
        }
        guard let components = NotificationSchedule.dateComponents(for: settings) else {
            removeScheduledAndDelivered()
            lastAppliedForTests = settings
            return .applied
        }
        let allowed = await permissionAllowsScheduling(requestPermission: requestPermission)
        guard allowed else { return .permissionDenied }
        let content = UNMutableNotificationContent()
        content.title = AppIdentity.displayName
        content.body = NotificationSchedule.body(for: settings)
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

    private static var usesSystemCenterDuringTests: Bool {
        ProcessInfo.processInfo.environment[ApiConst.testEnvKey] != nil
            && center is SystemNotificationCenter
    }

    private static func permissionAllowsScheduling(requestPermission: Bool) async -> Bool {
        let status = await center.authorizationStatus()
        if isAuthorized(status) { return true }
        guard requestPermission else { return false }
        guard status == .notDetermined else { return false }
        do {
            return try await center.requestAuthorization()
        } catch {
            return false
        }
    }

    private static func isAuthorized(_ status: UNAuthorizationStatus) -> Bool {
        status == .authorized || status == .provisional || status == .ephemeral
    }

    private static func removeScheduledAndDelivered() {
        let identifiers = [NotificationConst.requestIdentifier]
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
        center.removeDeliveredNotifications(withIdentifiers: identifiers)
    }
}
