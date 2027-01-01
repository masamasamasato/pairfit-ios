import XCTest
@testable import FutariWalk

final class AccountDeleteTests: XCTestCase {
    func testケース1_削除を押したとき説明の確認に進むことを確認する() {
        let inputData1 = AccountDeleteModel.stepAfterTapDelete()
        XCTAssertEqual(inputData1, .explain)
        XCTAssertFalse(AccountDeleteModel.shouldCallAPI(step: inputData1))
    }

    func testケース2_説明のあと続けるを押したとき最終確認に進むことを確認する() {
        let inputData2 = AccountDeleteModel.stepAfterExplainContinue()
        XCTAssertEqual(inputData2, .confirm)
        XCTAssertTrue(AccountDeleteModel.shouldCallAPI(step: inputData2))
    }

    func testケース3_確認をキャンセルしたとき削除を始めないことを確認する() {
        let inputData3 = AccountDeleteModel.stepAfterCancel()
        XCTAssertEqual(inputData3, .idle)
        XCTAssertFalse(AccountDeleteModel.shouldCallAPI(step: .explain))
        XCTAssertFalse(AccountDeleteModel.shouldCallAPI(step: .failed))
    }

    func testケース4_APIが失敗したとき端末データを消さないことを確認する() {
        let inputData4 = false
        XCTAssertFalse(AccountDeleteModel.shouldClearLocalData(apiSucceeded: inputData4))
        XCTAssertEqual(AccountDeleteModel.stepAfterAPI(succeeded: inputData4), .failed)
    }

    func testケース5_APIが成功したとき端末データを消すことを確認する() {
        let inputData5 = true
        XCTAssertTrue(AccountDeleteModel.shouldClearLocalData(apiSucceeded: inputData5))
        XCTAssertEqual(AccountDeleteModel.stepAfterAPI(succeeded: inputData5), .idle)
    }

    func testケース6_削除APIのパスがaccountであることを確認する() {
        let inputData6 = AccountDeleteConst.apiPath
        XCTAssertEqual(inputData6, "/v1/account")
        XCTAssertEqual(ApiConst.accountPath, inputData6)
    }

    @MainActor
    func testケース7_削除に失敗したとき登録状態と招待コードが残ることを確認する() async throws {
        let inputData7 = try Self.makeModel()
        inputData7.snapshot.hasCompletedOnboarding = true
        inputData7.pendingInviteCode = "PF-7K2M9Q"
        inputData7.accountDeleteStep = .confirm
        await inputData7.deleteAccount(apiSucceeded: false)
        XCTAssertTrue(inputData7.snapshot.hasCompletedOnboarding)
        XCTAssertEqual(inputData7.pendingInviteCode, "PF-7K2M9Q")
        XCTAssertEqual(inputData7.accountDeleteStep, .failed)
    }

    @MainActor
    func testケース8_削除に成功したときウェルカムへ戻り招待コードが消えることを確認する() async throws {
        let inputData8 = try Self.makeModel()
        inputData8.snapshot.hasCompletedOnboarding = true
        inputData8.pendingInviteCode = "PF-7K2M9Q"
        inputData8.inviteCode = "PF-7K2M9Q"
        inputData8.accountDeleteStep = .confirm
        await inputData8.deleteAccount(apiSucceeded: true)
        XCTAssertFalse(inputData8.snapshot.hasCompletedOnboarding)
        XCTAssertNil(inputData8.pendingInviteCode)
        XCTAssertNil(inputData8.inviteCode)
        XCTAssertEqual(inputData8.accountDeleteStep, .idle)
        XCTAssertEqual(inputData8.pairStatus, .none)
        XCTAssertTrue(ApiId.exported().isEmpty)
    }

    func testケース9_削除中のとき新しい削除を始めないことを確認する() {
        let inputData9 = true
        XCTAssertFalse(AccountDeleteModel.shouldStartDelete(step: .confirm, inFlight: inputData9))
        XCTAssertTrue(AccountDeleteModel.shouldStartDelete(step: .confirm, inFlight: false))
    }

    func testケース10_サーバー削除済みのときAPIを再度呼ばないことを確認する() {
        let inputData10 = true
        XCTAssertFalse(AccountDeleteModel.shouldCallAPI(step: .confirm, serverAlreadyDeleted: inputData10))
        XCTAssertTrue(AccountDeleteModel.shouldCallAPI(step: .confirm, serverAlreadyDeleted: false))
    }

    @MainActor
    func testケース11_削除成功後に散歩記録が止まっていることを確認する() async throws {
        let inputData11 = try Self.makeModel()
        inputData11.snapshot.hasCompletedOnboarding = true
        inputData11.accountDeleteStep = .confirm
        inputData11.tracker.start(simulateIfNeeded: true)
        XCTAssertTrue(inputData11.tracker.isTracking)
        await inputData11.deleteAccount(apiSucceeded: true)
        XCTAssertFalse(inputData11.tracker.isTracking)
        XCTAssertTrue(inputData11.tracker.livePoints.isEmpty)
    }

    @MainActor
    private static func makeModel() throws -> AppModel {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("account-delete-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let sync = LocalCoupleSyncService(fileURL: folder.appendingPathComponent("couple-snapshot.json"))
        let store = SpotPhotoStore(directory: folder.appendingPathComponent("photos", isDirectory: true))
        let suite = "account-delete-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return AppModel(sync: sync, photoStore: store, inviteDefaults: defaults)
    }
}
