import XCTest
@testable import PairFit

@MainActor
private final class FakeHealthStore: HealthStore {
    var isAvailable = true
    var isProtectedDataAvailable = true
    var dailyKm: Double? = 2.4
    var readFails = false
    var startCount = 0
    var stopCount = 0
    var readCount = 0
    private var onUpdate: (@MainActor () async -> Void)?

    func requestReadAuthorization() async -> Bool { true }

    func dailyWalkingDistanceKm(dayKey: String, notBefore: Date?) async throws -> Double? {
        readCount += 1
        guard isProtectedDataAvailable else { return nil }
        if readFails {
            throw HealthBackgroundTestError.readFailed
        }
        return dailyKm
    }

    func weeklyWalkingDistanceKm() async -> (km: Double, usedFallback: Bool) {
        (dailyKm ?? 0, false)
    }

    func startBackgroundObserver(onUpdate: @escaping @MainActor () async -> Void) {
        self.onUpdate = onUpdate
    }

    func startBackgroundDelivery(onUpdate: @escaping @MainActor () async -> Void) async {
        startCount += 1
        startBackgroundObserver(onUpdate: onUpdate)
    }

    func stopBackgroundObserver() {
        onUpdate = nil
    }

    func stopBackgroundDelivery() async {
        stopCount += 1
        stopBackgroundObserver()
    }

    func emitUpdate() async {
        await onUpdate?()
    }
}

private enum HealthBackgroundTestError: Error {
    case readFailed
}

private final class HealthBackgroundFailingURLProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
    }
    override func stopLoading() {}
}

final class HealthBackgroundTests: XCTestCase {
    @MainActor
    func testケース1_許可済みのときバックグラウンド配信を始めることを確認する() async throws {
        let store = FakeHealthStore()
        let inputData1 = try Self.makeModel(store: store)
        inputData1.snapshot.hasCompletedOnboarding = true
        inputData1.inviteDefaults.set(true, forKey: HealthDistanceConst.authorizedDefaultsKey)
        await inputData1.startHealthBackgroundDeliveryIfNeeded()
        XCTAssertEqual(store.startCount, 1)
    }

    @MainActor
    func testケース2_更新を受けたとき歩行距離を読み直すことを確認する() async throws {
        let store = FakeHealthStore()
        let inputData2 = try Self.makeModel(store: store)
        inputData2.snapshot.hasCompletedOnboarding = true
        inputData2.inviteDefaults.set(true, forKey: HealthDistanceConst.authorizedDefaultsKey)
        await inputData2.startHealthBackgroundDeliveryIfNeeded()
        await store.emitUpdate()
        XCTAssertGreaterThan(store.readCount, 0)
        XCTAssertFalse(inputData2.inviteDefaults.bool(forKey: HealthDistanceConst.backgroundPendingKey))
    }

    @MainActor
    func testケース3_ロック中で読めないとき次の機会まで送らないことを確認する() async throws {
        let store = FakeHealthStore()
        store.isProtectedDataAvailable = false
        let inputData3 = try Self.makeModel(store: store)
        inputData3.snapshot.hasCompletedOnboarding = true
        inputData3.inviteDefaults.set(true, forKey: HealthDistanceConst.authorizedDefaultsKey)
        await inputData3.startHealthBackgroundDeliveryIfNeeded()
        await store.emitUpdate()
        XCTAssertEqual(store.readCount, 0)
        XCTAssertTrue(inputData3.inviteDefaults.bool(forKey: HealthDistanceConst.backgroundPendingKey))
    }

    @MainActor
    func testケース4_ロック解除後のとき保留した歩行距離を送ることを確認する() async throws {
        let store = FakeHealthStore()
        store.isProtectedDataAvailable = false
        let inputData4 = try Self.makeModel(store: store)
        inputData4.snapshot.hasCompletedOnboarding = true
        inputData4.inviteDefaults.set(true, forKey: HealthDistanceConst.authorizedDefaultsKey)
        await inputData4.handleHealthBackgroundUpdate()
        store.isProtectedDataAvailable = true
        await inputData4.sendPendingHealthDistanceIfNeeded()
        XCTAssertGreaterThan(store.readCount, 0)
        XCTAssertFalse(inputData4.inviteDefaults.bool(forKey: HealthDistanceConst.backgroundPendingKey))
    }

    @MainActor
    func testケース5_記録リセットのときバックグラウンド配信を止めることを確認する() async throws {
        let store = FakeHealthStore()
        let inputData5 = try Self.makeModel(store: store)
        inputData5.snapshot.hasCompletedOnboarding = true
        inputData5.inviteDefaults.set(true, forKey: HealthDistanceConst.authorizedDefaultsKey)
        await inputData5.startHealthBackgroundDeliveryIfNeeded()
        inputData5.resetAllJourneyCourses()
        for _ in 0..<50 where store.startCount < 2 {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertGreaterThan(store.stopCount, 0)
        XCTAssertTrue(inputData5.inviteDefaults.bool(forKey: HealthDistanceConst.authorizedDefaultsKey))
        XCTAssertGreaterThan(store.startCount, 1)
    }

    @MainActor
    func testケース6_アカウント削除のときバックグラウンド配信を止めることを確認する() async throws {
        let store = FakeHealthStore()
        let inputData6 = try Self.makeModel(store: store)
        inputData6.snapshot.hasCompletedOnboarding = true
        inputData6.inviteDefaults.set(true, forKey: HealthDistanceConst.authorizedDefaultsKey)
        await inputData6.startHealthBackgroundDeliveryIfNeeded()
        await inputData6.deleteAccount(apiSucceeded: true)
        XCTAssertGreaterThan(store.stopCount, 0)
    }

    func testケース7_バックグラウンド配信のentitlement名が決まっていることを確認する() {
        let inputData7 = HealthDistanceConst.backgroundDeliveryEntitlement
        XCTAssertEqual(inputData7, "com.apple.developer.healthkit.background-delivery")
    }

    @MainActor
    func testケース8_画面が出ない起動でも配信の登録を始めることを確認する() async throws {
        let store = FakeHealthStore()
        let suite = "health-background-launch-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(suite, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let sync = LocalCoupleSyncService(fileURL: folder.appendingPathComponent("couple-snapshot.json"))
        var snapshot = CoupleSnapshot.demo
        snapshot.hasCompletedOnboarding = true
        try await sync.saveSnapshot(snapshot)
        let photos = SpotPhotoStore(directory: folder.appendingPathComponent("photos", isDirectory: true))
        AccountDeleteCredentialStore.clear()
        let inputData8 = AppModel(sync: sync, photoStore: photos, inviteDefaults: defaults, healthKit: store)
        inputData8.inviteDefaults.set(true, forKey: HealthDistanceConst.authorizedDefaultsKey)
        await inputData8.prepareHealthBackgroundDeliveryForLaunch()
        XCTAssertEqual(store.startCount, 1)
        XCTAssertFalse(inputData8.isLoaded)
    }

    func testケース9_起動時にアプリデリゲートで配信を登録することを確認する() throws {
        let inputData9 = try String(contentsOf: Self.appSource(), encoding: .utf8)
        XCTAssertTrue(inputData9.contains("UIApplicationDelegateAdaptor"))
        XCTAssertTrue(inputData9.contains("didFinishLaunchingWithOptions"))
        XCTAssertTrue(inputData9.contains("prepareHealthBackgroundDeliveryForLaunch"))
        XCTAssertTrue(inputData9.contains("startHealthObserverForLaunch"))
    }

    @MainActor
    func testケース10_ロック解除の通知で保留した歩行距離を送ることを確認する() async throws {
        let store = FakeHealthStore()
        store.isProtectedDataAvailable = false
        let inputData10 = try Self.makeModel(store: store)
        inputData10.snapshot.hasCompletedOnboarding = true
        inputData10.inviteDefaults.set(true, forKey: HealthDistanceConst.authorizedDefaultsKey)
        await inputData10.handleHealthBackgroundUpdate()
        store.isProtectedDataAvailable = true
        await inputData10.handleProtectedDataDidBecomeAvailable()
        XCTAssertGreaterThan(store.readCount, 0)
        XCTAssertFalse(inputData10.inviteDefaults.bool(forKey: HealthDistanceConst.backgroundPendingKey))
    }

    @MainActor
    func testケース12_裏の起動でも散歩の対応づけを戻すことを確認する() async throws {
        let store = FakeHealthStore()
        let suite = "health-background-restore-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(suite, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let sync = LocalCoupleSyncService(fileURL: folder.appendingPathComponent("couple-snapshot.json"))
        var snapshot = CoupleSnapshot.demo
        snapshot.hasCompletedOnboarding = true
        let routeID = UUID()
        snapshot.routes = [
            WalkRoute(
                id: routeID,
                name: "朝の散歩",
                startedAt: Date(),
                endedAt: Date(),
                points: [],
                distanceKm: 1.2,
                remoteID: "walk_restore"
            )
        ]
        try await sync.saveSnapshot(snapshot)
        let photos = SpotPhotoStore(directory: folder.appendingPathComponent("photos", isDirectory: true))
        AccountDeleteCredentialStore.clear()
        let inputData12 = AppModel(sync: sync, photoStore: photos, inviteDefaults: defaults, healthKit: store)
        inputData12.inviteDefaults.set(true, forKey: HealthDistanceConst.authorizedDefaultsKey)
        await inputData12.prepareHealthBackgroundDeliveryForLaunch()
        XCTAssertEqual(inputData12.mapWalkID[routeID], "walk_restore")
    }

    @MainActor
    func testケース15_読み取り結果が空のときあとで送る印を残すことを確認する() async throws {
        let store = FakeHealthStore()
        store.dailyKm = nil
        let inputData15 = try Self.makeModel(store: store)
        inputData15.snapshot.hasCompletedOnboarding = true
        inputData15.inviteDefaults.set(true, forKey: HealthDistanceConst.authorizedDefaultsKey)
        inputData15.inviteDefaults.set(true, forKey: HealthDistanceConst.backgroundPendingKey)
        await inputData15.handleHealthBackgroundUpdate()
        XCTAssertTrue(inputData15.inviteDefaults.bool(forKey: HealthDistanceConst.backgroundPendingKey))
    }

    @MainActor
    func testケース16_通信できなくても読めた距離を画面へ反映することを確認する() async throws {
        let store = FakeHealthStore()
        let inputData16 = try Self.makeModel(store: store)
        inputData16.forcesApiForTests = true
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [HealthBackgroundFailingURLProtocol.self]
        inputData16.replaceAPIForTests(PairFitClient(session: URLSession(configuration: configuration)))
        inputData16.snapshot.hasCompletedOnboarding = true
        inputData16.inviteDefaults.set(true, forKey: HealthDistanceConst.authorizedDefaultsKey)
        await inputData16.refreshHealthDistance()
        let weekKeys = HealthDistanceImport.currentWeekDayKeys(
            weekStart: HealthKitService.currentWeekStart()
        )
        let walkingByDay = Dictionary(uniqueKeysWithValues: weekKeys.map { ($0, 2.4) })
        let expected = HealthDistanceImport.weeklyCreditedKm(
            dayKeys: weekKeys,
            routes: [],
            walkingByDay: walkingByDay
        )
        XCTAssertEqual(inputData16.snapshot.myWeeklyDistanceKm, expected)
    }

    @MainActor
    func testケース13_ヘルスケアの読み取りに失敗したときあとで送る印を残すことを確認する() async throws {
        let store = FakeHealthStore()
        store.readFails = true
        let inputData13 = try Self.makeModel(store: store)
        inputData13.snapshot.hasCompletedOnboarding = true
        inputData13.inviteDefaults.set(true, forKey: HealthDistanceConst.authorizedDefaultsKey)
        inputData13.inviteDefaults.set(true, forKey: HealthDistanceConst.backgroundPendingKey)
        await inputData13.handleHealthBackgroundUpdate()
        XCTAssertTrue(inputData13.inviteDefaults.bool(forKey: HealthDistanceConst.backgroundPendingKey))
    }

    @MainActor
    func testケース14_通信エラーで送れなかったときあとで送る印を残すことを確認する() async throws {
        let store = FakeHealthStore()
        let inputData14 = try Self.makeModel(store: store)
        inputData14.forcesApiForTests = true
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [HealthBackgroundFailingURLProtocol.self]
        inputData14.replaceAPIForTests(PairFitClient(session: URLSession(configuration: configuration)))
        inputData14.snapshot.hasCompletedOnboarding = true
        inputData14.inviteDefaults.set(true, forKey: HealthDistanceConst.authorizedDefaultsKey)
        inputData14.inviteDefaults.set(true, forKey: HealthDistanceConst.backgroundPendingKey)
        await inputData14.handleHealthBackgroundUpdate()
        XCTAssertTrue(inputData14.inviteDefaults.bool(forKey: HealthDistanceConst.backgroundPendingKey))
    }

    @MainActor
    func testケース11_送信に失敗したときあとで送る印を残すことを確認する() async throws {
        let store = FakeHealthStore()
        store.isProtectedDataAvailable = false
        let inputData11 = try Self.makeModel(store: store)
        inputData11.inviteDefaults.set(true, forKey: HealthDistanceConst.backgroundPendingKey)
        await inputData11.handleHealthBackgroundUpdate()
        XCTAssertTrue(inputData11.inviteDefaults.bool(forKey: HealthDistanceConst.backgroundPendingKey))
    }

    @MainActor
    func testケース17_リセットが失敗したときバックグラウンド配信を再開することを確認する() async throws {
        let store = FakeHealthStore()
        let inputData17 = try Self.makeModel(store: store)
        inputData17.forcesApiForTests = true
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [HealthBackgroundFailingURLProtocol.self]
        inputData17.replaceAPIForTests(PairFitClient(session: URLSession(configuration: configuration)))
        inputData17.snapshot.hasCompletedOnboarding = true
        inputData17.inviteDefaults.set(true, forKey: HealthDistanceConst.authorizedDefaultsKey)
        await inputData17.startHealthBackgroundDeliveryIfNeeded()
        inputData17.resetAllJourneyCourses()
        for _ in 0..<80 where store.startCount < 2 {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertGreaterThan(store.stopCount, 0)
        XCTAssertGreaterThan(store.startCount, 1)
    }

    @MainActor
    func testケース18_起動時の同期が失敗したときあとで送る印を付けることを確認する() async throws {
        let store = FakeHealthStore()
        let inputData18 = try Self.makeModel(store: store)
        inputData18.forcesApiForTests = true
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [HealthBackgroundFailingURLProtocol.self]
        inputData18.replaceAPIForTests(PairFitClient(session: URLSession(configuration: configuration)))
        inputData18.snapshot.hasCompletedOnboarding = true
        inputData18.inviteDefaults.set(true, forKey: HealthDistanceConst.authorizedDefaultsKey)
        await inputData18.refreshHealthDistance()
        XCTAssertTrue(inputData18.inviteDefaults.bool(forKey: HealthDistanceConst.backgroundPendingKey))
    }

    @MainActor
    func testケース19_一日も読めなかったとき前回の週距離を残すことを確認する() async throws {
        let store = FakeHealthStore()
        store.dailyKm = nil
        let inputData19 = try Self.makeModel(store: store)
        inputData19.snapshot.hasCompletedOnboarding = true
        inputData19.snapshot.myWeeklyDistanceKm = 4.2
        inputData19.inviteDefaults.set(true, forKey: HealthDistanceConst.authorizedDefaultsKey)
        await inputData19.refreshHealthDistance()
        XCTAssertEqual(inputData19.snapshot.myWeeklyDistanceKm, 4.2)
    }

    @MainActor
    func testケース20_400になった日は同じ同期で残りを送り次の同期で送り直すことを確認する() async throws {
        WalkingRetryURLProtocol.reset()
        let dayKeys = HealthDistanceImport.recentDayKeys()
        let badDay = try XCTUnwrap(dayKeys.first)
        WalkingRetryURLProtocol.badDay = badDay
        let store = FakeHealthStore()
        let inputData20 = try Self.makeModel(store: store)
        inputData20.forcesApiForTests = true
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [WalkingRetryURLProtocol.self]
        inputData20.replaceAPIForTests(PairFitClient(session: URLSession(configuration: configuration)))
        inputData20.snapshot.hasCompletedOnboarding = true
        inputData20.inviteDefaults.set(true, forKey: HealthDistanceConst.authorizedDefaultsKey)
        await inputData20.refreshHealthDistance()
        let firstPuts = WalkingRetryURLProtocol.walkingDays
        XCTAssertTrue(firstPuts.contains(badDay))
        for key in dayKeys.dropFirst() {
            XCTAssertTrue(firstPuts.contains(key), key)
        }
        WalkingRetryURLProtocol.badDay = nil
        WalkingRetryURLProtocol.clearWalkingDays()
        await inputData20.refreshHealthDistance()
        XCTAssertTrue(WalkingRetryURLProtocol.walkingDays.contains(badDay))
    }

    @MainActor
    private static func makeModel(store: FakeHealthStore) throws -> AppModel {
        let suite = "health-background-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(suite, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let sync = LocalCoupleSyncService(fileURL: folder.appendingPathComponent("couple-snapshot.json"))
        let photos = SpotPhotoStore(directory: folder.appendingPathComponent("photos", isDirectory: true))
        AccountDeleteCredentialStore.clear()
        return AppModel(sync: sync, photoStore: photos, inviteDefaults: defaults, healthKit: store)
    }

    private static func appSource() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("PairFit/PairFitApp.swift")
    }
}

private final class WalkingRetryURLProtocol: URLProtocol {
    private static let lock = NSLock()
    private static var storedWalkingDays: [String] = []
    static var badDay: String?

    static var walkingDays: [String] {
        lock.lock()
        defer { lock.unlock() }
        return storedWalkingDays
    }

    static func reset() {
        lock.lock()
        storedWalkingDays = []
        badDay = nil
        lock.unlock()
    }

    static func clearWalkingDays() {
        lock.lock()
        storedWalkingDays = []
        lock.unlock()
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let path = request.url?.path ?? ""
        let isWalking = path.contains(ApiConst.walkingDistancesPath + "/")
        let day = request.url?.lastPathComponent ?? ""
        Self.lock.lock()
        if isWalking {
            Self.storedWalkingDays.append(day)
        }
        let reject = isWalking && day == Self.badDay
        Self.lock.unlock()
        let status = reject ? ApiConst.badRequestStatus : (isWalking ? ApiConst.okStatus : 500)
        let body: String
        if isWalking, !reject {
            body = #"{"recorded_date":"\#(day)","distance_km":2.4,"source":"healthkit","updated_at":"2027-01-02T00:00:00Z"}"#
        } else {
            body = #"{"code":"UNHANDLED","message":"未処理"}"#
        }
        let response = HTTPURLResponse(
            url: request.url ?? URL(string: "http://localhost")!,
            statusCode: status,
            httpVersion: nil,
            headerFields: ["Content-Type": "application/json"]
        )!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
