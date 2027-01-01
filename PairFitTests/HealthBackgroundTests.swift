import XCTest
@testable import PairFit

@MainActor
private final class FakeHealthStore: HealthStore {
    var isAvailable = true
    var isProtectedDataAvailable = true
    var dailyKm: Double? = 2.4
    var startCount = 0
    var stopCount = 0
    var readCount = 0
    private var onUpdate: (@MainActor () async -> Void)?

    func requestReadAuthorization() async -> Bool { true }

    func dailyWalkingDistanceKm(dayKey: String, notBefore: Date?) async -> Double? {
        readCount += 1
        guard isProtectedDataAvailable else { return nil }
        return dailyKm
    }

    func weeklyWalkingDistanceKm() async -> (km: Double, usedFallback: Bool) {
        (dailyKm ?? 0, false)
    }

    func startBackgroundDelivery(onUpdate: @escaping @MainActor () async -> Void) async {
        startCount += 1
        self.onUpdate = onUpdate
    }

    func stopBackgroundDelivery() async {
        stopCount += 1
        onUpdate = nil
    }

    func emitUpdate() async {
        await onUpdate?()
    }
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
        for _ in 0..<50 where store.stopCount == 0 {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertEqual(store.stopCount, 1)
        XCTAssertFalse(inputData5.inviteDefaults.bool(forKey: HealthDistanceConst.authorizedDefaultsKey))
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
    private static func makeModel(store: FakeHealthStore) throws -> AppModel {
        let suite = "health-background-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(suite, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let sync = LocalCoupleSyncService(fileURL: folder.appendingPathComponent("couple-snapshot.json"))
        let photos = SpotPhotoStore(directory: folder.appendingPathComponent("photos", isDirectory: true))
        return AppModel(sync: sync, photoStore: photos, inviteDefaults: defaults, healthKit: store)
    }
}
