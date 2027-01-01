import XCTest
@testable import PairFit

final class WeeklyResultTests: XCTestCase {
    func testケース1_月曜0時を週の始まりにすることを確認する() {
        var calendar = WeeklyResult.mondayCalendar(timeZone: TimeZone(secondsFromGMT: 0)!)
        let monday = calendar.date(from: DateComponents(year: 2027, month: 1, day: 4, hour: 0))!
        let sunday = calendar.date(from: DateComponents(year: 2027, month: 1, day: 10, hour: 23))!
        let inputData1 = WeeklyResult.weekStart(now: sunday, calendar: calendar)
        XCTAssertEqual(inputData1, monday)
    }

    func testケース2_自分の距離が長いとき勝ちにすることを確認する() {
        let inputData2Mine = 5.0
        let inputData2Partner = 3.0
        XCTAssertEqual(WeeklyResult.kind(mineKm: inputData2Mine, partnerKm: inputData2Partner), .win)
    }

    func testケース3_相手の距離が長いとき負けにすることを確認する() {
        let inputData3Mine = 2.0
        let inputData3Partner = 4.0
        XCTAssertEqual(WeeklyResult.kind(mineKm: inputData3Mine, partnerKm: inputData3Partner), .lose)
    }

    func testケース4_距離が同じとき引き分けにすることを確認する() {
        let inputData4 = 3.5
        XCTAssertEqual(WeeklyResult.kind(mineKm: inputData4, partnerKm: inputData4), .tie)
    }

    func testケース5_その週にまだ出していないとき表示することを確認する() {
        let inputData5Shown: String? = nil
        XCTAssertTrue(WeeklyResult.shouldShow(
            hasPartner: true,
            shownWeek: inputData5Shown,
            currentWeek: "2027-01-04",
            previousMineKm: 4,
            previousPartnerKm: 3
        ))
    }

    func testケース6_同じ週にすでに出したとき表示しないことを確認する() {
        let inputData6Shown = "2027-01-04"
        XCTAssertFalse(WeeklyResult.shouldShow(
            hasPartner: true,
            shownWeek: inputData6Shown,
            currentWeek: inputData6Shown,
            previousMineKm: 4,
            previousPartnerKm: 3
        ))
    }

    func testケース7_パートナーがいないとき表示しないことを確認する() {
        let inputData7HasPartner = false
        XCTAssertFalse(WeeklyResult.shouldShow(
            hasPartner: inputData7HasPartner,
            shownWeek: nil,
            currentWeek: "2027-01-04",
            previousMineKm: 4,
            previousPartnerKm: 3
        ))
    }

    func testケース8_先週の始まりが直前の月曜0時であることを確認する() {
        let calendar = WeeklyResult.mondayCalendar(timeZone: TimeZone(secondsFromGMT: 0)!)
        let now = calendar.date(from: DateComponents(year: 2027, month: 1, day: 6, hour: 8))!
        let inputData8 = WeeklyResult.previousWeekStart(now: now, calendar: calendar)
        let expected = calendar.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: 0))!
        XCTAssertEqual(inputData8, expected)
        XCTAssertEqual(WeeklyResult.previousWeekKey(now: now, calendar: calendar), "2026-12-28")
    }

    func testケース10_ホーム集計の要求期間にlast_weekがあることを確認する() throws {
        let inputData10 = try String(contentsOf: Self.bundledOpenAPI(), encoding: .utf8)
        XCTAssertTrue(inputData10.contains("HomePeriod:"))
        XCTAssertTrue(inputData10.contains("- last_week"))
        XCTAssertTrue(inputData10.contains("$ref: '#/components/parameters/HomePeriod'"))
        XCTAssertTrue(inputData10.contains("weekly_result:"))
        XCTAssertTrue(inputData10.contains("- none"))
    }

    func testケース11_勝敗なしのとき表示しないことを確認する() {
        let inputData11 = WeeklyResultConst.resultNone
        XCTAssertNil(WeeklyResult.kind(from: inputData11))
    }

    func testケース12_未確定のとき表示しないことを確認する() {
        let inputData12: String? = nil
        XCTAssertNil(WeeklyResult.kind(from: inputData12))
    }

    func testケース13_自分が勝者のとき勝ちにすることを確認する() {
        let inputData13 = WeeklyResultConst.resultMe
        XCTAssertEqual(WeeklyResult.kind(from: inputData13), .win)
    }

    func testケース14_週の始まりを日本時間の月曜0時にすることを確認する() {
        let inputData14 = WeeklyResult.mondayCalendar()
        XCTAssertEqual(inputData14.timeZone.identifier, WeeklyResultConst.timeZoneIdentifier)
        let tokyo = WeeklyResult.mondayCalendar()
        let sundayNight = tokyo.date(from: DateComponents(year: 2027, month: 1, day: 3, hour: 23))!
        let monday = tokyo.date(from: DateComponents(year: 2027, month: 1, day: 4, hour: 0))!
        XCTAssertEqual(WeeklyResult.weekStart(now: sundayNight), tokyo.date(from: DateComponents(year: 2026, month: 12, day: 28, hour: 0)))
        XCTAssertEqual(WeeklyResult.weekStart(now: monday), monday)
    }

    func testケース15_取得の前後で週が変わったとき同じ週として扱わないことを確認する() {
        let tokyo = WeeklyResult.mondayCalendar()
        let inputData15Started = tokyo.date(from: DateComponents(year: 2027, month: 1, day: 3, hour: 23))!
        let inputData15Finished = tokyo.date(from: DateComponents(year: 2027, month: 1, day: 4, hour: 0))!
        XCTAssertFalse(WeeklyResult.isSameWeek(started: inputData15Started, finished: inputData15Finished))
        XCTAssertTrue(WeeklyResult.isSameWeek(started: inputData15Started, finished: inputData15Started))
    }

    @MainActor
    func testケース16_ペアでなくなったとき表示中の勝ち負けを閉じることを確認する() throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("weekly-unlink-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let sync = LocalCoupleSyncService(fileURL: folder.appendingPathComponent("couple-snapshot.json"))
        let store = SpotPhotoStore(directory: folder.appendingPathComponent("photos", isDirectory: true))
        let suite = "weekly-unlink-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let inputData16 = AppModel(sync: sync, photoStore: store, inviteDefaults: defaults)
        inputData16.applyPairStatus(.paired, inviteCheckID: inputData16.invitePairCheckID)
        inputData16.weeklyResultTitle = WeeklyResultConst.winTitle
        inputData16.weeklyResultDetail = "1.0 km / 0.5 km"
        inputData16.applyPairStatus(.none, inviteCheckID: inputData16.invitePairCheckID)
        XCTAssertNil(inputData16.weeklyResultTitle)
        XCTAssertNil(inputData16.weeklyResultDetail)
    }

    private static func bundledOpenAPI() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Packages/PairFitAPI/Sources/PairFitAPI/openapi.yaml")
    }

    func testケース9_初回でも先週の距離があれば表示することを確認する() {
        let inputData9Shown: String? = nil
        XCTAssertTrue(WeeklyResult.shouldShow(
            hasPartner: true,
            shownWeek: inputData9Shown,
            currentWeek: "2027-01-04",
            previousMineKm: 10.1,
            previousPartnerKm: 11.4
        ))
    }
}
