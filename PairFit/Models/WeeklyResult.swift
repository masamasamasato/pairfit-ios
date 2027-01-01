import Foundation

enum WeeklyResultKind: Equatable {
    case win
    case lose
    case tie
}

enum WeeklyResult {
    static func weekStart(now: Date, calendar: Calendar = WeeklyResult.mondayCalendar()) -> Date {
        let startOfDay = calendar.startOfDay(for: now)
        let weekday = calendar.component(.weekday, from: startOfDay)
        let daysFromMonday = (weekday - WeeklyResultConst.mondayWeekday + WeeklyResultConst.daysInWeek) % WeeklyResultConst.daysInWeek
        return calendar.date(byAdding: .day, value: -daysFromMonday, to: startOfDay) ?? startOfDay
    }

    static func previousWeekStart(now: Date, calendar: Calendar = WeeklyResult.mondayCalendar()) -> Date {
        let current = weekStart(now: now, calendar: calendar)
        return calendar.date(byAdding: .day, value: -WeeklyResultConst.daysInWeek, to: current) ?? current
    }

    static func previousWeekKey(now: Date, calendar: Calendar = WeeklyResult.mondayCalendar()) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: previousWeekStart(now: now, calendar: calendar))
    }

    static func weekKey(now: Date, calendar: Calendar = WeeklyResult.mondayCalendar()) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: weekStart(now: now, calendar: calendar))
    }

    static func mondayCalendar(timeZone: TimeZone = WeeklyResultConst.timeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        calendar.firstWeekday = WeeklyResultConst.mondayWeekday
        return calendar
    }

    static func kind(mineKm: Double, partnerKm: Double) -> WeeklyResultKind {
        if mineKm > partnerKm { return .win }
        if mineKm < partnerKm { return .lose }
        return .tie
    }

    static func kind(from weeklyResult: String?) -> WeeklyResultKind? {
        switch weeklyResult {
        case WeeklyResultConst.resultMe:
            return .win
        case WeeklyResultConst.resultPartner:
            return .lose
        case WeeklyResultConst.resultTie:
            return .tie
        default:
            return nil
        }
    }

    static func resultValue(mineKm: Double, partnerKm: Double) -> String {
        switch kind(mineKm: mineKm, partnerKm: partnerKm) {
        case .win:
            return WeeklyResultConst.resultMe
        case .lose:
            return WeeklyResultConst.resultPartner
        case .tie:
            return WeeklyResultConst.resultTie
        }
    }

    static func distanceDetail(mine: Double, partner: Double) -> String {
        WeeklyResultConst.mineDistancePrefix
            + String(format: WeeklyResultConst.kmFormat, mine)
            + WeeklyResultConst.distanceSeparator
            + WeeklyResultConst.partnerDistancePrefix
            + String(format: WeeklyResultConst.kmFormat, partner)
    }

    static func title(for kind: WeeklyResultKind) -> String {
        switch kind {
        case .win: return WeeklyResultConst.winTitle
        case .lose: return WeeklyResultConst.loseTitle
        case .tie: return WeeklyResultConst.tieTitle
        }
    }

    static func isSameWeek(started: Date, finished: Date, calendar: Calendar = WeeklyResult.mondayCalendar()) -> Bool {
        weekKey(now: started, calendar: calendar) == weekKey(now: finished, calendar: calendar)
    }

    static func shouldShow(
        hasPartner: Bool,
        shownWeek: String?,
        currentWeek: String,
        previousMineKm: Double?,
        previousPartnerKm: Double?
    ) -> Bool {
        guard hasPartner else { return false }
        guard shownWeek != currentWeek else { return false }
        guard previousMineKm != nil, previousPartnerKm != nil else { return false }
        return true
    }
}
