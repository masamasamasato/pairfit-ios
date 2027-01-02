import Foundation

enum NotificationMode: String, Codable, Hashable {
    case off
    case daily
    case weekly
}

struct NotificationSettings: Codable, Equatable {
    var mode: NotificationMode
    var weekday: Int
    var hour: Int
    var minute: Int

    static let `default` = NotificationSettings(
        mode: .weekly,
        weekday: NotificationConst.defaultWeekday,
        hour: NotificationConst.defaultHour,
        minute: NotificationConst.defaultMinute
    )

    static let off = NotificationSettings(
        mode: .off,
        weekday: NotificationConst.defaultWeekday,
        hour: NotificationConst.defaultHour,
        minute: NotificationConst.defaultMinute
    )

    func normalized() -> NotificationSettings {
        var next = self
        if next.weekday < NotificationConst.minimumWeekday || next.weekday > NotificationConst.maximumWeekday {
            next.weekday = NotificationConst.defaultWeekday
        }
        if next.hour < NotificationConst.minimumHour || next.hour > NotificationConst.maximumHour {
            next.hour = NotificationConst.defaultHour
        }
        if next.minute < NotificationConst.minimumMinute || next.minute > NotificationConst.maximumMinute {
            next.minute = NotificationConst.defaultMinute
        }
        return next
    }

    var summary: String {
        let value = normalized()
        switch value.mode {
        case .off:
            return NotificationConst.offTitle
        case .daily:
            return NotificationConst.dailyTitle + " " + Self.timeText(hour: value.hour, minute: value.minute)
        case .weekly:
            let weekday = NotificationConst.weekdayTitles[value.weekday - NotificationConst.minimumWeekday]
            return NotificationConst.weeklyTitle + weekday + " " + Self.timeText(hour: value.hour, minute: value.minute)
        }
    }

    static func timeText(hour: Int, minute: Int) -> String {
        String(format: "%d:%02d", hour, minute)
    }
}

enum NotificationSettingsStore {
    static func load(defaults: UserDefaults) -> NotificationSettings {
        guard let data = defaults.data(forKey: NotificationConst.defaultsKey),
              let stored = try? JSONDecoder().decode(NotificationSettings.self, from: data)
        else { return .default }
        return stored.normalized()
    }

    static func save(_ settings: NotificationSettings, defaults: UserDefaults) {
        let value = settings.normalized()
        guard let data = try? JSONEncoder().encode(value) else { return }
        defaults.set(data, forKey: NotificationConst.defaultsKey)
    }

    static func clear(defaults: UserDefaults) {
        defaults.removeObject(forKey: NotificationConst.defaultsKey)
    }
}

enum NotificationSchedule {
    static func dateComponents(for settings: NotificationSettings) -> DateComponents? {
        let value = settings.normalized()
        guard value.mode != .off else { return nil }
        var components = DateComponents()
        components.calendar = NotificationConst.calendar
        components.timeZone = NotificationConst.timeZone
        components.hour = value.hour
        components.minute = value.minute
        if value.mode == .weekly {
            components.weekday = value.weekday
        }
        return components
    }

    static func body(for settings: NotificationSettings) -> String {
        switch settings.normalized().mode {
        case .daily:
            return NotificationConst.dailyBody
        case .weekly, .off:
            return NotificationConst.weeklyBody
        }
    }
}
