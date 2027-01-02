import UserNotifications
import XCTest
@testable import PairFit

private enum NotificationTestConst {
    static let friday = 6
    static let eveningHour = 18
    static let halfHour = 30
    static let invalidWeekday = 9
    static let invalidHour = 30
    static let invalidMinute = 80
    static let firstAdd = 1
}

private final class NotificationCenterMock: NotificationCentering {
    var status: UNAuthorizationStatus = .notDetermined
    var requestGranted = true
    var requestError: Error?
    var requestCount = 0
    var added: [UNNotificationRequest] = []
    var removedPending: [String] = []
    var removedDelivered: [String] = []
    var addHandler: ((UNNotificationRequest) async throws -> Void)?

    func authorizationStatus() async -> UNAuthorizationStatus {
        status
    }

    func requestAuthorization() async throws -> Bool {
        requestCount += 1
        if let requestError {
            throw requestError
        }
        if requestGranted {
            status = .authorized
        } else {
            status = .denied
        }
        return requestGranted
    }

    func add(_ request: UNNotificationRequest) async throws {
        if let addHandler {
            try await addHandler(request)
            return
        }
        added.append(request)
    }

    func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
        removedPending.append(contentsOf: identifiers)
    }

    func removeDeliveredNotifications(withIdentifiers identifiers: [String]) {
        removedDelivered.append(contentsOf: identifiers)
    }
}

final class NotificationSettingsTests: XCTestCase {
    private var center = NotificationCenterMock()

    override func setUp() {
        super.setUp()
        center = NotificationCenterMock()
        LocalNotificationService.center = center
        LocalNotificationService.lastAppliedForTests = nil
    }

    override func tearDown() {
        LocalNotificationService.center = SystemNotificationCenter()
        LocalNotificationService.lastAppliedForTests = nil
        super.tearDown()
    }
    func testケース1_初期設定が毎週月曜9時であることを確認する() {
        let inputData1 = NotificationSettings.default
        XCTAssertEqual(inputData1.mode, .weekly)
        XCTAssertEqual(inputData1.weekday, NotificationConst.defaultWeekday)
        XCTAssertEqual(inputData1.hour, NotificationConst.defaultHour)
        XCTAssertEqual(inputData1.minute, NotificationConst.defaultMinute)
    }

    func testケース2_毎日のとき曜日を予約に含めないことを確認する() {
        let inputData2 = NotificationSettings(
            mode: .daily,
            weekday: NotificationConst.defaultWeekday,
            hour: NotificationConst.defaultHour,
            minute: NotificationConst.defaultMinute
        )
        let components = NotificationSchedule.dateComponents(for: inputData2)
        XCTAssertEqual(components?.hour, NotificationConst.defaultHour)
        XCTAssertNil(components?.weekday)
    }

    func testケース3_オフのとき予約しないことを確認する() {
        var inputData3 = NotificationSettings.default
        inputData3.mode = .off
        XCTAssertNil(NotificationSchedule.dateComponents(for: inputData3))
    }

    func testケース4_曜日と時刻を変えたときその値で予約することを確認する() {
        let inputData4 = NotificationSettings(
            mode: .weekly,
            weekday: NotificationTestConst.friday,
            hour: NotificationTestConst.eveningHour,
            minute: NotificationTestConst.halfHour
        )
        let components = NotificationSchedule.dateComponents(for: inputData4)
        XCTAssertEqual(components?.weekday, inputData4.weekday)
        XCTAssertEqual(components?.hour, inputData4.hour)
        XCTAssertEqual(components?.minute, inputData4.minute)
        XCTAssertEqual(components?.calendar?.identifier, .gregorian)
    }

    func testケース5_不正な曜日と時刻を既定に戻すことを確認する() {
        let inputData5 = NotificationSettings(
            mode: .weekly,
            weekday: NotificationTestConst.invalidWeekday,
            hour: NotificationTestConst.invalidHour,
            minute: NotificationTestConst.invalidMinute
        ).normalized()
        XCTAssertEqual(inputData5.weekday, NotificationConst.defaultWeekday)
        XCTAssertEqual(inputData5.hour, NotificationConst.defaultHour)
        XCTAssertEqual(inputData5.minute, NotificationConst.defaultMinute)
    }

    @MainActor
    func testケース6_アカウント削除に成功したとき通知設定と予約がオフになることを確認する() async throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("notification-delete-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let sync = LocalCoupleSyncService(fileURL: folder.appendingPathComponent("couple-snapshot.json"))
        let store = SpotPhotoStore(directory: folder.appendingPathComponent("photos", isDirectory: true))
        let suite = "notification-delete-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        NotificationSettingsStore.save(.default, defaults: defaults)
        let inputData6 = AppModel(sync: sync, photoStore: store, inviteDefaults: defaults)
        inputData6.snapshot.hasCompletedOnboarding = true
        inputData6.notificationSettings = .default
        inputData6.accountDeleteStep = .confirm
        LocalNotificationService.lastAppliedForTests = .default
        await inputData6.deleteAccount(apiSucceeded: true)
        XCTAssertEqual(inputData6.notificationSettings.mode, .off)
        XCTAssertEqual(NotificationSettingsStore.load(defaults: defaults).mode, .off)
        XCTAssertEqual(LocalNotificationService.lastAppliedForTests?.mode, .off)
        XCTAssertEqual(center.removedPending, [NotificationConst.requestIdentifier])
        XCTAssertEqual(center.removedDelivered, [NotificationConst.requestIdentifier])
    }

    func testケース7_起動時に未許可のとき許可を求めず予約しないことを確認する() async {
        let inputData7 = NotificationSettings.default
        center.status = .notDetermined
        let result = await LocalNotificationService.apply(inputData7, requestPermission: false)
        XCTAssertEqual(result, .permissionDenied)
        XCTAssertEqual(center.requestCount, 0)
        XCTAssertTrue(center.added.isEmpty)
    }

    func testケース8_起動時に許可済みのとき日本時間で予約することを確認する() async {
        let inputData8 = NotificationSettings.default
        center.status = .authorized
        let result = await LocalNotificationService.apply(inputData8, requestPermission: false)
        XCTAssertEqual(result, .applied)
        XCTAssertEqual(center.requestCount, 0)
        XCTAssertEqual(center.added.count, 1)
        let trigger = center.added.first?.trigger as? UNCalendarNotificationTrigger
        XCTAssertEqual(trigger?.dateComponents.timeZone?.identifier, NotificationConst.timeZoneIdentifier)
        XCTAssertEqual(trigger?.dateComponents.hour, NotificationConst.defaultHour)
        XCTAssertEqual(trigger?.dateComponents.minute, NotificationConst.defaultMinute)
        XCTAssertEqual(trigger?.dateComponents.weekday, NotificationConst.defaultWeekday)
        XCTAssertEqual(center.added.first?.content.body, NotificationConst.weeklyBody)
    }

    @MainActor
    func testケース9_通知設定を保存したとき許可を求めることを確認する() async throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("notification-save-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let sync = LocalCoupleSyncService(fileURL: folder.appendingPathComponent("couple-snapshot.json"))
        let store = SpotPhotoStore(directory: folder.appendingPathComponent("photos", isDirectory: true))
        let suite = "notification-save-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let inputData9 = AppModel(sync: sync, photoStore: store, inviteDefaults: defaults)
        center.status = .notDetermined
        center.requestGranted = true
        let result = await inputData9.saveNotificationSettings(.default)
        XCTAssertEqual(result, .applied)
        XCTAssertEqual(center.requestCount, 1)
        XCTAssertEqual(center.added.count, 1)
        XCTAssertEqual(inputData9.notificationSettings, NotificationSettings.default)
    }

    func testケース10_許可を拒否したとき予約しないことを確認する() async {
        let inputData10 = NotificationSettings.default
        center.status = .notDetermined
        center.requestGranted = false
        let result = await LocalNotificationService.apply(inputData10, requestPermission: true)
        XCTAssertEqual(result, .permissionDenied)
        XCTAssertEqual(center.requestCount, 1)
        XCTAssertTrue(center.added.isEmpty)
    }

    func testケース11_毎日のとき毎日向けの文言で予約することを確認する() async {
        let inputData11 = NotificationSettings(
            mode: .daily,
            weekday: NotificationConst.defaultWeekday,
            hour: NotificationConst.defaultHour,
            minute: NotificationConst.defaultMinute
        )
        center.status = .authorized
        let result = await LocalNotificationService.apply(inputData11, requestPermission: false)
        XCTAssertEqual(result, .applied)
        XCTAssertEqual(center.added.first?.content.body, NotificationConst.dailyBody)
        XCTAssertFalse(NotificationConst.dailyBody.contains("体重"))
        XCTAssertFalse(NotificationConst.dailyBody.contains("パートナー"))
        let trigger = center.added.first?.trigger as? UNCalendarNotificationTrigger
        XCTAssertNil(trigger?.dateComponents.weekday)
    }

    func testケース12_オフのとき届いた通知も消すことを確認する() async {
        let inputData12 = NotificationSettings.off
        let result = await LocalNotificationService.apply(inputData12, requestPermission: false)
        XCTAssertEqual(result, .applied)
        XCTAssertEqual(center.removedPending, [NotificationConst.requestIdentifier])
        XCTAssertEqual(center.removedDelivered, [NotificationConst.requestIdentifier])
        XCTAssertTrue(center.added.isEmpty)
    }

    @MainActor
    func testケース13_起動したとき未許可なら許可を求めないことを確認する() async throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("notification-launch-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let sync = LocalCoupleSyncService(fileURL: folder.appendingPathComponent("couple-snapshot.json"))
        let store = SpotPhotoStore(directory: folder.appendingPathComponent("photos", isDirectory: true))
        let suite = "notification-launch-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        NotificationSettingsStore.save(.default, defaults: defaults)
        let inputData13 = AppModel(sync: sync, photoStore: store, inviteDefaults: defaults)
        center.status = .notDetermined
        await inputData13.bootstrap()
        XCTAssertEqual(center.requestCount, 0)
        XCTAssertTrue(center.added.isEmpty)
    }

    @MainActor
    func testケース14_先の保存が成功し後の保存が失敗したとき成功した予約と設定が一致することを確認する() async throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("notification-serial-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let sync = LocalCoupleSyncService(fileURL: folder.appendingPathComponent("couple-snapshot.json"))
        let store = SpotPhotoStore(directory: folder.appendingPathComponent("photos", isDirectory: true))
        let suite = "notification-serial-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let inputData14 = AppModel(sync: sync, photoStore: store, inviteDefaults: defaults)
        center.status = .authorized
        var addCount = 0
        var releaseFirst: CheckedContinuation<Void, Never>?
        center.addHandler = { [center] request in
            addCount += 1
            if addCount == NotificationTestConst.firstAdd {
                await withCheckedContinuation { continuation in
                    releaseFirst = continuation
                }
                center.added.append(request)
                return
            }
            throw NotificationTestError.scheduleFailed
        }
        let firstSettings = NotificationSettings(
            mode: .weekly,
            weekday: NotificationTestConst.friday,
            hour: NotificationTestConst.eveningHour,
            minute: NotificationTestConst.halfHour
        )
        var secondSettings = firstSettings
        secondSettings.mode = .daily
        async let firstResult = inputData14.saveNotificationSettings(firstSettings)
        while releaseFirst == nil {
            await Task.yield()
        }
        async let secondResult = inputData14.saveNotificationSettings(secondSettings)
        await Task.yield()
        releaseFirst?.resume()
        _ = await firstResult
        let inputData14Second = await secondResult
        XCTAssertEqual(inputData14Second, .scheduleFailed)
        XCTAssertEqual(inputData14.notificationSettings, firstSettings)
        XCTAssertEqual(NotificationSettingsStore.load(defaults: defaults), firstSettings)
        XCTAssertEqual(center.added.count, NotificationTestConst.firstAdd)
        XCTAssertEqual(center.added.first?.content.body, NotificationConst.weeklyBody)
    }

    @MainActor
    func testケース15_アカウント削除の端末消去が失敗したとき通知を消すことを確認する() async throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("notification-wipe-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let photos = folder.appendingPathComponent("photos", isDirectory: true)
        try FileManager.default.createDirectory(at: photos, withIntermediateDirectories: true)
        let sync = LocalCoupleSyncService(fileURL: folder.appendingPathComponent("couple-snapshot.json"))
        let store = SpotPhotoStore(directory: photos)
        let suite = "notification-wipe-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        NotificationSettingsStore.save(.default, defaults: defaults)
        let inputData15 = AppModel(sync: sync, photoStore: store, inviteDefaults: defaults)
        inputData15.snapshot.hasCompletedOnboarding = true
        inputData15.notificationSettings = .default
        inputData15.accountDeleteStep = .confirm
        try FileManager.default.removeItem(at: photos)
        await inputData15.deleteAccount(apiSucceeded: true)
        XCTAssertEqual(inputData15.notificationSettings.mode, .off)
        XCTAssertEqual(NotificationSettingsStore.load(defaults: defaults).mode, .off)
        XCTAssertEqual(center.removedPending, [NotificationConst.requestIdentifier])
        XCTAssertEqual(center.removedDelivered, [NotificationConst.requestIdentifier])
    }

    func testケース16_許可要求が失敗したとき拒否と区別することを確認する() async {
        let inputData16 = NotificationSettings.default
        center.status = .notDetermined
        center.requestError = NotificationTestError.permissionRequestFailed
        let result = await LocalNotificationService.apply(inputData16, requestPermission: true)
        XCTAssertEqual(result, .permissionRequestFailed)
        XCTAssertEqual(center.requestCount, NotificationTestConst.firstAdd)
        XCTAssertTrue(center.added.isEmpty)
        XCTAssertNotEqual(NotificationConst.permissionRequestFailed, NotificationConst.permissionDenied)
    }

    @MainActor
    func testケース17_アカウント削除後に再保存しても通知解除を取り消さないことを確認する() async throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("notification-delete-save-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let sync = LocalCoupleSyncService(fileURL: folder.appendingPathComponent("couple-snapshot.json"))
        let store = SpotPhotoStore(directory: folder.appendingPathComponent("photos", isDirectory: true))
        let suite = "notification-delete-save-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let inputData17 = AppModel(sync: sync, photoStore: store, inviteDefaults: defaults)
        inputData17.snapshot.hasCompletedOnboarding = true
        inputData17.accountDeleteStep = .confirm
        center.status = .authorized
        var releaseFirst: CheckedContinuation<Void, Never>?
        center.addHandler = { [center] request in
            await withCheckedContinuation { continuation in
                releaseFirst = continuation
            }
            center.added.append(request)
        }
        async let firstSave = inputData17.saveNotificationSettings(.default)
        while releaseFirst == nil {
            await Task.yield()
        }
        async let deletion: Void = inputData17.deleteAccount(apiSucceeded: true)
        while !inputData17.accountDeleteServerDone {
            await Task.yield()
        }
        let inputData17Resave = await inputData17.saveNotificationSettings(.default)
        releaseFirst?.resume()
        _ = await firstSave
        await deletion
        XCTAssertEqual(inputData17Resave, .cancelled)
        XCTAssertEqual(inputData17.notificationSettings.mode, .off)
        XCTAssertEqual(NotificationSettingsStore.load(defaults: defaults).mode, .off)
        XCTAssertEqual(center.removedPending, [NotificationConst.requestIdentifier])
        XCTAssertEqual(center.removedDelivered, [NotificationConst.requestIdentifier])
    }

    @MainActor
    func testケース18_旅のリセット中に保存しても予約と設定が一致することを確認する() async throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("notification-reset-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let sync = LocalCoupleSyncService(fileURL: folder.appendingPathComponent("couple-snapshot.json"))
        let store = SpotPhotoStore(directory: folder.appendingPathComponent("photos", isDirectory: true))
        let suite = "notification-reset-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let inputData18 = AppModel(sync: sync, photoStore: store, inviteDefaults: defaults)
        inputData18.notificationSettings = .off
        NotificationSettingsStore.save(.off, defaults: defaults)
        center.status = .authorized
        var releaseFirst: CheckedContinuation<Void, Never>?
        center.addHandler = { [center] request in
            await withCheckedContinuation { continuation in
                releaseFirst = continuation
            }
            center.added.append(request)
        }
        async let saveResult = inputData18.saveNotificationSettings(.default)
        while releaseFirst == nil {
            await Task.yield()
        }
        inputData18.resetAllJourneyCourses()
        releaseFirst?.resume()
        let inputData18Result = await saveResult
        XCTAssertEqual(inputData18Result, .applied)
        XCTAssertEqual(inputData18.notificationSettings, NotificationSettings.default)
        XCTAssertEqual(NotificationSettingsStore.load(defaults: defaults), NotificationSettings.default)
        XCTAssertEqual(center.added.count, NotificationTestConst.firstAdd)
    }

    @MainActor
    func testケース19_保存時に許可要求が失敗したとき拒否と区別することを確認する() async throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("notification-permission-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let sync = LocalCoupleSyncService(fileURL: folder.appendingPathComponent("couple-snapshot.json"))
        let store = SpotPhotoStore(directory: folder.appendingPathComponent("photos", isDirectory: true))
        let suite = "notification-permission-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let inputData19 = AppModel(sync: sync, photoStore: store, inviteDefaults: defaults)
        center.status = .notDetermined
        center.requestError = NotificationTestError.permissionRequestFailed
        let result = await inputData19.saveNotificationSettings(.default)
        XCTAssertEqual(result, .permissionRequestFailed)
        XCTAssertNotEqual(result, .permissionDenied)
    }

    func testケース20_通知モードを選択値に使えることを確認する() {
        let inputData20: Set<NotificationMode> = [.off, .daily, .weekly]
        XCTAssertEqual(inputData20.count, 3)
        XCTAssertTrue(inputData20.contains(.weekly))
    }

    func testケース21_通知の予約はグレゴリオ暦で組むことを確認する() {
        let inputData21 = NotificationSchedule.dateComponents(for: .default)
        XCTAssertEqual(inputData21?.calendar?.identifier, .gregorian)
        XCTAssertEqual(inputData21?.timeZone?.identifier, NotificationConst.timeZoneIdentifier)
    }

    @MainActor
    func testケース22_許可を断られた入力を保存し設定で許可して戻ったとき予約することを確認する() async throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("notification-denied-return-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let sync = LocalCoupleSyncService(fileURL: folder.appendingPathComponent("couple-snapshot.json"))
        let store = SpotPhotoStore(directory: folder.appendingPathComponent("photos", isDirectory: true))
        let suite = "notification-denied-return-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        NotificationSettingsStore.save(.off, defaults: defaults)
        let inputData22 = AppModel(sync: sync, photoStore: store, inviteDefaults: defaults)
        inputData22.notificationSettings = .off
        center.status = .notDetermined
        center.requestGranted = false
        let denied = await inputData22.saveNotificationSettings(.default)
        XCTAssertEqual(denied, .permissionDenied)
        XCTAssertEqual(inputData22.notificationSettings, NotificationSettings.default)
        XCTAssertEqual(NotificationSettingsStore.load(defaults: defaults), NotificationSettings.default)
        XCTAssertTrue(center.added.isEmpty)
        center.status = .authorized
        await inputData22.rescheduleNotificationsAfterBecomingActive()
        XCTAssertEqual(center.added.count, 1)
        XCTAssertEqual(center.added.first?.content.body, NotificationConst.weeklyBody)
    }
}

private enum NotificationTestError: Error {
    case scheduleFailed
    case permissionRequestFailed
}
