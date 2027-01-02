import Foundation
import UserNotifications

enum NotificationApplyResult: Equatable {
    case applied
    case permissionDenied
    case permissionRequestFailed
    case scheduleFailed
    case cancelled
}

private enum NotificationPermissionOutcome {
    case allowed
    case denied
    case requestFailed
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
        switch await permissionOutcome(requestPermission: requestPermission) {
        case .allowed:
            break
        case .denied:
            return .permissionDenied
        case .requestFailed:
            return .permissionRequestFailed
        }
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

    private static func permissionOutcome(requestPermission: Bool) async -> NotificationPermissionOutcome {
        let status = await center.authorizationStatus()
        if isAuthorized(status) { return .allowed }
        guard requestPermission else { return .denied }
        guard status == .notDetermined else { return .denied }
        do {
            let granted = try await center.requestAuthorization()
            guard granted else { return .denied }
            return .allowed
        } catch {
            return .requestFailed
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
