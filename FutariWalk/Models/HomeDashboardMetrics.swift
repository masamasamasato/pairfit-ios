import Foundation

struct WeeklyWeightComparison: Equatable {
    var myDeltaKg: Double?
    var partnerDeltaKg: Double?

    var myText: String { Self.deltaText(myDeltaKg) }
    var partnerText: String { Self.deltaText(partnerDeltaKg) }

    var myLossKg: Double { Self.lossKg(myDeltaKg) }
    var partnerLossKg: Double { Self.lossKg(partnerDeltaKg) }

    var leadKg: Double? {
        guard let myDeltaKg, let partnerDeltaKg else { return nil }
        return HomeDashboardMetrics.weightLeadKg(myDelta: myDeltaKg, partnerDelta: partnerDeltaKg)
    }

    var leadBadgeText: String {
        HomeDashboardMetrics.weightLeadBadgeText(myDelta: myDeltaKg, partnerDelta: partnerDeltaKg)
    }

    static func deltaText(_ delta: Double?) -> String {
        guard let delta else { return "—" }
        return PrivacySharing.formatDelta(delta)
    }

    static func lossKg(_ delta: Double?) -> Double {
        guard let delta else { return 0 }
        return max(0, PrivacySharing.roundedTenth(-delta))
    }
}

struct PairJourneyStop: Equatable, Identifiable {
    var id: String
    var name: String
    var distanceKm: Double
}

struct PairJourneySnapshot: Equatable {
    var courseID: JourneyCourseID
    var courseTitle: String
    var stops: [PairJourneyStop]
    var myDistanceKm: Double
    var partnerDistanceKm: Double
    var gapKm: Double
    var myPlaceText: String
    var partnerPlaceText: String
    var myTrackRatio: Double
    var partnerTrackRatio: Double

    var gapText: String {
        String(format: "差 %.1f km", gapKm)
    }

    func partnerGapSummary(partnerName: String) -> String {
        let parts = partnerGapParts(partnerName: partnerName)
        return parts.name + parts.suffix
    }

    func partnerGapParts(partnerName: String) -> (name: String, suffix: String) {
        (
            ProfileIdentity.resolvedPartnerName(partnerName),
            String(format: "と %.1f km 差", gapKm)
        )
    }

    /// 旅画面の差分見出し。表示名が空なら「相手との差」。
    func partnerGapTitle(partnerName: String) -> String {
        let parts = partnerGapTitleParts(partnerName: partnerName)
        return parts.name + parts.suffix
    }

    func partnerGapTitleParts(partnerName: String) -> (name: String, suffix: String) {
        (ProfileIdentity.resolvedPartnerName(partnerName), "との差")
    }
}

enum HomeBattlePeriod: String, CaseIterable, Identifiable {
    case week
    case month
    case start

    var id: String { rawValue }

    var title: String {
        switch self {
        case .week: return "先週比"
        case .month: return "先月比"
        case .start: return "スタート比"
        }
    }
}

enum HomeDashboardMetrics {
    /// 先週比の基準にする、少なくともこの日数より前の記録。
    static let weeklyBaselineMinimumAgeDays = 6
    static let weeklyBaselineTargetDays = 7

    static func weeklyDeltaKg(
        currentKg: Double,
        logs: [WeightLog],
        now: Date = Date()
    ) -> Double? {
        guard let baseline = weeklyBaselineKg(logs: logs, now: now) else { return nil }
        return PrivacySharing.roundedTenth(currentKg - baseline)
    }

    static func weeklyBaselineKg(logs: [WeightLog], now: Date = Date()) -> Double? {
        let minimumAge = TimeInterval(weeklyBaselineMinimumAgeDays * 24 * 60 * 60)
        let target = now.addingTimeInterval(-TimeInterval(weeklyBaselineTargetDays * 24 * 60 * 60))
        let candidates = logs.filter { now.timeIntervalSince($0.date) >= minimumAge }
        guard let closest = candidates.min(by: {
            abs($0.date.timeIntervalSince(target)) < abs($1.date.timeIntervalSince(target))
        }) else {
            return nil
        }
        return closest.weightKg
    }

    static func weeklyComparison(
        myCurrentKg: Double,
        myLogs: [WeightLog],
        partnerCurrentKg: Double,
        partnerLogs: [WeightLog],
        myPrivacy: PrivacyLevel,
        partnerPrivacy: PrivacyLevel,
        now: Date = Date()
    ) -> WeeklyWeightComparison {
        comparison(
            period: .week,
            myCurrentKg: myCurrentKg,
            myLogs: myLogs,
            partnerCurrentKg: partnerCurrentKg,
            partnerLogs: partnerLogs,
            myPrivacy: myPrivacy,
            partnerPrivacy: partnerPrivacy,
            now: now
        )
    }

    static func comparison(
        period: HomeBattlePeriod,
        myCurrentKg: Double,
        myLogs: [WeightLog],
        partnerCurrentKg: Double,
        partnerLogs: [WeightLog],
        myPrivacy: PrivacyLevel,
        partnerPrivacy: PrivacyLevel,
        myStartKg: Double,
        partnerStartKg: Double,
        now: Date = Date()
    ) -> WeeklyWeightComparison {
        let myDelta = myPrivacy == .hidden
            ? nil
            : deltaKg(period: period, currentKg: myCurrentKg, logs: myLogs, startKg: myStartKg, now: now)
        let partnerDelta = partnerPrivacy == .hidden
            ? nil
            : deltaKg(period: period, currentKg: partnerCurrentKg, logs: partnerLogs, startKg: partnerStartKg, now: now)
        return WeeklyWeightComparison(
            myDeltaKg: myDelta,
            partnerDeltaKg: partnerDelta
        )
    }

    static func comparison(
        period: HomeBattlePeriod,
        myCurrentKg: Double,
        myLogs: [WeightLog],
        partnerCurrentKg: Double,
        partnerLogs: [WeightLog],
        myPrivacy: PrivacyLevel,
        partnerPrivacy: PrivacyLevel,
        now: Date = Date()
    ) -> WeeklyWeightComparison {
        comparison(
            period: period,
            myCurrentKg: myCurrentKg,
            myLogs: myLogs,
            partnerCurrentKg: partnerCurrentKg,
            partnerLogs: partnerLogs,
            myPrivacy: myPrivacy,
            partnerPrivacy: partnerPrivacy,
            myStartKg: myCurrentKg,
            partnerStartKg: partnerCurrentKg,
            now: now
        )
    }

    static let monthlyBaselineMinimumAgeDays = 25
    static let monthlyBaselineTargetDays = 30

    static func deltaKg(
        period: HomeBattlePeriod,
        currentKg: Double,
        logs: [WeightLog],
        startKg: Double,
        now: Date = Date()
    ) -> Double? {
        guard let baseline = baselineKg(period: period, logs: logs, startKg: startKg, now: now) else {
            return nil
        }
        return PrivacySharing.roundedTenth(currentKg - baseline)
    }

    static func baselineKg(
        period: HomeBattlePeriod,
        logs: [WeightLog],
        startKg: Double,
        now: Date = Date()
    ) -> Double? {
        switch period {
        case .week:
            return weeklyBaselineKg(logs: logs, now: now)
        case .month:
            return agedBaselineKg(
                logs: logs,
                now: now,
                minimumAgeDays: monthlyBaselineMinimumAgeDays,
                targetDays: monthlyBaselineTargetDays
            )
        case .start:
            return startBaselineKg(logs: logs, startKg: startKg)
        }
    }

    static func agedBaselineKg(
        logs: [WeightLog],
        now: Date,
        minimumAgeDays: Int,
        targetDays: Int
    ) -> Double? {
        let minimumAge = TimeInterval(minimumAgeDays * 24 * 60 * 60)
        let target = now.addingTimeInterval(-TimeInterval(targetDays * 24 * 60 * 60))
        let candidates = logs.filter { now.timeIntervalSince($0.date) >= minimumAge }
        guard let closest = candidates.min(by: {
            abs($0.date.timeIntervalSince(target)) < abs($1.date.timeIntervalSince(target))
        }) else {
            return nil
        }
        return closest.weightKg
    }

    static func startBaselineKg(logs: [WeightLog], startKg: Double) -> Double? {
        if let oldest = logs.min(by: { $0.date < $1.date }) {
            return oldest.weightKg
        }
        return startKg
    }

    /// 減量幅の差。正なら自分がより多く減らせている。
    static func weightLeadKg(myDelta: Double, partnerDelta: Double) -> Double {
        PrivacySharing.roundedTenth(partnerDelta - myDelta)
    }

    static func weightLeadBadgeText(myDelta: Double?, partnerDelta: Double?) -> String {
        guard let myDelta, let partnerDelta else { return "—" }
        let lead = weightLeadKg(myDelta: myDelta, partnerDelta: partnerDelta)
        if lead > 0 {
            return String(format: "%.1f kg リード", lead)
        }
        if lead < 0 {
            return String(format: "あと %.1f kg", abs(lead))
        }
        return "同点"
    }

    /// ホームの体重リード。先行している人の表示名を付ける。
    static func namedWeightLeadBadgeText(
        myDelta: Double?,
        partnerDelta: Double?,
        myName: String,
        partnerName: String
    ) -> String {
        let parts = namedWeightLeadParts(
            myDelta: myDelta,
            partnerDelta: partnerDelta,
            myName: myName,
            partnerName: partnerName
        )
        return (parts.name ?? "") + parts.suffix
    }

    static func namedWeightLeadParts(
        myDelta: Double?,
        partnerDelta: Double?,
        myName: String,
        partnerName: String
    ) -> (name: String?, suffix: String) {
        guard let myDelta, let partnerDelta else { return (nil, "—") }
        let lead = weightLeadKg(myDelta: myDelta, partnerDelta: partnerDelta)
        if lead > 0 {
            return (ProfileIdentity.resolvedDisplayName(myName), String(format: "が %.1f kg リード", lead))
        }
        if lead < 0 {
            return (ProfileIdentity.resolvedPartnerName(partnerName), String(format: "が %.1f kg リード", abs(lead)))
        }
        return (nil, "同点")
    }

    /// ホームの旅チャレンジカードは、挑戦中コースの距離と現在地だけを見る。
    static func pairJourney(snapshot: CoupleSnapshot) -> PairJourneySnapshot {
        let course = JourneyCatalog.course(snapshot.journey.selectedCourseID)
        return pairJourney(
            course: course,
            myDistanceKm: snapshot.journey.distance(for: course.id),
            partnerDistanceKm: snapshot.partner.journeyDistance(for: course.id)
        )
    }

    static func pairJourney(
        course: JourneyCourse,
        myDistanceKm: Double,
        partnerDistanceKm: Double
    ) -> PairJourneySnapshot {
        let myKm = course.clampedDistance(myDistanceKm)
        let partnerKm = course.clampedDistance(partnerDistanceKm)
        let stops = visibleStops(course: course, myDistanceKm: myKm, partnerDistanceKm: partnerKm)
        return PairJourneySnapshot(
            courseID: course.id,
            courseTitle: course.title,
            stops: stops,
            myDistanceKm: myKm,
            partnerDistanceKm: partnerKm,
            gapKm: PrivacySharing.roundedTenth(abs(partnerKm - myKm)),
            myPlaceText: placeText(course: course, distanceKm: myKm),
            partnerPlaceText: placeText(course: course, distanceKm: partnerKm),
            myTrackRatio: trackRatio(distanceKm: myKm, stops: stops),
            partnerTrackRatio: trackRatio(distanceKm: partnerKm, stops: stops)
        )
    }

    static func placeText(course: JourneyCourse, distanceKm: Double) -> String {
        let km = course.clampedDistance(distanceKm)
        if km <= 0.05 {
            return course.checkpoints.first?.name ?? course.title
        }
        if let next = course.nextCheckpoint(distanceKm: km) {
            let remaining = course.remainingToNextKm(distanceKm: km)
            if remaining <= 4.0 {
                return "\(next.name)手前"
            }
            let previous = course.reachedCheckpoints(distanceKm: km).last?.name
                ?? course.checkpoints.first?.name
                ?? ""
            return "\(previous)→\(next.name)"
        }
        return course.checkpoints.last?.name ?? "ゴール"
    }

    static func visibleStops(
        course: JourneyCourse,
        myDistanceKm: Double,
        partnerDistanceKm: Double
    ) -> [PairJourneyStop] {
        let farthest = max(course.clampedDistance(myDistanceKm), course.clampedDistance(partnerDistanceKm))
        let checkpoints = course.checkpoints
        guard !checkpoints.isEmpty else { return [] }

        let lastReachedIndex = checkpoints.lastIndex { farthest + 1e-9 >= $0.distanceKm } ?? 0
        let endIndex = min(checkpoints.count - 1, max(3, lastReachedIndex + 2))
        return checkpoints.prefix(endIndex + 1).map {
            PairJourneyStop(id: $0.id, name: $0.name, distanceKm: $0.distanceKm)
        }
    }

    static func trackRatio(distanceKm: Double, stops: [PairJourneyStop]) -> Double {
        guard stops.count >= 2 else { return 0 }
        if distanceKm <= stops[0].distanceKm { return 0 }
        if distanceKm >= stops[stops.count - 1].distanceKm { return 1 }

        for index in 0..<(stops.count - 1) {
            let start = stops[index]
            let end = stops[index + 1]
            if distanceKm <= end.distanceKm + 1e-9 {
                let span = end.distanceKm - start.distanceKm
                let t = span > 0 ? (distanceKm - start.distanceKm) / span : 0
                return (Double(index) + min(max(t, 0), 1)) / Double(stops.count - 1)
            }
        }
        return 1
    }

    static let weekdayLabels = ["月", "火", "水", "木", "金", "土", "日"]

    static func mondayCalendar(_ calendar: Calendar = .current) -> Calendar {
        var calendar = calendar
        calendar.firstWeekday = 2
        return calendar
    }

    static func mondayWeekDays(containing now: Date, calendar: Calendar = .current) -> [Date] {
        let calendar = mondayCalendar(calendar)
        let start = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now))
            ?? calendar.startOfDay(for: now)
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    static func weekdayIndex(for date: Date, calendar: Calendar = .current) -> Int {
        let calendar = mondayCalendar(calendar)
        let weekday = calendar.component(.weekday, from: date)
        return (weekday + 5) % 7
    }

    static func typographicNumber(_ value: Double, fractionDigits: Int = 1) -> String {
        let rounded = fractionDigits == 0 ? value.rounded() : roundedTenth(value)
        let formatter = String(format: "%.\(fractionDigits)f", abs(rounded))
        if rounded < 0 { return "−\(formatter)" }
        if rounded > 0 && fractionDigits == 1 && value > 0 { return formatter }
        return rounded == 0 ? (fractionDigits == 0 ? "0" : "0.0") : formatter
    }

    static func weightTrendSeries(
        currentKg: Double,
        logs: [WeightLog],
        privacy: PrivacyLevel,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [Double?] {
        weightTrendSeries(
            period: .week,
            currentKg: currentKg,
            logs: logs,
            privacy: privacy,
            startKg: currentKg,
            now: now,
            calendar: calendar
        )
    }

    static func weightTrendSeries(
        period: HomeBattlePeriod,
        currentKg: Double,
        logs: [WeightLog],
        privacy: PrivacyLevel,
        startKg: Double,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [Double?] {
        let sampleDays = trendSampleDays(period: period, logs: logs, now: now, calendar: calendar)
        guard privacy != .hidden, let baseline = baselineKg(period: period, logs: logs, startKg: startKg, now: now) else {
            return Array(repeating: nil, count: sampleDays.count)
        }
        let calendar = mondayCalendar(calendar)
        let today = calendar.startOfDay(for: now)
        var carried = baseline
        return sampleDays.map { day in
            let dayStart = calendar.startOfDay(for: day)
            guard dayStart <= today else { return nil }
            if let weight = weightKg(on: dayStart, logs: logs, currentKg: currentKg, now: now, calendar: calendar) {
                carried = weight
            }
            return roundedTenth(carried - baseline)
        }
    }

    static func distanceTrendSeries(
        weeklyKm: Double,
        routes: [WalkRoute],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [Double?] {
        distanceTrendSeries(
            period: .week,
            totalKm: weeklyKm,
            weeklyKm: weeklyKm,
            routes: routes,
            now: now,
            calendar: calendar
        )
    }

    static func distanceTrendSeries(
        period: HomeBattlePeriod,
        totalKm: Double,
        weeklyKm: Double,
        routes: [WalkRoute],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [Double?] {
        if period == .week {
            let calendar = mondayCalendar(calendar)
            let days = mondayWeekDays(containing: now, calendar: calendar)
            let todayIndex = weekdayIndex(for: now, calendar: calendar)
            let daily = days.map { day -> Double in
                routes
                    .filter { calendar.isDate($0.startedAt, inSameDayAs: day) }
                    .reduce(0) { $0 + $1.distanceKm }
            }
            let logged = daily.prefix(todayIndex + 1).reduce(0, +)
            let source: [Double]
            if logged > 0.05 {
                var running = 0.0
                var cumulative = daily.map { value -> Double in
                    running += value
                    return running
                }
                let end = cumulative[todayIndex]
                if end > 0, abs(end - weeklyKm) > 0.05 {
                    let scale = weeklyKm / end
                    cumulative = cumulative.map { $0 * scale }
                }
                source = cumulative
            } else {
                source = demoCumulativeDistance(total: weeklyKm, throughDayIndex: todayIndex)
            }
            return source.enumerated().map { index, value in
                index <= todayIndex ? roundedTenth(value) : nil
            }
        }

        let sampleDays = trendSampleDays(period: period, logs: [], now: now, calendar: calendar)
        let calendar = mondayCalendar(calendar)
        let start = sampleDays.first.map { calendar.startOfDay(for: $0) } ?? calendar.startOfDay(for: now)
        let end = calendar.startOfDay(for: now)
        let span = max(end.timeIntervalSince(start), 1)
        return sampleDays.enumerated().map { index, _ in
            let ratio = sampleDays.count == 1 ? 1 : Double(index) / Double(sampleDays.count - 1)
            let through = start.addingTimeInterval(span * ratio)
            let logged = routes
                .filter { $0.startedAt >= start && $0.startedAt <= through.addingTimeInterval(24 * 60 * 60) }
                .reduce(0) { $0 + $1.distanceKm }
            if logged > 0.05, index == sampleDays.count - 1 {
                return roundedTenth(totalKm)
            }
            if logged > 0.05 {
                return roundedTenth(min(totalKm, max(logged, totalKm * ratio)))
            }
            return roundedTenth(totalKm * ratio)
        }
    }

    static func trendSampleDays(
        period: HomeBattlePeriod,
        logs: [WeightLog],
        now: Date,
        calendar: Calendar = .current
    ) -> [Date] {
        let calendar = mondayCalendar(calendar)
        switch period {
        case .week:
            return mondayWeekDays(containing: now, calendar: calendar)
        case .month:
            return (0..<5).compactMap { index in
                calendar.date(byAdding: .day, value: -28 + index * 7, to: calendar.startOfDay(for: now))
            }
        case .start:
            let start = logs.min(by: { $0.date < $1.date })?.date
                ?? calendar.date(byAdding: .day, value: -56, to: now)
                ?? now
            let startDay = calendar.startOfDay(for: start)
            let endDay = calendar.startOfDay(for: now)
            let span = max(endDay.timeIntervalSince(startDay), 1)
            return (0..<5).map { index in
                startDay.addingTimeInterval(span * Double(index) / 4)
            }
        }
    }

    static func trendAxisLabels(
        period: HomeBattlePeriod,
        logs: [WeightLog],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [String] {
        switch period {
        case .week:
            return weekdayLabels
        case .month:
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "ja_JP")
            formatter.dateFormat = "M/d"
            return trendSampleDays(period: period, logs: logs, now: now, calendar: calendar).map {
                formatter.string(from: $0)
            }
        case .start:
            let calendar = mondayCalendar(calendar)
            let days = trendSampleDays(period: period, logs: logs, now: now, calendar: calendar)
            return days.enumerated().map { index, day in
                let month = calendar.component(.month, from: day)
                let previousMonth = index == 0
                    ? nil
                    : calendar.component(.month, from: days[index - 1])
                if index == 0 || month != previousMonth {
                    return "\(month)月"
                }
                return "\(calendar.component(.day, from: day))日"
            }
        }
    }

    static func trendHighlightedIndex(
        period: HomeBattlePeriod,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Int {
        switch period {
        case .week:
            return weekdayIndex(for: now, calendar: calendar)
        case .month, .start:
            return 4
        }
    }

    static func distanceKm(
        period: HomeBattlePeriod,
        weeklyKm: Double,
        monthlyKm: Double,
        lifetimeKm: Double,
        routes: [WalkRoute],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Double {
        let calendar = mondayCalendar(calendar)
        let weekStart = calendar.date(
            from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now)
        ) ?? now
        let monthStart = calendar.date(byAdding: .day, value: -30, to: now) ?? now
        let olderThanWeek = routes.filter { $0.startedAt < weekStart }
        let monthRoutes = olderThanWeek
            .filter { $0.startedAt >= monthStart }
            .reduce(0) { $0 + $1.distanceKm }
        let allOlder = olderThanWeek.reduce(0) { $0 + $1.distanceKm }
        let computedMonth = PrivacySharing.roundedTenth(weeklyKm + monthRoutes)
        let computedStart = PrivacySharing.roundedTenth(weeklyKm + allOlder)
        switch period {
        case .week:
            return PrivacySharing.roundedTenth(weeklyKm)
        case .month:
            return max(monthlyKm, computedMonth, weeklyKm)
        case .start:
            return max(lifetimeKm, computedStart, monthlyKm, weeklyKm)
        }
    }

    static func demoCumulativeDistance(total: Double, throughDayIndex: Int) -> [Double] {
        let shape = [0.0, 0.16, 0.32, 0.48, 0.66, 0.84, 1.0]
        let clampedIndex = min(max(throughDayIndex, 0), 6)
        if clampedIndex == 0 {
            return (0..<7).map { $0 == 0 ? total : 0 }
        }
        let endFraction = shape[clampedIndex]
        return shape.enumerated().map { index, fraction in
            guard index <= clampedIndex, endFraction > 0 else { return 0 }
            return total * (fraction / endFraction)
        }
    }

    static func demoHistoryWeightLogs(
        now: Date,
        startKg: Double,
        monthKg: Double,
        weekKg: Double,
        calendar: Calendar = .current
    ) -> [WeightLog] {
        [
            WeightLog(date: calendar.date(byAdding: .day, value: -56, to: now) ?? now, weightKg: startKg),
            WeightLog(date: calendar.date(byAdding: .day, value: -30, to: now) ?? now, weightKg: monthKg),
            WeightLog(date: calendar.date(byAdding: .day, value: -7, to: now) ?? now, weightKg: weekKg)
        ]
    }

    static func demoWeekWeightLogs(
        now: Date,
        baselineKg: Double,
        currentKg: Double,
        calendar: Calendar = .current
    ) -> [WeightLog] {
        let calendar = mondayCalendar(calendar)
        let days = mondayWeekDays(containing: now, calendar: calendar)
        let today = calendar.startOfDay(for: now)
        let elapsed = days.filter { calendar.startOfDay(for: $0) <= today }
        guard !elapsed.isEmpty else { return [] }
        return elapsed.enumerated().map { index, day in
            let t = elapsed.count == 1 ? 1 : Double(index) / Double(elapsed.count - 1)
            let kg = baselineKg + (currentKg - baselineKg) * t
            let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
            return WeightLog(date: noon, weightKg: kg)
        }
    }

    private static func roundedTenth(_ value: Double) -> Double {
        PrivacySharing.roundedTenth(value)
    }

    private static func weightKg(
        on day: Date,
        logs: [WeightLog],
        currentKg: Double,
        now: Date,
        calendar: Calendar
    ) -> Double? {
        if calendar.isDate(day, inSameDayAs: now) {
            return currentKg
        }
        let end = calendar.date(byAdding: .day, value: 1, to: day) ?? day
        return logs
            .filter { $0.date < end }
            .max(by: { $0.date < $1.date })?
            .weightKg
    }

    static func pairCoordinates(
        course: JourneyCourse,
        myDistanceKm: Double,
        partnerDistanceKm: Double
    ) -> (mine: GeoPoint, partner: GeoPoint) {
        (
            course.position(at: myDistanceKm),
            course.position(at: partnerDistanceKm)
        )
    }
}

enum HomeJourneyPreviewLayout {
    static let mapHeight: CGFloat = 168
    static let mapCornerRadius: CGFloat = 16
    static let cardCornerRadius: CGFloat = 20
    static let cardTitle = "旅チャレンジ"
    static func linkTitle(myName: String, partnerName: String, showsPartner: Bool) -> String {
        let me = ProfileIdentity.resolvedDisplayName(myName)
        if showsPartner {
            let partner = ProfileIdentity.resolvedPartnerName(partnerName)
            return "マップで\(me)と\(partner)の現在地を見る"
        }
        return "マップで\(me)の現在地を見る"
    }
    static let allCoursesTitle = "すべてのコースを見る"
    static let scrollBottomInset: CGFloat = 56
}

enum HomePairLayout {
    static let horizontalInset: CGFloat = 8
    static let pairSpacing: CGFloat = 4
    static let labelBlockHeight: CGFloat = 56
    static let minimumAvatarSide: CGFloat = 148
    static let maximumAvatarSide: CGFloat = 210
    /// アバターキャンバス内の人物を大きく見せる倍率。値は AvatarPlaybackConst。
    static var figureScale: CGFloat { AvatarPlaybackConst.figureScale }
    /// 上端クロップ。新しい静止画では 0。
    static var figureTopCropRatio: CGFloat { AvatarPlaybackConst.figureTopCropRatio }
    /// 下端クロップ。表示高さ 97.5% の残り。
    static var figureBottomCropRatio: CGFloat {
        1 - AvatarPlaybackConst.figureVisibleHeightRatio - figureTopCropRatio
    }

    /// 正方形のアバターを、2人並びで画面幅いっぱいに近い大きさにする。
    static func avatarSide(availableWidth: CGFloat) -> CGFloat {
        let content = max(availableWidth - horizontalInset * 2, 0)
        let side = (content - pairSpacing) / 2
        return min(max(side, minimumAvatarSide), maximumAvatarSide)
    }

    static func figureCanvasSide(columnWidth: CGFloat) -> CGFloat {
        columnWidth * figureScale
    }

    static func figureVisibleHeight(columnWidth: CGFloat) -> CGFloat {
        let canvas = figureCanvasSide(columnWidth: columnWidth)
        return canvas * AvatarPlaybackConst.figureVisibleHeightRatio
    }
}
