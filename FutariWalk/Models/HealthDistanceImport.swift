import Foundation

/// 同じ日の距離を二重に数えない。
enum HealthDistanceImport {
    /// その日の距離は、散歩記録の合計とヘルスケアの大きい方だけを使う。
    static func creditedKm(walkKm: Double, healthKm: Double?) -> Double {
        let health = healthKm ?? 0
        return max(0, max(walkKm, health))
    }

    static func roundedKm(_ km: Double) -> Double {
        (km * HealthDistanceConst.kmScale).rounded() / HealthDistanceConst.kmScale
    }

    static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = HealthDistanceConst.dayKeyFormat
        return formatter.string(from: date)
    }

    static func walkKm(on dayKey: String, routes: [WalkRoute], calendar: Calendar = .current) -> Double {
        routes
            .filter { Self.dayKey(for: $0.startedAt, calendar: calendar) == dayKey }
            .reduce(0) { $0 + $1.distanceKm }
    }

    static func statusTitle(isAvailable: Bool, authorized: Bool) -> String {
        guard isAvailable else { return HealthDistanceConst.unavailableTitle }
        return authorized ? HealthDistanceConst.connectedTitle : HealthDistanceConst.connectTitle
    }
}

enum HealthDistanceStore {
    static func load(defaults: UserDefaults = .standard) -> [String: Double] {
        defaults.dictionary(forKey: HealthDistanceConst.dailyDefaultsKey) as? [String: Double] ?? [:]
    }

    static func save(_ values: [String: Double], defaults: UserDefaults = .standard) {
        defaults.set(values, forKey: HealthDistanceConst.dailyDefaultsKey)
    }
}
