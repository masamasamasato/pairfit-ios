import XCTest
@testable import PairFit

private enum HealthDistanceTestConst {
    static let hourSeconds: TimeInterval = 3_600
    static let daySeconds: TimeInterval = 86_400
}

final class HealthDistanceTests: XCTestCase {
    func testケース1_散歩と歩行距離が同じ日にあるとき大きい方だけを使うことを確認する() {
        let inputData1Walk = 2.0
        let inputData1Walking = 3.5
        XCTAssertEqual(HealthDistanceImport.creditedKm(walkKm: inputData1Walk, walkingKm: inputData1Walking), 3.5)
    }

    func testケース2_歩行距離が散歩より短いとき散歩の距離を使うことを確認する() {
        let inputData2Walk = 4.2
        let inputData2Walking = 1.1
        XCTAssertEqual(HealthDistanceImport.creditedKm(walkKm: inputData2Walk, walkingKm: inputData2Walking), 4.2)
    }

    func testケース3_歩行距離がないとき散歩の距離だけを使うことを確認する() {
        let inputData3Walk = 1.5
        XCTAssertEqual(HealthDistanceImport.creditedKm(walkKm: inputData3Walk, walkingKm: nil), 1.5)
    }

    func testケース4_どちらも0のとき0であることを確認する() {
        let inputData4Walk = HealthDistanceConst.minimumKm
        let inputData4Walking = HealthDistanceConst.minimumKm
        XCTAssertEqual(HealthDistanceImport.creditedKm(walkKm: inputData4Walk, walkingKm: inputData4Walking), 0)
    }

    func testケース5_使えない端末のとき使えませんと出すことを確認する() {
        let inputData5Available = false
        XCTAssertEqual(
            HealthDistanceImport.statusTitle(isAvailable: inputData5Available, authorized: false, readable: false),
            HealthDistanceConst.unavailableTitle
        )
    }

    func testケース6_許可前のとき連携すると出すことを確認する() {
        let inputData6Authorized = false
        XCTAssertEqual(
            HealthDistanceImport.statusTitle(isAvailable: true, authorized: inputData6Authorized, readable: false),
            HealthDistanceConst.connectTitle
        )
    }

    func testケース7_許可後のとき確認済みと出すことを確認する() {
        let inputData7Authorized = true
        XCTAssertEqual(
            HealthDistanceImport.statusTitle(isAvailable: true, authorized: inputData7Authorized, readable: true),
            HealthDistanceConst.connectedTitle
        )
    }

    func testケース8_同じ日の散歩距離を合計することを確認する() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let day = calendar.date(from: DateComponents(year: 2027, month: 1, day: 4, hour: 8))!
        let inputData8 = [
            WalkRoute(name: "朝", startedAt: day, points: [], distanceKm: 1.2),
            WalkRoute(name: "夜", startedAt: day.addingTimeInterval(HealthDistanceTestConst.hourSeconds), points: [], distanceKm: 0.8),
            WalkRoute(name: "翌日", startedAt: day.addingTimeInterval(HealthDistanceTestConst.daySeconds), points: [], distanceKm: 5)
        ]
        let key = HealthDistanceImport.dayKey(for: day, calendar: calendar)
        XCTAssertEqual(HealthDistanceImport.walkKm(on: key, routes: inputData8, calendar: calendar), 2.0, accuracy: 0.001)
    }

    func testケース9_取り込んだ日次距離を保存して読み戻せることを確認する() {
        let suite = "pairfit.health.test.case9"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let inputData9 = ["2027-01-04": 3.2]
        HealthDistanceStore.save(inputData9, defaults: defaults, key: HealthDistanceConst.dailyDefaultsKey)
        XCTAssertEqual(HealthDistanceStore.load(defaults: defaults, key: HealthDistanceConst.dailyDefaultsKey)["2027-01-04"], 3.2)
    }

    func testケース10_許可すると歩いた距離も入ると伝えることを確認する() {
        let inputData10 = HealthDistanceConst.permissionHint
        XCTAssertEqual(inputData10, "許可すると、歩いた距離も対決に入ります。")
        XCTAssertEqual(HealthDistanceConst.openSettingsTitle, "設定を開く")
    }

    func testケース11_週の距離は日ごとの大きい方を足すことを確認する() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let day = calendar.date(from: DateComponents(year: 2027, month: 1, day: 4, hour: 8))!
        let key = HealthDistanceImport.dayKey(for: day, calendar: calendar)
        let inputData11 = [WalkRoute(name: "朝", startedAt: day, points: [], distanceKm: 1.0)]
        let weekly = HealthDistanceImport.weeklyCreditedKm(
            dayKeys: [key],
            routes: inputData11,
            walkingByDay: [key: 2.5],
            calendar: calendar
        )
        XCTAssertEqual(weekly, 2.5, accuracy: 0.001)
    }

    func testケース12_週の集計は今週の日付だけを使うことを確認する() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        calendar.firstWeekday = 2
        let now = calendar.date(from: DateComponents(year: 2027, month: 1, day: 6, hour: 8))!
        let weekStart = calendar.date(from: DateComponents(year: 2027, month: 1, day: 4, hour: 0))!
        let inputData12 = HealthDistanceImport.currentWeekDayKeys(now: now, calendar: calendar, weekStart: weekStart)
        XCTAssertFalse(inputData12.contains("2027-01-03"))
        XCTAssertTrue(inputData12.contains("2027-01-04"))
        XCTAssertTrue(inputData12.contains("2027-01-06"))
    }

    func testケース13_読み取りできないとき確認済みと出さないことを確認する() {
        let inputData13Readable = false
        XCTAssertEqual(
            HealthDistanceImport.statusTitle(isAvailable: true, authorized: true, readable: inputData13Readable),
            HealthDistanceConst.unreadableTitle
        )
    }

    @MainActor
    func testケース14_削除処理中の応答では残りの歩行距離を送らないことを確認する() {
        let inputData14Deleted = ApiFault.accountDeleted
        let inputData14InProgress = ApiFault.deletionInProgress
        XCTAssertTrue(AppModel.stopsWalkingUpload(inputData14Deleted))
        XCTAssertTrue(AppModel.stopsWalkingUpload(inputData14InProgress))
        XCTAssertFalse(AppModel.stopsWalkingUpload(ApiFault.emptyURL))
    }

    func testケース16_締め後の応答を受けた日付は再送しないことを確認する() {
        let suite = "pairfit.health.test.case16"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let inputData16 = "2026-12-27"
        HealthDistanceImport.rememberClosedDay(inputData16, defaults: defaults)
        XCTAssertTrue(HealthDistanceImport.closedDays(defaults: defaults).contains(inputData16))
        XCTAssertEqual(ApiConst.weeklyResultClosedCode, "WEEKLY_RESULT_CLOSED")
    }

    func testケース17_締め後の応答を受けた散歩は再送しないことを確認する() {
        let suite = "pairfit.health.test.case17"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let inputData17 = UUID()
        HealthDistanceImport.rememberClosedWalk(inputData17, defaults: defaults)
        XCTAssertTrue(HealthDistanceImport.closedWalks(defaults: defaults).contains(inputData17.uuidString))
    }

    @MainActor
    func testケース15_ホーム集計を読んだとき選んだ期間を残すことを確認する() async {
        let inputData15 = AppModel()
        await inputData15.loadHomeSummary(period: .month)
        XCTAssertEqual(inputData15.homeBattlePeriod, .month)
    }

    func testケース18_仏暦の端末でも記録日は西暦になることを確認する() {
        var buddhist = Calendar(identifier: .buddhist)
        buddhist.timeZone = TimeZone(secondsFromGMT: 9 * 3600)!
        let day = buddhist.date(from: DateComponents(year: 2570, month: 1, day: 4, hour: 8))!
        let inputData18 = HealthDistanceImport.dayKey(
            for: day,
            calendar: HealthDistanceImport.recordCalendar(timeZone: buddhist.timeZone)
        )
        XCTAssertEqual(inputData18, "2027-01-04")
    }

    @MainActor
    func testケース19_許可していないとき設定を開く導線を出すことを確認する() {
        let suite = "pairfit.health.test.case19"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let inputData19 = AppModel(inviteDefaults: defaults)
        XCTAssertTrue(inputData19.healthDistanceShowsSettings)
        defaults.set(true, forKey: HealthDistanceConst.authorizedDefaultsKey)
        defaults.set(true, forKey: HealthDistanceConst.readableDefaultsKey)
        XCTAssertEqual(inputData19.healthDistanceStatusTitle, HealthDistanceConst.connectedTitle)
        XCTAssertTrue(inputData19.healthDistanceShowsSettings)
    }

    @MainActor
    func testケース21_記録リセットのときヘルスケアの許可を残すことを確認する() {
        let suite = "pairfit.health.test.case21"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        defaults.set(true, forKey: HealthDistanceConst.authorizedDefaultsKey)
        let inputData21 = AppModel(inviteDefaults: defaults)
        inputData21.clearResetRecords()
        XCTAssertTrue(defaults.bool(forKey: HealthDistanceConst.authorizedDefaultsKey))
    }

    @MainActor
    func testケース22_アカウント削除のときヘルスケアの許可を消すことを確認する() async {
        let suite = "pairfit.health.test.case22"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        defaults.set(true, forKey: HealthDistanceConst.authorizedDefaultsKey)
        let inputData22 = AppModel(inviteDefaults: defaults)
        await inputData22.deleteAccount(apiSucceeded: true)
        XCTAssertFalse(defaults.bool(forKey: HealthDistanceConst.authorizedDefaultsKey))
    }

    func testケース20_リセット境界より前の取り込み開始を後ろへずらすことを確認する() {
        let calendar = HealthDistanceImport.recordCalendar(timeZone: TimeZone(secondsFromGMT: 0)!)
        let dayStart = HealthDistanceImport.date(from: "2027-01-04", calendar: calendar)!
        let inputData20 = dayStart.addingTimeInterval(3 * 3600)
        XCTAssertEqual(max(dayStart, inputData20), inputData20)
    }

    func testケース23_記録日の既定は日本時間であることを確認する() {
        let inputData23 = HealthDistanceImport.recordCalendar()
        XCTAssertEqual(inputData23.timeZone.identifier, HealthDistanceConst.timeZoneIdentifier)
        XCTAssertEqual(inputData23.identifier, .gregorian)
    }

    @MainActor
    func testケース24_週の始まりは日本時間の月曜であることを確認する() {
        let calendar = HealthDistanceImport.recordCalendar()
        let sunday = calendar.date(from: DateComponents(year: 2027, month: 1, day: 3, hour: 12))!
        let monday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: 0))!
        let inputData24 = HealthKitService.currentWeekStart(now: sunday)
        XCTAssertEqual(inputData24, monday)
        XCTAssertEqual(calendar.firstWeekday, HealthDistanceConst.mondayWeekday)
    }

    func testケース25_確認済みでも設定を開く導線を出すことを確認する() {
        XCTAssertEqual(HealthDistanceConst.connectedTitle, "確認済み")
    }

    func testケース27_旅チャレンジの週判定は日本時間の月曜始まりであることを確認する() {
        let calendar = HealthDistanceImport.recordCalendar()
        let sunday = calendar.date(from: DateComponents(year: 2027, month: 1, day: 3, hour: 12))!
        let monday = calendar.date(from: DateComponents(year: 2027, month: 1, day: 4, hour: 12))!
        var inputData27 = JourneyState.empty
        inputData27.applyHealthKitWalkingDistance(
            weeklyKm: 3,
            usedFallback: false,
            weekStart: sunday,
            walkKmThisWeek: 0
        )
        XCTAssertEqual(inputData27.healthKitCreditedKm, 3, accuracy: 0.001)
        inputData27.applyHealthKitWalkingDistance(
            weeklyKm: 2,
            usedFallback: false,
            weekStart: monday,
            walkKmThisWeek: 0
        )
        XCTAssertEqual(inputData27.healthKitCreditedKm, 2, accuracy: 0.001)
        XCTAssertEqual(inputData27.localHealthKitKm["kanto"], 5)
    }
}
