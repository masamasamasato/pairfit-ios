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
        XCTAssertTrue(inputData10.contains("月曜 12:00"))
        XCTAssertTrue(inputData10.contains("WEEKLY_RESULT_CUTOFF"))
        XCTAssertTrue(inputData10.contains("null のあいだ勝ち負けのポップアップを出さない"))
        XCTAssertTrue(inputData10.contains("lead.distance.leader を null"))
        XCTAssertTrue(inputData10.contains("月曜に歩かず距離が送られない人がいるペア"))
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

    @MainActor
    func testケース17_勝敗なしの応答では表示せず表示済みにもしないことを確認する() async throws {
        let suite = "weekly-none-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let inputData17 = try Self.makeAPIModel(defaults: defaults)
        inputData17.applyPairStatus(.paired, inviteCheckID: inputData17.invitePairCheckID)
        WeeklyResultURLProtocol.handler = { _ in
            (200, Self.summaryJSON(weeklyResult: WeeklyResultConst.resultNone))
        }
        await inputData17.prepareWeeklyResult(now: Self.mondayMorning())
        XCTAssertNil(inputData17.weeklyResultTitle)
        XCTAssertNil(defaults.string(forKey: WeeklyResultConst.shownWeekDefaultsKey))
    }

    @MainActor
    func testケース18_未確定の応答では表示せず表示済みにもしないことを確認する() async throws {
        let suite = "weekly-null-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let inputData18 = try Self.makeAPIModel(defaults: defaults)
        inputData18.applyPairStatus(.paired, inviteCheckID: inputData18.invitePairCheckID)
        WeeklyResultURLProtocol.handler = { _ in
            (200, Self.summaryJSON(weeklyResult: nil))
        }
        await inputData18.prepareWeeklyResult(now: Self.mondayMorning())
        XCTAssertNil(inputData18.weeklyResultTitle)
        XCTAssertNil(defaults.string(forKey: WeeklyResultConst.shownWeekDefaultsKey))
    }

    @MainActor
    func testケース19_勝ちの応答では表示してその週を表示済みにすることを確認する() async throws {
        let suite = "weekly-win-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let inputData19 = try Self.makeAPIModel(defaults: defaults)
        inputData19.applyPairStatus(.paired, inviteCheckID: inputData19.invitePairCheckID)
        let now = Self.mondayMorning()
        WeeklyResultURLProtocol.handler = { _ in
            (200, Self.summaryJSON(weeklyResult: WeeklyResultConst.resultMe))
        }
        await inputData19.prepareWeeklyResult(now: now)
        XCTAssertEqual(inputData19.weeklyResultTitle, WeeklyResultConst.winTitle)
        XCTAssertEqual(inputData19.weeklyResultDetail, "自分 10.1 km ／ 相手 11.4 km")
        XCTAssertEqual(defaults.string(forKey: WeeklyResultConst.shownWeekDefaultsKey), WeeklyResult.weekKey(now: now))
    }

    func testケース26_勝ち負けの距離に自分と相手を書くことを確認する() {
        let inputData26 = WeeklyResult.distanceDetail(mine: 4.2, partner: 3.1)
        XCTAssertEqual(inputData26, "自分 4.2 km ／ 相手 3.1 km")
    }

    @MainActor
    func testケース20_取得中にペアでなくなったとき表示せず表示済みにもしないことを確認する() async throws {
        let suite = "weekly-unlink-fetch-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let inputData20 = try Self.makeAPIModel(defaults: defaults)
        inputData20.applyPairStatus(.paired, inviteCheckID: inputData20.invitePairCheckID)
        let hold = WeeklyResultResponseHold()
        WeeklyResultURLProtocol.handler = { _ in
            hold.waitUntilOpen()
            return (200, Self.summaryJSON(weeklyResult: WeeklyResultConst.resultMe))
        }
        async let prepared: Void = inputData20.prepareWeeklyResult(now: Self.mondayMorning())
        for _ in 0..<50 where WeeklyResultURLProtocol.records.isEmpty {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        inputData20.applyPairStatus(.none, inviteCheckID: inputData20.invitePairCheckID)
        hold.open()
        await prepared
        XCTAssertNil(inputData20.weeklyResultTitle)
        XCTAssertNil(defaults.string(forKey: WeeklyResultConst.shownWeekDefaultsKey))
    }

    @MainActor
    func testケース21_取得中に週が変わったとき表示せず表示済みにもしないことを確認する() async throws {
        let suite = "weekly-boundary-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let inputData21 = try Self.makeAPIModel(defaults: defaults)
        inputData21.applyPairStatus(.paired, inviteCheckID: inputData21.invitePairCheckID)
        let hold = WeeklyResultResponseHold()
        WeeklyResultURLProtocol.handler = { _ in
            hold.waitUntilOpen()
            return (200, Self.summaryJSON(weeklyResult: WeeklyResultConst.resultMe))
        }
        async let prepared: Void = inputData21.prepareWeeklyResult(now: Self.sundayNight())
        for _ in 0..<50 where WeeklyResultURLProtocol.records.isEmpty {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        try await Task.sleep(nanoseconds: 1_200_000_000)
        hold.open()
        await prepared
        XCTAssertNil(inputData21.weeklyResultTitle)
        XCTAssertNil(defaults.string(forKey: WeeklyResultConst.shownWeekDefaultsKey))
    }

    @MainActor
    func testケース22_並行取得のあと表示済みなら重ねて出さないことを確認する() async throws {
        let suite = "weekly-concurrent-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let inputData22 = try Self.makeAPIModel(defaults: defaults)
        inputData22.applyPairStatus(.paired, inviteCheckID: inputData22.invitePairCheckID)
        let firstHold = WeeklyResultResponseHold()
        let secondHold = WeeklyResultResponseHold()
        WeeklyResultURLProtocol.holds = [firstHold, secondHold]
        WeeklyResultURLProtocol.handler = { _ in
            (200, Self.summaryJSON(weeklyResult: WeeklyResultConst.resultMe))
        }
        let now = Self.mondayMorning()
        async let first: Void = inputData22.prepareWeeklyResult(now: now)
        for _ in 0..<50 where WeeklyResultURLProtocol.records.count < 1 {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        async let second: Void = inputData22.prepareWeeklyResult(now: now)
        for _ in 0..<50 where WeeklyResultURLProtocol.records.count < 2 {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        firstHold.open()
        await first
        XCTAssertEqual(inputData22.weeklyResultTitle, WeeklyResultConst.winTitle)
        inputData22.dismissWeeklyResult()
        secondHold.open()
        await second
        XCTAssertNil(inputData22.weeklyResultTitle)
        XCTAssertEqual(defaults.string(forKey: WeeklyResultConst.shownWeekDefaultsKey), WeeklyResult.weekKey(now: now))
    }

    @MainActor
    func testケース24_ペア状態が確定して未連携なら古いホームの相手では表示しないことを確認する() async throws {
        let suite = "weekly-stale-home-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let inputData24 = try Self.makeAPIModel(defaults: defaults)
        inputData24.homeScreen = Self.homeWithPartner()
        inputData24.applyPairStatus(.none, inviteCheckID: inputData24.invitePairCheckID)
        WeeklyResultURLProtocol.handler = { _ in
            (200, Self.summaryJSON(weeklyResult: WeeklyResultConst.resultMe))
        }
        await inputData24.prepareWeeklyResult(now: Self.mondayMorning())
        XCTAssertNil(inputData24.weeklyResultTitle)
        XCTAssertNil(defaults.string(forKey: WeeklyResultConst.shownWeekDefaultsKey))
        XCTAssertTrue(WeeklyResultURLProtocol.records.isEmpty)
    }

    @MainActor
    func testケース25_画面が非アクティブのあいだは表示済みにしないことを確認する() async throws {
        let suite = "weekly-inactive-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let inputData25 = try Self.makeAPIModel(defaults: defaults)
        inputData25.applyPairStatus(.paired, inviteCheckID: inputData25.invitePairCheckID)
        inputData25.setWeeklyResultSceneActive(false)
        let now = Self.mondayMorning()
        WeeklyResultURLProtocol.handler = { _ in
            (200, Self.summaryJSON(weeklyResult: WeeklyResultConst.resultMe))
        }
        await inputData25.prepareWeeklyResult(now: now)
        XCTAssertEqual(inputData25.weeklyResultTitle, WeeklyResultConst.winTitle)
        XCTAssertNil(defaults.string(forKey: WeeklyResultConst.shownWeekDefaultsKey))
        inputData25.setWeeklyResultSceneActive(true)
        XCTAssertEqual(defaults.string(forKey: WeeklyResultConst.shownWeekDefaultsKey), WeeklyResult.weekKey(now: now))
    }

    @MainActor
    func testケース23_未確定のあと確定した応答では表示することを確認する() async throws {
        let suite = "weekly-null-then-win-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let inputData23 = try Self.makeAPIModel(defaults: defaults)
        inputData23.applyPairStatus(.paired, inviteCheckID: inputData23.invitePairCheckID)
        let now = Self.mondayMorning()
        WeeklyResultURLProtocol.handler = { _ in
            (200, Self.summaryJSON(weeklyResult: nil))
        }
        await inputData23.prepareWeeklyResult(now: now)
        XCTAssertNil(inputData23.weeklyResultTitle)
        XCTAssertNil(defaults.string(forKey: WeeklyResultConst.shownWeekDefaultsKey))
        WeeklyResultURLProtocol.handler = { _ in
            (200, Self.summaryJSON(weeklyResult: WeeklyResultConst.resultMe))
        }
        await inputData23.prepareWeeklyResult(now: now)
        XCTAssertEqual(inputData23.weeklyResultTitle, WeeklyResultConst.winTitle)
        XCTAssertEqual(defaults.string(forKey: WeeklyResultConst.shownWeekDefaultsKey), WeeklyResult.weekKey(now: now))
    }

    @MainActor
    private static func makeAPIModel(defaults: UserDefaults) throws -> AppModel {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("weekly-api-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let sync = LocalCoupleSyncService(fileURL: folder.appendingPathComponent("couple-snapshot.json"))
        let store = SpotPhotoStore(directory: folder.appendingPathComponent("photos", isDirectory: true))
        WeeklyResultURLProtocol.reset()
        let model = AppModel(sync: sync, photoStore: store, inviteDefaults: defaults)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [WeeklyResultURLProtocol.self]
        model.forcesApiForTests = true
        model.replaceAPIForTests(
            PairFitClient(session: URLSession(configuration: configuration), env: .localMock)
        )
        model.setWeeklyResultSceneActive(true)
        return model
    }

    private static func homeWithPartner() -> HomeScreenData {
        HomeScreenData(
            myName: "まさと",
            partnerName: "なな",
            myGender: .male,
            partnerGender: .female,
            myStage: 2,
            partnerStage: 7,
            myColorHex: 0x3A668C,
            partnerColorHex: 0xC25934,
            myWeightChangeKg: nil,
            partnerWeightChangeKg: nil,
            myDistanceKm: 10.1,
            partnerDistanceKm: 11.4,
            listMyWeightSeries: [],
            listPartnerWeightSeries: [],
            listMyDistanceSeries: [],
            listPartnerDistanceSeries: [],
            listSeriesDates: [],
            hasPartner: true,
            journeyCourseID: nil,
            journeyMyKm: nil,
            journeyPartnerKm: nil
        )
    }

    private static func mondayMorning() -> Date {
        WeeklyResult.mondayCalendar().date(from: DateComponents(year: 2027, month: 1, day: 4, hour: 9))!
    }

    private static func sundayNight() -> Date {
        WeeklyResult.mondayCalendar().date(
            from: DateComponents(year: 2027, month: 1, day: 3, hour: 23, minute: 59, second: 59)
        )!
    }

    private static func summaryJSON(weeklyResult: String?) -> String {
        let resultField: String
        if let weeklyResult {
            resultField = "\"\(weeklyResult)\""
        } else {
            resultField = "null"
        }
        return """
        {"period":"last_week","me":{"user_id":"usr_01J8ZK3M9Q","body_stage":2,"distance_km":10.1},"partner":{"user_id":"usr_01J8ZK4P7B","body_stage":7,"distance_km":11.4},"lead":{"weight":{"leader":"me","diff_kg":0.2},"distance":{"leader":null,"diff_km":1.3}},"weekly_result":\(resultField),"weight_series":[],"distance_series":[]}
        """
    }
}

private final class WeeklyResultResponseHold: @unchecked Sendable {
    private let lock = NSLock()
    private var opened = false

    func waitUntilOpen() {
        while true {
            lock.lock()
            let done = opened
            lock.unlock()
            if done { return }
            Thread.sleep(forTimeInterval: 0.01)
        }
    }

    func open() {
        lock.lock()
        opened = true
        lock.unlock()
    }
}

private final class WeeklyResultURLProtocol: URLProtocol {
    private static var storedRecords: [String] = []
    static var records: [String] {
        lock.lock()
        defer { lock.unlock() }
        return storedRecords
    }
    static var handler: ((URLRequest) -> (Int, String))?
    static var holds: [WeeklyResultResponseHold] = []
    private static let lock = NSLock()
    private static let queue = DispatchQueue(label: "weekly-result-url", attributes: .concurrent)

    static func reset() {
        lock.lock()
        storedRecords = []
        handler = nil
        holds = []
        lock.unlock()
    }

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        Self.lock.lock()
        Self.storedRecords.append(request.url?.path ?? "")
        let handler = Self.handler
        let hold = Self.holds.isEmpty ? nil : Self.holds.removeFirst()
        Self.lock.unlock()
        Self.queue.async { [weak self] in
            guard let self else { return }
            hold?.waitUntilOpen()
            let result = handler?(self.request) ?? (500, #"{"code":"UNHANDLED","message":"未処理"}"#)
            let response = HTTPURLResponse(
                url: self.request.url ?? URL(string: "http://localhost")!,
                statusCode: result.0,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!
            self.client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            self.client?.urlProtocol(self, didLoad: Data(result.1.utf8))
            self.client?.urlProtocolDidFinishLoading(self)
        }
    }

    override func stopLoading() {}
}
