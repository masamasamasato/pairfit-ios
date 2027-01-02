import Foundation

/// 同じ日の距離を二重に数えない。
enum HealthDistanceImport {
    /// その日の距離は、散歩記録の合計と歩行距離の大きい方だけを使う。
    static func creditedKm(walkKm: Double, walkingKm: Double?) -> Double {
        let walking = walkingKm ?? 0
        return max(HealthDistanceConst.minimumKm, max(walkKm, walking))
    }

    static func roundedKm(_ km: Double) -> Double {
        (km * HealthDistanceConst.kmScale).rounded() / HealthDistanceConst.kmScale
    }

    static func recordCalendar(timeZone: TimeZone = HealthDistanceConst.timeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        calendar.locale = Locale(identifier: HealthDistanceConst.posixLocale)
        calendar.firstWeekday = HealthDistanceConst.mondayWeekday
        return calendar
    }

    static func dayKey(for date: Date, calendar: Calendar = HealthDistanceImport.recordCalendar()) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: HealthDistanceConst.posixLocale)
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = HealthDistanceConst.dayKeyFormat
        return formatter.string(from: date)
    }

    static func recentDayKeys(now: Date = Date(), calendar: Calendar = HealthDistanceImport.recordCalendar()) -> [String] {
        (0..<HealthDistanceConst.importDayCount).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: now) else { return nil }
            return dayKey(for: day, calendar: calendar)
        }
    }

    static func walkKm(on dayKey: String, routes: [WalkRoute], calendar: Calendar = HealthDistanceImport.recordCalendar()) -> Double {
        routes
            .filter { Self.dayKey(for: $0.startedAt, calendar: calendar) == dayKey }
            .reduce(0) { $0 + $1.distanceKm }
    }

    static func currentWeekDayKeys(
        now: Date = Date(),
        calendar: Calendar = HealthDistanceImport.recordCalendar(),
        weekStart: Date
    ) -> [String] {
        recentDayKeys(now: now, calendar: calendar).filter { key in
            guard let day = date(from: key, calendar: calendar) else { return false }
            return day >= calendar.startOfDay(for: weekStart)
        }
    }

    static func date(from dayKey: String, calendar: Calendar = HealthDistanceImport.recordCalendar()) -> Date? {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: HealthDistanceConst.posixLocale)
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = HealthDistanceConst.dayKeyFormat
        return formatter.date(from: dayKey)
    }

    static func weeklyCreditedKm(
        dayKeys: [String],
        routes: [WalkRoute],
        walkingByDay: [String: Double],
        calendar: Calendar = HealthDistanceImport.recordCalendar()
    ) -> Double {
        let total = dayKeys.reduce(0.0) { partial, key in
            partial + creditedKm(
                walkKm: walkKm(on: key, routes: routes, calendar: calendar),
                walkingKm: walkingByDay[key]
            )
        }
        return roundedKm(total)
    }

    static func statusTitle(isAvailable: Bool, authorized: Bool, readable: Bool) -> String {
        guard isAvailable else { return HealthDistanceConst.unavailableTitle }
        guard authorized else { return HealthDistanceConst.connectTitle }
        return readable ? HealthDistanceConst.connectedTitle : HealthDistanceConst.unreadableTitle
    }

    static func closedDays(defaults: UserDefaults) -> Set<String> {
        HealthDistanceStore.closedDays(defaults: defaults)
    }

    static func rememberClosedDay(_ day: String, defaults: UserDefaults) {
        HealthDistanceStore.rememberClosedDay(day, defaults: defaults)
    }

    static func badRequestDays(defaults: UserDefaults) -> Set<String> {
        HealthDistanceStore.badRequestDays(defaults: defaults)
    }

    static func rememberBadRequestDay(_ day: String, defaults: UserDefaults) {
        HealthDistanceStore.rememberBadRequestDay(day, defaults: defaults)
    }

    static func closedWalks(defaults: UserDefaults) -> Set<String> {
        HealthDistanceStore.closedWalks(defaults: defaults)
    }

    static func rememberClosedWalk(_ id: UUID, defaults: UserDefaults) {
        HealthDistanceStore.rememberClosedWalk(id, defaults: defaults)
    }
}

enum HealthDistanceStore {
    static func load(defaults: UserDefaults, key: String) -> [String: Double] {
        defaults.dictionary(forKey: key) as? [String: Double] ?? [:]
    }

    static func save(_ values: [String: Double], defaults: UserDefaults, key: String) {
        defaults.set(values, forKey: key)
    }

    static func clear(defaults: UserDefaults, keepAuthorization: Bool = false) {
        defaults.removeObject(forKey: HealthDistanceConst.dailyDefaultsKey)
        defaults.removeObject(forKey: HealthDistanceConst.legacyManualDefaultsKey)
        if !keepAuthorization {
            defaults.removeObject(forKey: HealthDistanceConst.authorizedDefaultsKey)
        }
        defaults.removeObject(forKey: HealthDistanceConst.readableDefaultsKey)
        defaults.removeObject(forKey: HealthDistanceConst.backgroundPendingKey)
        defaults.removeObject(forKey: HealthDistanceConst.closedDayDefaultsKey)
        defaults.removeObject(forKey: HealthDistanceConst.closedWalkDefaultsKey)
        defaults.removeObject(forKey: HealthDistanceConst.badRequestDayDefaultsKey)
    }

    static func closedDays(defaults: UserDefaults) -> Set<String> {
        Set(defaults.stringArray(forKey: HealthDistanceConst.closedDayDefaultsKey) ?? [])
    }

    static func rememberClosedDay(_ day: String, defaults: UserDefaults) {
        var days = closedDays(defaults: defaults)
        days.insert(day)
        defaults.set(Array(days), forKey: HealthDistanceConst.closedDayDefaultsKey)
    }

    static func badRequestDays(defaults: UserDefaults) -> Set<String> {
        Set(defaults.stringArray(forKey: HealthDistanceConst.badRequestDayDefaultsKey) ?? [])
    }

    static func rememberBadRequestDay(_ day: String, defaults: UserDefaults) {
        var days = badRequestDays(defaults: defaults)
        days.insert(day)
        defaults.set(Array(days), forKey: HealthDistanceConst.badRequestDayDefaultsKey)
    }

    static func closedWalks(defaults: UserDefaults) -> Set<String> {
        Set(defaults.stringArray(forKey: HealthDistanceConst.closedWalkDefaultsKey) ?? [])
    }

    static func rememberClosedWalk(_ id: UUID, defaults: UserDefaults) {
        var ids = closedWalks(defaults: defaults)
        ids.insert(id.uuidString)
        defaults.set(Array(ids), forKey: HealthDistanceConst.closedWalkDefaultsKey)
    }
}
