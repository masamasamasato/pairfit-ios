import XCTest
@testable import PairFit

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
        XCTAssertEqual(AccountDeleteConst.deletionPath, "/v1/account/deletion")
        XCTAssertEqual(ApiConst.accountDeletionPath, AccountDeleteConst.deletionPath)
        XCTAssertEqual(ApiConst.acceptedStatus, 202)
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
        XCTAssertTrue(AccountDeleteModel.shouldStartDelete(step: .idle, inFlight: false, serverDone: true))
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

    func testケース12_削除ジョブがcompletedのときだけ端末データを消すことを確認する() {
        let inputData12 = AccountDeleteConst.completedStatus
        XCTAssertTrue(AccountDeleteModel.shouldClearLocalData(deletionStatus: inputData12))
        XCTAssertFalse(AccountDeleteModel.shouldClearLocalData(deletionStatus: AccountDeleteConst.pendingStatus))
        XCTAssertFalse(AccountDeleteModel.shouldClearLocalData(deletionStatus: AccountDeleteConst.failedStatus))
        XCTAssertTrue(AccountDeleteModel.isPending(deletionStatus: AccountDeleteConst.pendingStatus))
        XCTAssertTrue(AccountDeleteModel.isFailed(deletionStatus: AccountDeleteConst.failedStatus))
    }

    func testケース13_削除受付と状態照会のリクエストを組み立てたとき202とreceiptヘッダーが合うことを確認する() throws {
        let inputData13 = "rcpt_01J8ZK9A1B7f3c9a1e5b8d2f4a6c0e9b"
        let client = PairFitClient(env: .localMock, token: ApiConst.dummyToken)
        let deleteRequest = try client.deleteAccountRequest(requestKey: "req_01J8ZK9A1B")
        XCTAssertEqual(deleteRequest.httpMethod, "DELETE")
        XCTAssertEqual(deleteRequest.url?.path, "/v1/account")
        XCTAssertEqual(deleteRequest.value(forHTTPHeaderField: ApiConst.authHeader), ApiConst.bearerPrefix + ApiConst.dummyToken)
        XCTAssertEqual(deleteRequest.value(forHTTPHeaderField: ApiConst.deletionRequestKeyHeader), "req_01J8ZK9A1B")
        XCTAssertNil(deleteRequest.httpBody)
        XCTAssertNil(deleteRequest.value(forHTTPHeaderField: ApiConst.appleAuthorizationCodeHeader))
        let codedRequest = try client.deleteAccountRequest(
            requestKey: "req_01J8ZK9A1B",
            appleAuthorizationCode: "apple-code-01"
        )
        XCTAssertEqual(codedRequest.value(forHTTPHeaderField: ApiConst.appleAuthorizationCodeHeader), "apple-code-01")
        let keyOnlyRequest = try client.deleteAccountRequest(requestKey: "req_01J8ZK9A1B", includeAuthorization: false)
        XCTAssertNil(keyOnlyRequest.value(forHTTPHeaderField: ApiConst.authHeader))
        XCTAssertEqual(keyOnlyRequest.value(forHTTPHeaderField: ApiConst.deletionRequestKeyHeader), "req_01J8ZK9A1B")
        let statusRequest = try client.getAccountDeletionRequest(receipt: inputData13)
        XCTAssertEqual(statusRequest.httpMethod, "GET")
        XCTAssertEqual(statusRequest.url?.path, "/v1/account/deletion")
        XCTAssertEqual(statusRequest.value(forHTTPHeaderField: ApiConst.deletionReceiptHeader), inputData13)
        XCTAssertNil(statusRequest.value(forHTTPHeaderField: ApiConst.authHeader))
        let malformedRequest = try client.getAccountDeletionRequest(receipt: "rcpt_01J8ZK9A1B")
        XCTAssertNil(malformedRequest.value(forHTTPHeaderField: ApiConst.deletionReceiptHeader))
        XCTAssertEqual(malformedRequest.value(forHTTPHeaderField: ApiConst.authHeader), ApiConst.bearerPrefix + ApiConst.dummyToken)
        let jwtOnlyRequest = try client.getAccountDeletionRequest(receipt: "")
        XCTAssertEqual(jwtOnlyRequest.value(forHTTPHeaderField: ApiConst.authHeader), ApiConst.bearerPrefix + ApiConst.dummyToken)
        XCTAssertNil(jwtOnlyRequest.value(forHTTPHeaderField: ApiConst.deletionReceiptHeader))
    }

    func testケース14_削除ジョブのexampleJSONをデコードしたとき状態が取れることを確認する() throws {
        let inputData14 = """
        {"deletion_id":"del_01J8ZK9A1B","deletion_receipt":"rcpt_01J8ZK9A1B","status":"pending"}
        """
        let job = try JSONDecoder().decode(AccountDeletionJob.self, from: Data(inputData14.utf8))
        XCTAssertEqual(job.deletion_id, "del_01J8ZK9A1B")
        XCTAssertEqual(job.deletion_receipt, "rcpt_01J8ZK9A1B")
        XCTAssertEqual(job.status, AccountDeleteConst.pendingStatus)
        XCTAssertFalse(AccountDeleteModel.shouldClearLocalData(deletionStatus: job.status))
        let statusJSON = """
        {"deletion_id":"del_01J8ZK9A1B","status":"completed"}
        """
        let status = try JSONDecoder().decode(AccountDeletionJob.self, from: Data(statusJSON.utf8))
        XCTAssertNil(status.deletion_receipt)
        XCTAssertEqual(status.status, AccountDeleteConst.completedStatus)
    }

    func testケース15_削除中の409を削除処理中として扱うことを確認する() {
        let inputData15 = ApiConst.deletionInProgressCode
        XCTAssertEqual(inputData15, "ACCOUNT_DELETION_IN_PROGRESS")
        XCTAssertEqual(ApiConst.conflictStatus, 409)
        XCTAssertEqual(ApiFault.deletionInProgress, .deletionInProgress)
    }

    @MainActor
    func testケース16_削除中は読み込みを出すため実行中フラグが立つことを確認する() async throws {
        let inputData16 = try Self.makeModel()
        inputData16.accountDeleteStep = .confirm
        XCTAssertFalse(inputData16.accountDeleteInFlight)
        await inputData16.deleteAccount(apiSucceeded: false)
        XCTAssertFalse(inputData16.accountDeleteInFlight)
        XCTAssertEqual(inputData16.accountDeleteStep, .failed)
    }

    @MainActor
    func testケース17_端末消去に失敗したあと再試行するとAPIを呼ばず端末消去だけで終わることを確認する() async throws {
        let inputData17 = try Self.makeModel()
        inputData17.snapshot.hasCompletedOnboarding = true
        inputData17.accountDeleteStep = .confirm
        let folder = inputData17.photoStoreDirectoryForTests
        try FileManager.default.removeItem(at: folder)
        await inputData17.deleteAccount(apiSucceeded: true)
        XCTAssertTrue(inputData17.accountDeleteServerDone)
        XCTAssertTrue(inputData17.snapshot.hasCompletedOnboarding)
        XCTAssertEqual(inputData17.accountDeleteStep, .failed)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        await inputData17.deleteAccount(apiSucceeded: false)
        XCTAssertFalse(inputData17.accountDeleteServerDone)
        XCTAssertFalse(inputData17.snapshot.hasCompletedOnboarding)
        XCTAssertEqual(inputData17.accountDeleteStep, .idle)
    }

    func testケース18_保存済みの削除資格があるとき起動時に再開することを確認する() {
        let inputData18 = "rcpt_01J8ZK9A1B"
        XCTAssertTrue(AccountDeleteModel.shouldResume(receipt: inputData18, requestKey: "", serverDone: false))
        XCTAssertTrue(AccountDeleteModel.shouldResume(receipt: "", requestKey: "req_01J8ZK9A1B", serverDone: false))
        XCTAssertTrue(AccountDeleteModel.shouldResume(receipt: "", requestKey: "", serverDone: true))
        XCTAssertTrue(AccountDeleteModel.shouldResume(receipt: "", requestKey: "", serverDone: false, remoteFollow: true))
        XCTAssertFalse(AccountDeleteModel.shouldResume(receipt: "", requestKey: "", serverDone: false))
    }

    func testケース19_照会と再受付に上限があることを確認する() {
        let inputData19 = AccountDeleteConst.maxPollAttempts
        XCTAssertTrue(AccountDeleteModel.shouldKeepPolling(attempt: 0))
        XCTAssertFalse(AccountDeleteModel.shouldKeepPolling(attempt: inputData19))
        XCTAssertTrue(AccountDeleteModel.shouldReaccept(attempt: 0))
        XCTAssertFalse(AccountDeleteModel.shouldReaccept(attempt: AccountDeleteConst.maxAcceptAttempts))
    }

    func testケース20_読み込み表示の文言を読み上げに使うことを確認する() {
        let inputData20 = AccountDeleteConst.deletingMessage
        XCTAssertEqual(LoadingAccessibility.label(message: inputData20), inputData20)
        XCTAssertEqual(LoadingAccessibility.label(message: nil), LoadingConst.accessibilityLabel)
        XCTAssertEqual(LoadingAccessibility.label(message: ""), LoadingConst.accessibilityLabel)
    }

    func testケース21_削除中に世代が変わった保存は旧データを書き戻さないことを確認する() {
        let inputData21 = false
        XCTAssertFalse(AccountDeleteModel.shouldRewriteSnapshot(generationMatches: inputData21))
        XCTAssertTrue(AccountDeleteModel.shouldRewriteSnapshot(generationMatches: true))
    }

    @MainActor
    func testケース22_記録破棄のあと位置更新を受け付けないことを確認する() {
        let inputData22 = WalkTrackingService()
        inputData22.requestPermission()
        XCTAssertTrue(inputData22.acceptsLocationUpdatesForTests)
        inputData22.discard()
        XCTAssertFalse(inputData22.acceptsLocationUpdatesForTests)
        inputData22.start(simulateIfNeeded: true)
        XCTAssertTrue(inputData22.acceptsLocationUpdatesForTests)
    }

    func testケース23_保存データを読めず削除も終わらないとき未読のJSONを守ることを確認する() {
        let inputData23 = false
        XCTAssertTrue(AccountDeleteModel.shouldProtectUnreadSnapshot(deletionFinished: inputData23))
        XCTAssertFalse(AccountDeleteModel.shouldProtectUnreadSnapshot(deletionFinished: true))
    }

    @MainActor
    func testケース24_削除の再開が失敗した起動では保存データを上書きしないことを確認する() async throws {
        let inputData24 = try Self.makeModel()
        inputData24.accountDeleteStep = .failed
        inputData24.noteDeletionResumeAfterLoadFailure()
        XCTAssertTrue(inputData24.keepsStoredSnapshot)
        inputData24.accountDeleteStep = .idle
        inputData24.noteDeletionResumeAfterLoadFailure()
        XCTAssertFalse(inputData24.keepsStoredSnapshot)
    }

    func testケース25_削除で世代が変わったあとは消した体重を戻さないことを確認する() {
        let inputData25 = false
        XCTAssertFalse(AccountDeleteModel.shouldRestoreDeletedRecord(generationMatches: inputData25, serverDone: false))
        XCTAssertFalse(AccountDeleteModel.shouldRestoreDeletedRecord(generationMatches: true, serverDone: true))
        XCTAssertTrue(AccountDeleteModel.shouldRestoreDeletedRecord(generationMatches: true, serverDone: false))
        XCTAssertTrue(AccountDeleteModel.shouldRestoreDeletedRecord(
            generationMatches: false,
            serverDone: false,
            resetClearedRecords: false
        ))
        XCTAssertFalse(AccountDeleteModel.shouldRestoreDeletedRecord(
            generationMatches: false,
            serverDone: false,
            resetClearedRecords: true
        ))
    }

    func testケース26_削除の再開を処理した起動では通常の読み込みへ進まないことを確認する() {
        let inputData26 = true
        XCTAssertTrue(AccountDeleteModel.shouldStopBootstrapAfterDeletionResume(resumed: inputData26))
        XCTAssertFalse(AccountDeleteModel.shouldStopBootstrapAfterDeletionResume(resumed: false))
    }

    func testケース27_401だけでは端末データを消さないことを確認する() {
        let inputData27 = AccountDeleteModel.shouldClearLocalDataAfterUnauthorized()
        XCTAssertFalse(inputData27)
        XCTAssertTrue(AccountDeleteModel.shouldClearLocalDataAfterAccountDeleted())
        XCTAssertTrue(AccountDeleteModel.shouldContinueBootstrapAfterPendingTimeout(
            isLaunchResume: true,
            step: .confirm,
            statusMessage: AccountDeleteConst.deletingMessage
        ))
        XCTAssertFalse(AccountDeleteModel.shouldContinueBootstrapAfterPendingTimeout(
            isLaunchResume: false,
            step: .confirm,
            statusMessage: AccountDeleteConst.deletingMessage
        ))
        XCTAssertTrue(AccountDeleteModel.shouldKeepDeletionPendingAfterPollTimeout(deletionStatus: AccountDeleteConst.pendingStatus))
        XCTAssertFalse(AccountDeleteModel.shouldKeepDeletionPendingAfterPollTimeout(deletionStatus: AccountDeleteConst.failedStatus))
        XCTAssertFalse(AccountDeleteModel.shouldBlockLaunchWhenAppleCodeMissing(isLaunchResume: true, codeAvailable: false, keepsStoredSnapshot: false))
        XCTAssertTrue(AccountDeleteModel.shouldBlockLaunchWhenAppleCodeMissing(isLaunchResume: false, codeAvailable: false, keepsStoredSnapshot: false))
        XCTAssertTrue(AccountDeleteModel.shouldBlockLaunchWhenAppleCodeMissing(isLaunchResume: true, codeAvailable: false, keepsStoredSnapshot: true))
        XCTAssertTrue(AccountDeleteModel.shouldContinueBootstrapAfterDeferredDeletion(step: .idle, hasCredentials: true))
        XCTAssertFalse(AccountDeleteModel.shouldContinueBootstrapAfterDeferredDeletion(step: .idle, hasCredentials: false))
        XCTAssertTrue(AccountDeleteModel.shouldDeferLaunchWhenAppleCodeRejected(isLaunchResume: true, keepsStoredSnapshot: false))
        XCTAssertFalse(AccountDeleteModel.shouldDeferLaunchWhenAppleCodeRejected(isLaunchResume: true, keepsStoredSnapshot: true))
    }

    func testケース28_receipt未取得の削除追跡では再試行キーがあっても照会を続けることを確認する() {
        let inputData28 = true
        XCTAssertTrue(AccountDeleteModel.shouldFollowRemoteDeletion(remoteFollow: inputData28, receipt: ""))
        XCTAssertFalse(AccountDeleteModel.shouldFollowRemoteDeletion(remoteFollow: true, receipt: "rcpt_01J8ZK9A1B"))
        XCTAssertFalse(AccountDeleteModel.shouldFollowRemoteDeletion(remoteFollow: false, receipt: ""))
        XCTAssertFalse(AccountDeleteModel.shouldFollowRemoteDeletion(remoteFollow: true, receipt: "", serverDone: true))
    }

    func testケース32_中断した削除では再試行キーを残すことを確認する() {
        let inputData32 = AccountDeleteModel.shouldKeepDeletionCredentialsAfterFailure()
        XCTAssertTrue(inputData32)
        XCTAssertTrue(AccountDeleteModel.isFailed(deletionStatus: AccountDeleteConst.failedStatus))
    }

    func testケース29_削除の再開が終わらない起動ではホームへ進まないことを確認する() {
        let inputData29 = AccountDeleteStep.failed
        XCTAssertTrue(AccountDeleteModel.shouldBlockLaunchUntilDeletionFinishes(step: inputData29))
        XCTAssertTrue(AccountDeleteModel.shouldBlockLaunchUntilDeletionFinishes(step: .confirm))
        XCTAssertFalse(AccountDeleteModel.shouldBlockLaunchUntilDeletionFinishes(step: .idle))
    }

    @MainActor
    func testケース30_削除に成功したとき記録と距離と旅の状態が残らないことを確認する() async throws {
        let inputData30 = try Self.makeModel()
        inputData30.snapshot = .demo
        inputData30.snapshot.hasCompletedOnboarding = true
        inputData30.accountDeleteStep = .confirm
        await inputData30.deleteAccount(apiSucceeded: true)
        XCTAssertTrue(inputData30.snapshot.routes.isEmpty)
        XCTAssertTrue(inputData30.snapshot.spots.isEmpty)
        XCTAssertTrue(inputData30.snapshot.weightLogs.isEmpty)
        XCTAssertTrue(inputData30.snapshot.stamps.isEmpty)
        XCTAssertEqual(inputData30.snapshot.myWeeklyDistanceKm, 0)
        XCTAssertEqual(inputData30.snapshot.myLifetimeDistanceKm, 0)
        XCTAssertTrue(inputData30.snapshot.journey.distancesKm.isEmpty)
        XCTAssertTrue(inputData30.snapshot.remoteUUIDs.isEmpty)
        XCTAssertFalse(inputData30.snapshot.hasCompletedOnboarding)
    }

    func testケース33_receiptは202の形式の合う値だけ保存することを確認する() {
        let inputData33 = "rcpt_01J8ZK9A1B7f3c9a1e5b8d2f4a6c0e9b"
        XCTAssertTrue(AccountDeleteModel.shouldStoreDeletionReceipt(httpStatus: 202, receipt: inputData33))
        XCTAssertFalse(AccountDeleteModel.shouldStoreDeletionReceipt(httpStatus: 500, receipt: inputData33))
        XCTAssertFalse(AccountDeleteModel.shouldStoreDeletionReceipt(httpStatus: 202, receipt: "rcpt_01J8ZK9A1B"))
        XCTAssertFalse(AccountDeleteModel.isWellFormedDeletionSecret("rcpt_01J8ZK9A1B!aaaaaaaaaaaaaaaa"))
    }

    func testケース31_削除で世代が変わったあとはスポット更新を反映しないことを確認する() {
        let inputData31 = false
        XCTAssertFalse(AccountDeleteModel.shouldApplySpotUpdate(generationMatches: inputData31, serverDone: false))
        XCTAssertFalse(AccountDeleteModel.shouldApplySpotUpdate(generationMatches: true, serverDone: true))
        XCTAssertTrue(AccountDeleteModel.shouldApplySpotUpdate(generationMatches: true, serverDone: false))
    }

    @MainActor
    func testケース34_起動の再試行が重なっても保存データの読み込みは一度だけ進むことを確認する() async throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("account-delete-boot-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let sync = CountingSnapshotSync(
            inner: LocalCoupleSyncService(fileURL: folder.appendingPathComponent("couple-snapshot.json"))
        )
        let store = SpotPhotoStore(directory: folder.appendingPathComponent("photos", isDirectory: true))
        let suite = "account-delete-boot-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        AccountDeleteCredentialStore.clear()
        let inputData34 = AppModel(sync: sync, photoStore: store, inviteDefaults: defaults)
        async let first: Void = inputData34.bootstrap()
        async let second: Void = inputData34.bootstrap()
        _ = await (first, second)
        XCTAssertEqual(sync.loadCount, 1)
        XCTAssertTrue(inputData34.isLoaded)
    }

    @MainActor
    func testケース35_Keychain消去に失敗したとき再試行画面を残し再試行で完了することを確認する() async throws {
        let inputData35 = try Self.makeModel()
        inputData35.snapshot.hasCompletedOnboarding = true
        inputData35.accountDeleteStep = .confirm
        AccountDeleteCredentialStore.clearSucceedsForTests = false
        await inputData35.deleteAccount(apiSucceeded: true)
        XCTAssertTrue(inputData35.accountDeleteServerDone)
        XCTAssertTrue(inputData35.deletionResumeBlocked)
        XCTAssertEqual(inputData35.accountDeleteStep, .failed)
        XCTAssertFalse(inputData35.snapshot.hasCompletedOnboarding)
        AccountDeleteCredentialStore.clearSucceedsForTests = true
        await inputData35.deleteAccount(apiSucceeded: false)
        XCTAssertFalse(inputData35.accountDeleteServerDone)
        XCTAssertFalse(inputData35.deletionResumeBlocked)
        XCTAssertEqual(inputData35.accountDeleteStep, .idle)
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
        AccountDeleteCredentialStore.clearSucceedsForTests = true
        AccountDeleteCredentialStore.clear()
        AccountDeleteConst.pollIntervalNanosecondsForTests = nil
        AccountDeleteURLProtocol.reset()
        return AppModel(sync: sync, photoStore: store, inviteDefaults: defaults)
    }

    @MainActor
    func testケース36_削除APIが202とpendingのあとcompletedなら端末データを消すことを確認する() async throws {
        let receipt = "rcpt_01J8ZK9A1B7f3c9a1e5b8d2f4a6c0e9b"
        let inputData36 = try Self.makeAPIModel()
        inputData36.snapshot.hasCompletedOnboarding = true
        inputData36.accountDeleteStep = .confirm
        var getCount = 0
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE" {
                return (202, Self.jobJSON(status: "pending", receipt: receipt))
            }
            getCount += 1
            XCTAssertEqual(recorded.receipt, receipt)
            XCTAssertNil(recorded.authorization)
            if getCount == 1 {
                return (200, Self.jobJSON(status: "pending", receipt: nil))
            }
            return (200, Self.jobJSON(status: "completed", receipt: nil))
        }
        await inputData36.deleteAccount()
        XCTAssertEqual(getCount, 2)
        XCTAssertFalse(inputData36.snapshot.hasCompletedOnboarding)
        XCTAssertEqual(inputData36.accountDeleteStep, .idle)
        XCTAssertEqual(AccountDeleteURLProtocol.records.filter { $0.method == "DELETE" }.count, 1)
    }

    @MainActor
    func testケース37_削除APIが409ならJWTで照会しcompletedまで端末データを残すことを確認する() async throws {
        let inputData37 = try Self.makeAPIModel()
        inputData37.snapshot.hasCompletedOnboarding = true
        inputData37.accountDeleteStep = .confirm
        var jwtPolls = 0
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE" {
                return (409, #"{"code":"ACCOUNT_DELETION_IN_PROGRESS","message":"削除処理中です"}"#)
            }
            jwtPolls += 1
            XCTAssertNil(recorded.receipt)
            XCTAssertEqual(recorded.authorization, "Bearer mock-token")
            if jwtPolls == 1 {
                return (200, Self.jobJSON(status: "pending", receipt: nil))
            }
            return (200, Self.jobJSON(status: "completed", receipt: nil))
        }
        await inputData37.deleteAccount()
        XCTAssertEqual(jwtPolls, 2)
        XCTAssertFalse(inputData37.snapshot.hasCompletedOnboarding)
        XCTAssertEqual(inputData37.accountDeleteStep, .idle)
    }

    @MainActor
    func testケース38_削除がfailedのあと401なら同じキーで認証なしに再送することを確認する() async throws {
        let receipt = "rcpt_01J8ZK9A1B7f3c9a1e5b8d2f4a6c0e9b"
        let inputData38 = try Self.makeAPIModel()
        inputData38.snapshot.hasCompletedOnboarding = true
        inputData38.accountDeleteStep = .confirm
        var deleteCount = 0
        var sawFailed = false
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE" {
                deleteCount += 1
                if deleteCount == 1 {
                    return (202, Self.jobJSON(status: "pending", receipt: receipt))
                }
                if deleteCount == 2 {
                    XCTAssertEqual(recorded.authorization, "Bearer mock-token")
                    return (401, #"{"code":"UNAUTHORIZED","message":"認証できません"}"#)
                }
                XCTAssertNil(recorded.authorization)
                XCTAssertEqual(recorded.requestKey, AccountDeleteURLProtocol.records.first?.requestKey)
                return (202, Self.jobJSON(status: "pending", receipt: receipt))
            }
            if !sawFailed {
                sawFailed = true
                return (200, Self.jobJSON(status: "failed", receipt: nil))
            }
            return (200, Self.jobJSON(status: "completed", receipt: nil))
        }
        await inputData38.deleteAccount()
        XCTAssertEqual(deleteCount, 3)
        XCTAssertTrue(sawFailed)
        XCTAssertFalse(inputData38.snapshot.hasCompletedOnboarding)
        XCTAssertEqual(inputData38.accountDeleteStep, .idle)
        let keys = Set(AccountDeleteURLProtocol.records.compactMap(\.requestKey))
        XCTAssertEqual(keys.count, 1)
    }

    @MainActor
    func testケース39_再受付が上限に達したら端末データを消さないことを確認する() async throws {
        let receipt = "rcpt_01J8ZK9A1B7f3c9a1e5b8d2f4a6c0e9b"
        let inputData39 = try Self.makeAPIModel()
        inputData39.snapshot.hasCompletedOnboarding = true
        inputData39.accountDeleteStep = .confirm
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE" {
                return (202, Self.jobJSON(status: "pending", receipt: receipt))
            }
            return (404, #"{"code":"NOT_FOUND","message":"見つかりません"}"#)
        }
        await inputData39.deleteAccount()
        let deletes = AccountDeleteURLProtocol.records.filter { $0.method == "DELETE" }.count
        XCTAssertEqual(deletes, AccountDeleteConst.maxAcceptAttempts)
        XCTAssertTrue(inputData39.snapshot.hasCompletedOnboarding)
        XCTAssertEqual(inputData39.accountDeleteStep, .failed)
    }

    @MainActor
    func testケース40_Appleのcodeがない起動では再試行画面で止まらないことを確認する() async throws {
        let inputData40 = try Self.makeAPIModel()
        inputData40.snapshot.hasCompletedOnboarding = true
        await inputData40.persist()
        XCTAssertTrue(AccountDeleteCredentialStore.setRequestKey("req_01J8ZK9A1B7f3c9a1e5b8d2f4a6c0e9b"))
        AccountDeleteURLProtocol.handler = { _ in
            (400, #"{"code":"APPLE_AUTHORIZATION_CODE_REQUIRED","message":"Apple の確認が必要です。もう一度削除してください。"}"#)
        }
        await inputData40.bootstrap()
        XCTAssertFalse(inputData40.deletionResumeBlocked)
        XCTAssertEqual(inputData40.accountDeleteStep, .idle)
        XCTAssertTrue(inputData40.snapshot.hasCompletedOnboarding)
        XCTAssertFalse(AccountDeleteCredentialStore.requestKey().isEmpty)
    }

    @MainActor
    func testケース41_別端末の削除ジョブを見たあとUNAUTHORIZEDなら端末データを消さないことを確認する() async throws {
        let inputData41 = try Self.makeAPIModel()
        inputData41.snapshot.hasCompletedOnboarding = true
        XCTAssertTrue(AccountDeleteCredentialStore.clear())
        XCTAssertTrue(AccountDeleteCredentialStore.requestKey().isEmpty)
        var deletionPolls = 0
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.path.hasSuffix(ApiConst.accountPath), !recorded.path.hasSuffix(ApiConst.accountDeletionPath) {
                return (401, #"{"code":"UNAUTHORIZED","message":"認証できません"}"#)
            }
            guard recorded.path.hasSuffix(ApiConst.accountDeletionPath) else {
                return (401, #"{"code":"UNAUTHORIZED","message":"認証できません"}"#)
            }
            deletionPolls += 1
            if deletionPolls == 1 {
                return (200, Self.jobJSON(status: "pending", receipt: nil))
            }
            return (401, #"{"code":"UNAUTHORIZED","message":"認証できません"}"#)
        }
        await inputData41.resumeAccountDeletionIfNeeded()
        let seen = AccountDeleteURLProtocol.records.map { "\($0.method) \($0.path)" }.joined(separator: ", ")
        XCTAssertGreaterThanOrEqual(deletionPolls, 2, seen)
        XCTAssertTrue(inputData41.snapshot.hasCompletedOnboarding, seen)
        XCTAssertEqual(inputData41.accountDeleteStep, .failed, seen)
    }

    @MainActor
    func testケース43_削除ジョブを見ていない401では端末データを消さないことを確認する() async throws {
        let inputData43 = try Self.makeAPIModel()
        inputData43.snapshot.hasCompletedOnboarding = true
        XCTAssertTrue(AccountDeleteCredentialStore.clear())
        XCTAssertTrue(AccountDeleteCredentialStore.requestKey().isEmpty)
        AccountDeleteURLProtocol.handler = { _ in
            (401, #"{"code":"UNAUTHORIZED","message":"認証できません"}"#)
        }
        await inputData43.resumeAccountDeletionIfNeeded()
        XCTAssertTrue(inputData43.snapshot.hasCompletedOnboarding)
        XCTAssertEqual(inputData43.accountDeleteStep, .failed)
    }

    @MainActor
    func testケース44_削除ジョブ確認後に中断し再開直後のUNAUTHORIZEDでも端末データを消さないことを確認する() async throws {
        let inputData44 = try Self.makeAPIModel()
        inputData44.snapshot.hasCompletedOnboarding = true
        XCTAssertTrue(AccountDeleteCredentialStore.clear())
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.path.hasSuffix(ApiConst.accountPath), !recorded.path.hasSuffix(ApiConst.accountDeletionPath) {
                return (401, #"{"code":"UNAUTHORIZED","message":"認証できません"}"#)
            }
            guard recorded.path.hasSuffix(ApiConst.accountDeletionPath) else {
                return (401, #"{"code":"UNAUTHORIZED","message":"認証できません"}"#)
            }
            return (200, Self.jobJSON(status: "pending", receipt: nil))
        }
        await inputData44.resumeAccountDeletionIfNeeded()
        XCTAssertTrue(inputData44.snapshot.hasCompletedOnboarding)
        XCTAssertEqual(inputData44.accountDeleteStep, .confirm)
        AccountDeleteURLProtocol.handler = { _ in
            (401, #"{"code":"UNAUTHORIZED","message":"認証できません"}"#)
        }
        await inputData44.resumeAccountDeletionIfNeeded()
        XCTAssertTrue(inputData44.snapshot.hasCompletedOnboarding)
        XCTAssertEqual(inputData44.accountDeleteStep, .failed)
    }

    @MainActor
    func testケース45_削除中の409のあとジョブを見てUNAUTHORIZEDなら端末データを消さないことを確認する() async throws {
        let inputData45 = try Self.makeAPIModel()
        inputData45.snapshot.hasCompletedOnboarding = true
        inputData45.accountDeleteStep = .confirm
        var deletionPolls = 0
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.path.hasSuffix(ApiConst.accountPath), !recorded.path.hasSuffix(ApiConst.accountDeletionPath) {
                return (409, #"{"code":"ACCOUNT_DELETION_IN_PROGRESS","message":"削除処理中です"}"#)
            }
            guard recorded.path.hasSuffix(ApiConst.accountDeletionPath) else {
                return (401, #"{"code":"UNAUTHORIZED","message":"認証できません"}"#)
            }
            deletionPolls += 1
            if deletionPolls == 1 {
                return (200, Self.jobJSON(status: "pending", receipt: nil))
            }
            return (401, #"{"code":"UNAUTHORIZED","message":"認証できません"}"#)
        }
        await inputData45.deleteAccount()
        XCTAssertTrue(inputData45.snapshot.hasCompletedOnboarding)
        XCTAssertEqual(inputData45.accountDeleteStep, .failed)
    }

    @MainActor
    func testケース47_削除追跡中にcodeなしの400でも起動の再試行でホームへ進めることを確認する() async throws {
        let inputData47 = try Self.makeAPIModel()
        inputData47.snapshot.hasCompletedOnboarding = true
        await inputData47.persist()
        XCTAssertTrue(AccountDeleteCredentialStore.setRequestKey("req_01J8ZK9A1B7f3c9a1e5b8d2f4a6c0e9b"))
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.path.hasSuffix(ApiConst.accountPath), !recorded.path.hasSuffix(ApiConst.accountDeletionPath) {
                return (409, #"{"code":"ACCOUNT_DELETION_IN_PROGRESS","message":"削除処理中です"}"#)
            }
            guard recorded.path.hasSuffix(ApiConst.accountDeletionPath) else {
                return (200, "{}")
            }
            return (200, Self.jobJSON(status: "pending", receipt: nil))
        }
        await inputData47.bootstrap()
        XCTAssertEqual(inputData47.accountDeleteStep, .confirm)
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.path.hasSuffix(ApiConst.accountPath), !recorded.path.hasSuffix(ApiConst.accountDeletionPath) {
                return (400, #"{"code":"APPLE_AUTHORIZATION_CODE_REQUIRED","message":"Apple の確認が必要です。もう一度削除してください。"}"#)
            }
            guard recorded.path.hasSuffix(ApiConst.accountDeletionPath) else {
                return (200, "{}")
            }
            return (200, Self.jobJSON(status: "failed", receipt: nil))
        }
        await inputData47.bootstrap()
        XCTAssertFalse(inputData47.deletionResumeBlocked)
        XCTAssertEqual(inputData47.accountDeleteStep, .idle)
        XCTAssertTrue(inputData47.snapshot.hasCompletedOnboarding)
        XCTAssertFalse(AccountDeleteCredentialStore.requestKey().isEmpty)
    }

    @MainActor
    func testケース46_削除失敗を見たあとの401では端末データを消さないことを確認する() async throws {
        let inputData46 = try Self.makeAPIModel()
        inputData46.snapshot.hasCompletedOnboarding = true
        XCTAssertTrue(AccountDeleteCredentialStore.clear())
        var deletionPolls = 0
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.path.hasSuffix(ApiConst.accountPath), !recorded.path.hasSuffix(ApiConst.accountDeletionPath) {
                return (401, #"{"code":"UNAUTHORIZED","message":"認証できません"}"#)
            }
            guard recorded.path.hasSuffix(ApiConst.accountDeletionPath) else {
                return (401, #"{"code":"UNAUTHORIZED","message":"認証できません"}"#)
            }
            deletionPolls += 1
            if deletionPolls == 1 {
                return (200, Self.jobJSON(status: "pending", receipt: nil))
            }
            return (200, Self.jobJSON(status: "failed", receipt: nil))
        }
        await inputData46.resumeAccountDeletionIfNeeded()
        XCTAssertGreaterThanOrEqual(deletionPolls, 2)
        XCTAssertTrue(inputData46.snapshot.hasCompletedOnboarding)
        XCTAssertEqual(inputData46.accountDeleteStep, .failed)
        AccountDeleteURLProtocol.handler = { recorded in
            guard recorded.path.hasSuffix(ApiConst.accountDeletionPath) else {
                return (401, #"{"code":"UNAUTHORIZED","message":"認証できません"}"#)
            }
            return (401, #"{"code":"UNAUTHORIZED","message":"認証できません"}"#)
        }
        await inputData46.resumeAccountDeletionIfNeeded()
        XCTAssertTrue(inputData46.snapshot.hasCompletedOnboarding)
        XCTAssertEqual(inputData46.accountDeleteStep, .failed)
    }

    @MainActor
    func testケース48_pendingのあとDELETEがfailedなら401でも端末データを消さないことを確認する() async throws {
        let inputData48 = try Self.makeAPIModel()
        inputData48.snapshot.hasCompletedOnboarding = true
        XCTAssertTrue(AccountDeleteCredentialStore.clear())
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.path.hasSuffix(ApiConst.accountPath), !recorded.path.hasSuffix(ApiConst.accountDeletionPath) {
                return (401, #"{"code":"UNAUTHORIZED","message":"認証できません"}"#)
            }
            guard recorded.path.hasSuffix(ApiConst.accountDeletionPath) else {
                return (401, #"{"code":"UNAUTHORIZED","message":"認証できません"}"#)
            }
            return (200, Self.jobJSON(status: "pending", receipt: nil))
        }
        await inputData48.resumeAccountDeletionIfNeeded()
        XCTAssertTrue(inputData48.snapshot.hasCompletedOnboarding)
        XCTAssertEqual(inputData48.accountDeleteStep, .confirm)
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.path.hasSuffix(ApiConst.accountPath), !recorded.path.hasSuffix(ApiConst.accountDeletionPath) {
                return (202, Self.jobJSON(status: "failed", receipt: nil))
            }
            guard recorded.path.hasSuffix(ApiConst.accountDeletionPath) else {
                return (401, #"{"code":"UNAUTHORIZED","message":"認証できません"}"#)
            }
            return (401, #"{"code":"UNAUTHORIZED","message":"認証できません"}"#)
        }
        await inputData48.resumeAccountDeletionIfNeeded()
        XCTAssertTrue(inputData48.snapshot.hasCompletedOnboarding)
        XCTAssertEqual(inputData48.accountDeleteStep, .failed)
    }

    @MainActor
    func testケース49_ACCOUNT_DELETEDなら端末データを消すことを確認する() async throws {
        let inputData49 = try Self.makeAPIModel()
        inputData49.snapshot.hasCompletedOnboarding = true
        XCTAssertTrue(AccountDeleteCredentialStore.clear())
        AccountDeleteURLProtocol.handler = { _ in
            (401, #"{"code":"ACCOUNT_DELETED","message":"このアカウントは削除されています。"}"#)
        }
        await inputData49.resumeAccountDeletionIfNeeded()
        XCTAssertFalse(inputData49.snapshot.hasCompletedOnboarding)
        XCTAssertEqual(inputData49.accountDeleteStep, .idle)
    }

    @MainActor
    func testケース50_起動時の再開がpendingのまま時間切れでもホームへ進めることを確認する() async throws {
        let inputData50 = try Self.makeAPIModel()
        inputData50.snapshot.hasCompletedOnboarding = true
        await inputData50.persist()
        XCTAssertTrue(AccountDeleteCredentialStore.setRequestKey("req_01J8ZK9A1B7f3c9a1e5b8d2f4a6c0e9b"))
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE" {
                return (202, Self.jobJSON(status: "pending", receipt: "rcpt_01J8ZK9A1B7f3c9a1e5b8d2f4a6c0e9b"))
            }
            guard recorded.path.hasSuffix(ApiConst.accountDeletionPath) else {
                return (200, "{}")
            }
            return (200, Self.jobJSON(status: "pending", receipt: nil))
        }
        await inputData50.bootstrap()
        XCTAssertFalse(inputData50.deletionResumeBlocked)
        XCTAssertEqual(inputData50.statusMessage, AccountDeleteConst.deletingMessage)
        XCTAssertTrue(inputData50.snapshot.hasCompletedOnboarding)
        XCTAssertTrue(inputData50.isLoaded)
    }

    @MainActor
    func testケース42_照会が上限でもpendingなら失敗にしないことを確認する() async throws {
        let receipt = "rcpt_01J8ZK9A1B7f3c9a1e5b8d2f4a6c0e9b"
        let inputData42 = try Self.makeAPIModel()
        inputData42.snapshot.hasCompletedOnboarding = true
        inputData42.accountDeleteStep = .confirm
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE" {
                return (202, Self.jobJSON(status: "pending", receipt: receipt))
            }
            return (200, Self.jobJSON(status: "pending", receipt: nil))
        }
        await inputData42.deleteAccount()
        XCTAssertEqual(inputData42.accountDeleteStep, .confirm)
        XCTAssertEqual(inputData42.statusMessage, AccountDeleteConst.deletingMessage)
        XCTAssertTrue(inputData42.snapshot.hasCompletedOnboarding)
        XCTAssertFalse(AccountDeleteCredentialStore.receipt().isEmpty)
    }

    @MainActor
    func testケース51_起動時にACCOUNT_DELETEDなら端末データを消すことを確認する() async throws {
        let inputData51 = try Self.makeAPIModel()
        inputData51.snapshot.hasCompletedOnboarding = true
        await inputData51.persist()
        AccountDeleteURLProtocol.handler = { _ in
            (401, #"{"code":"ACCOUNT_DELETED","message":"このアカウントは削除されています。"}"#)
        }
        await inputData51.bootstrap()
        XCTAssertFalse(inputData51.snapshot.hasCompletedOnboarding)
    }

    @MainActor
    func testケース52_起動時のUNAUTHORIZEDでは端末データを消さないことを確認する() async throws {
        let inputData52 = try Self.makeAPIModel()
        inputData52.snapshot.hasCompletedOnboarding = true
        await inputData52.persist()
        AccountDeleteURLProtocol.handler = { _ in
            (401, #"{"code":"UNAUTHORIZED","message":"認証できません"}"#)
        }
        await inputData52.bootstrap()
        XCTAssertTrue(inputData52.snapshot.hasCompletedOnboarding)
    }

    @MainActor
    func testケース53_起動時にAppleのcodeが無効でも再試行画面で止めないことを確認する() async throws {
        let inputData53 = try Self.makeAPIModel()
        inputData53.snapshot.hasCompletedOnboarding = true
        await inputData53.persist()
        XCTAssertTrue(AccountDeleteCredentialStore.setRequestKey("req_01J8ZK9A1B7f3c9a1e5b8d2f4a6c0e9b"))
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE" {
                return (400, #"{"code":"APPLE_AUTHORIZATION_CODE_INVALID","message":"Apple の確認ができませんでした。"}"#)
            }
            return (200, "{}")
        }
        await inputData53.bootstrap()
        XCTAssertFalse(inputData53.deletionResumeBlocked)
        XCTAssertEqual(inputData53.accountDeleteStep, .idle)
        XCTAssertTrue(inputData53.snapshot.hasCompletedOnboarding)
        XCTAssertFalse(AccountDeleteCredentialStore.requestKey().isEmpty)
    }

    @MainActor
    func testケース54_起動時にAppleの利用者が一致しなくても再試行画面で止めないことを確認する() async throws {
        let inputData54 = try Self.makeAPIModel()
        inputData54.snapshot.hasCompletedOnboarding = true
        await inputData54.persist()
        XCTAssertTrue(AccountDeleteCredentialStore.setRequestKey("req_01J8ZK9A1B7f3c9a1e5b8d2f4a6c0e9b"))
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE" {
                return (400, #"{"code":"APPLE_SUBJECT_MISMATCH","message":"Apple の利用者が一致しません。"}"#)
            }
            return (200, "{}")
        }
        await inputData54.bootstrap()
        XCTAssertFalse(inputData54.deletionResumeBlocked)
        XCTAssertEqual(inputData54.accountDeleteStep, .idle)
        XCTAssertTrue(inputData54.snapshot.hasCompletedOnboarding)
        XCTAssertFalse(AccountDeleteCredentialStore.requestKey().isEmpty)
    }

    @MainActor
    func testケース55_起動時のACCOUNT_DELETEDで端末消去に失敗したら再試行画面を出すことを確認する() async throws {
        let inputData55 = try Self.makeAPIModel()
        inputData55.snapshot.hasCompletedOnboarding = true
        await inputData55.persist()
        let folder = inputData55.photoStoreDirectoryForTests
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.path.hasSuffix(ApiConst.mePath) {
                try? FileManager.default.removeItem(at: folder)
                return (401, #"{"code":"ACCOUNT_DELETED","message":"このアカウントは削除されています。"}"#)
            }
            return (401, #"{"code":"ACCOUNT_DELETED","message":"このアカウントは削除されています。"}"#)
        }
        await inputData55.bootstrap()
        XCTAssertTrue(inputData55.snapshot.hasCompletedOnboarding)
        XCTAssertEqual(inputData55.accountDeleteStep, .failed)
        XCTAssertTrue(inputData55.deletionResumeBlocked)
        XCTAssertTrue(inputData55.accountDeleteServerDone)
    }

    @MainActor
    func testケース56_receipt取得後のAppleの400でも起動の再試行でホームへ進めることを確認する() async throws {
        let receipt = "rcpt_01J8ZK9A1B7f3c9a1e5b8d2f4a6c0e9b"
        let inputData56 = try Self.makeAPIModel()
        inputData56.snapshot.hasCompletedOnboarding = true
        await inputData56.persist()
        XCTAssertTrue(AccountDeleteCredentialStore.setRequestKey("req_01J8ZK9A1B7f3c9a1e5b8d2f4a6c0e9b"))
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.path.hasSuffix(ApiConst.accountPath), !recorded.path.hasSuffix(ApiConst.accountDeletionPath) {
                return (409, #"{"code":"ACCOUNT_DELETION_IN_PROGRESS","message":"削除処理中です"}"#)
            }
            guard recorded.path.hasSuffix(ApiConst.accountDeletionPath) else {
                return (200, "{}")
            }
            return (200, Self.jobJSON(status: "pending", receipt: nil))
        }
        await inputData56.bootstrap()
        XCTAssertEqual(inputData56.accountDeleteStep, .confirm)
        var deleteCount = 0
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE" {
                deleteCount += 1
                if deleteCount == 1 {
                    return (202, Self.jobJSON(status: "pending", receipt: receipt))
                }
                return (400, #"{"code":"APPLE_AUTHORIZATION_CODE_INVALID","message":"Apple の確認ができませんでした。"}"#)
            }
            if recorded.path.hasSuffix(ApiConst.accountDeletionPath) {
                return (401, #"{"code":"UNAUTHORIZED","message":"認証できません"}"#)
            }
            return (200, "{}")
        }
        await inputData56.bootstrap()
        XCTAssertGreaterThanOrEqual(deleteCount, 2)
        XCTAssertFalse(inputData56.deletionResumeBlocked)
        XCTAssertEqual(inputData56.accountDeleteStep, .idle)
        XCTAssertTrue(inputData56.snapshot.hasCompletedOnboarding)
        XCTAssertFalse(AccountDeleteCredentialStore.requestKey().isEmpty)
    }

    @MainActor
    func testケース57_再受付がpendingでreceiptなしでも照会上限では失敗にしないことを確認する() async throws {
        let inputData57 = try Self.makeAPIModel()
        inputData57.snapshot.hasCompletedOnboarding = true
        inputData57.accountDeleteStep = .confirm
        XCTAssertTrue(AccountDeleteCredentialStore.setRequestKey("req_01J8ZK9A1B7f3c9a1e5b8d2f4a6c0e9b"))
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE" {
                return (202, Self.jobJSON(status: "pending", receipt: nil))
            }
            return (200, Self.jobJSON(status: "failed", receipt: nil))
        }
        await inputData57.deleteAccount()
        XCTAssertEqual(inputData57.accountDeleteStep, .confirm)
        XCTAssertEqual(inputData57.statusMessage, AccountDeleteConst.deletingMessage)
        XCTAssertTrue(inputData57.snapshot.hasCompletedOnboarding)
        XCTAssertTrue(AccountDeleteCredentialStore.receipt().isEmpty)
    }

    @MainActor
    func testケース58_開いたままの保存がACCOUNT_DELETEDなら端末データを消すことを確認する() async throws {
        let inputData58 = try Self.makeAPIModel()
        inputData58.snapshot.hasCompletedOnboarding = true
        await inputData58.persist()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.path.hasSuffix(ApiConst.weightsPath) {
                return (401, #"{"code":"ACCOUNT_DELETED","message":"このアカウントは削除されています。"}"#)
            }
            return (200, "{}")
        }
        inputData58.recordWeight(62.4)
        for _ in 0..<50 where inputData58.snapshot.hasCompletedOnboarding {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertFalse(inputData58.snapshot.hasCompletedOnboarding)
        XCTAssertEqual(inputData58.accountDeleteStep, .idle)
    }

    @MainActor
    func testケース59_開いたままの保存がUNAUTHORIZEDなら端末データを消さないことを確認する() async throws {
        let inputData59 = try Self.makeAPIModel()
        inputData59.snapshot.hasCompletedOnboarding = true
        await inputData59.persist()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.path.hasSuffix(ApiConst.weightsPath) {
                return (401, #"{"code":"UNAUTHORIZED","message":"認証できません"}"#)
            }
            return (200, "{}")
        }
        inputData59.recordWeight(62.4)
        try await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertTrue(inputData59.snapshot.hasCompletedOnboarding)
        XCTAssertEqual(inputData59.statusMessage, ApiConst.saveFailed)
    }

    @MainActor
    func testケース61_同じ世代のACCOUNT_DELETEDが重なっても再登録後のデータを消さないことを確認する() async throws {
        let inputData61 = try Self.makeAPIModel()
        inputData61.snapshot.hasCompletedOnboarding = true
        await inputData61.persist()
        inputData61.noteRemoteWriteFailure(ApiFault.accountDeleted)
        inputData61.noteRemoteWriteFailure(ApiFault.accountDeleted)
        for _ in 0..<50 where inputData61.snapshot.hasCompletedOnboarding {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertFalse(inputData61.snapshot.hasCompletedOnboarding)
        inputData61.snapshot.hasCompletedOnboarding = true
        await inputData61.persist()
        try await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertTrue(inputData61.snapshot.hasCompletedOnboarding)
        XCTAssertEqual(inputData61.accountDeleteStep, .idle)
    }

    @MainActor
    func testケース62_開いたままの保存がACCOUNT_DELETEDで端末消去に失敗したら再試行画面を出すことを確認する() async throws {
        let inputData62 = try Self.makeAPIModel()
        inputData62.snapshot.hasCompletedOnboarding = true
        await inputData62.persist()
        let folder = inputData62.photoStoreDirectoryForTests
        try FileManager.default.removeItem(at: folder)
        inputData62.noteRemoteWriteFailure(ApiFault.accountDeleted)
        for _ in 0..<50 where inputData62.accountDeleteStep != .failed || !inputData62.deletionResumeBlocked {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertTrue(inputData62.snapshot.hasCompletedOnboarding)
        XCTAssertEqual(inputData62.accountDeleteStep, .failed)
        XCTAssertTrue(inputData62.deletionResumeBlocked)
        XCTAssertTrue(inputData62.accountDeleteServerDone)
    }

    @MainActor
    func testケース63_保存時の消去中に削除を再開しても再登録後のデータを消さないことを確認する() async throws {
        let inputData63 = try Self.makeAPIModel()
        inputData63.snapshot.hasCompletedOnboarding = true
        await inputData63.persist()
        inputData63.noteRemoteWriteFailure(ApiFault.accountDeleted)
        await inputData63.deleteAccount(apiSucceeded: true)
        for _ in 0..<50 where inputData63.snapshot.hasCompletedOnboarding {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertFalse(inputData63.snapshot.hasCompletedOnboarding)
        inputData63.snapshot.hasCompletedOnboarding = true
        await inputData63.persist()
        try await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertTrue(inputData63.snapshot.hasCompletedOnboarding)
        XCTAssertEqual(inputData63.accountDeleteStep, .idle)
    }

    @MainActor
    func testケース64_体重削除がACCOUNT_DELETEDのとき端末データを消すことを確認する() async throws {
        let inputData64 = try Self.makeAPIModel()
        inputData64.snapshot.hasCompletedOnboarding = true
        let log = WeightLog(weightKg: 62.4)
        inputData64.snapshot.weightLogs = [log]
        await inputData64.persist()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.hasPrefix(ApiConst.weightsPath) {
                return (401, #"{"code":"ACCOUNT_DELETED","message":"このアカウントは削除されています。"}"#)
            }
            return (200, "{}")
        }
        inputData64.deleteWeight(log)
        for _ in 0..<50 where inputData64.snapshot.hasCompletedOnboarding {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertFalse(inputData64.snapshot.hasCompletedOnboarding)
        XCTAssertTrue(inputData64.snapshot.weightLogs.isEmpty)
    }

    @MainActor
    func testケース65_散歩削除がACCOUNT_DELETEDのとき端末データを消すことを確認する() async throws {
        let inputData65 = try Self.makeAPIModel()
        inputData65.snapshot.hasCompletedOnboarding = true
        let route = WalkRoute(
            name: "朝",
            startedAt: Date(),
            points: [],
            distanceKm: 1,
            remoteID: "walk_01J8ZM1A2B"
        )
        inputData65.snapshot.routes = [route]
        await inputData65.persist()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.hasPrefix(ApiConst.walksPath) {
                return (401, #"{"code":"ACCOUNT_DELETED","message":"このアカウントは削除されています。"}"#)
            }
            return (200, "{}")
        }
        inputData65.deleteRoute(id: route.id)
        for _ in 0..<50 where inputData65.snapshot.hasCompletedOnboarding {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertFalse(inputData65.snapshot.hasCompletedOnboarding)
        XCTAssertTrue(inputData65.snapshot.routes.isEmpty)
    }

    @MainActor
    func testケース66_スポット削除がACCOUNT_DELETEDのとき端末データを消すことを確認する() async throws {
        let inputData66 = try Self.makeAPIModel()
        inputData66.snapshot.hasCompletedOnboarding = true
        let spot = FavoriteSpot(
            name: "ベンチ",
            memo: "",
            point: GeoPoint(latitude: 35.68, longitude: 139.76),
            remoteID: "spot_01J8ZM2C3D"
        )
        inputData66.snapshot.spots = [spot]
        await inputData66.persist()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.hasPrefix(ApiConst.spotsPath) {
                return (401, #"{"code":"ACCOUNT_DELETED","message":"このアカウントは削除されています。"}"#)
            }
            return (200, "{}")
        }
        inputData66.deleteSpot(id: spot.id)
        for _ in 0..<50 where inputData66.snapshot.hasCompletedOnboarding {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertFalse(inputData66.snapshot.hasCompletedOnboarding)
        XCTAssertTrue(inputData66.snapshot.spots.isEmpty)
    }

    @MainActor
    func testケース67_作成直後の削除がACCOUNT_DELETEDのとき端末データを消すことを確認する() async throws {
        let inputData67 = try Self.makeAPIModel()
        inputData67.snapshot.hasCompletedOnboarding = true
        await inputData67.persist()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "POST", recorded.path == ApiConst.spotsPath {
                return (201, Self.createdSpotJSON)
            }
            if recorded.method == "DELETE", recorded.path.hasPrefix(ApiConst.spotsPath) {
                return (401, #"{"code":"ACCOUNT_DELETED","message":"このアカウントは削除されています。"}"#)
            }
            return (200, "{}")
        }
        inputData67.addSpot(name: "ベンチ", memo: "", point: GeoPoint(latitude: 35.68, longitude: 139.76))
        let spotID = inputData67.snapshot.spots[0].id
        inputData67.deleteSpot(id: spotID)
        for _ in 0..<50 where inputData67.snapshot.hasCompletedOnboarding {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertFalse(inputData67.snapshot.hasCompletedOnboarding)
    }

    @MainActor
    func testケース68_全コースのリセット中にACCOUNT_DELETEDを受けたとき端末データを消すことを確認する() async throws {
        let inputData68 = try Self.makeAPIModel()
        inputData68.snapshot.hasCompletedOnboarding = true
        await inputData68.persist()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.path.hasSuffix(ApiConst.meDataPath) {
                return (401, #"{"code":"ACCOUNT_DELETED","message":"このアカウントは削除されています。"}"#)
            }
            return (200, "{}")
        }
        inputData68.resetAllJourneyCourses()
        for _ in 0..<50 where inputData68.snapshot.hasCompletedOnboarding {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertFalse(inputData68.snapshot.hasCompletedOnboarding)
        XCTAssertFalse(AccountDeleteURLProtocol.records.contains(where: { $0.path.hasSuffix(ApiConst.mePath) }))
    }

    @MainActor
    func testケース69_削除完了待ちのあと再登録したとき遅れて完了した削除が新しいデータを消さないことを確認する() async throws {
        let receipt = "rcpt_01J8ZK9A1B7f3c9a1e5b8d2f4a6c0e9b"
        let inputData69 = try Self.makeAPIModel()
        AccountDeleteConst.pollIntervalNanosecondsForTests = 20_000_000
        inputData69.snapshot.hasCompletedOnboarding = true
        inputData69.accountDeleteStep = .confirm
        let completion = CompletionGate()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.hasSuffix(ApiConst.accountPath) {
                return (202, Self.jobJSON(status: "pending", receipt: receipt))
            }
            if recorded.path.hasSuffix(ApiConst.accountDeletionPath) {
                if completion.allowCompleted {
                    return (200, Self.jobJSON(status: "completed", receipt: nil))
                }
                return (200, Self.jobJSON(status: "pending", receipt: nil))
            }
            return (200, "{}")
        }
        let deletion = Task { await inputData69.deleteAccount() }
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.path.hasSuffix(ApiConst.accountDeletionPath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        inputData69.noteRemoteWriteFailure(ApiFault.accountDeleted)
        for _ in 0..<50 where inputData69.snapshot.hasCompletedOnboarding {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertFalse(inputData69.snapshot.hasCompletedOnboarding)
        inputData69.snapshot.hasCompletedOnboarding = true
        await inputData69.persist()
        completion.allowCompleted = true
        await deletion.value
        try await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertTrue(inputData69.snapshot.hasCompletedOnboarding)
    }

    @MainActor
    func testケース70_リセット中のloadMeがACCOUNT_DELETEDのとき端末データを消すことを確認する() async throws {
        let inputData70 = try Self.makeAPIModel()
        inputData70.snapshot.hasCompletedOnboarding = true
        await inputData70.persist()
        let resetHold = ResponseHold()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.path.hasSuffix(ApiConst.meDataPath) {
                resetHold.waitUntilOpen()
                return (200, "{}")
            }
            if recorded.path.hasSuffix(ApiConst.mePath) {
                return (401, #"{"code":"ACCOUNT_DELETED","message":"このアカウントは削除されています。"}"#)
            }
            return (200, "{}")
        }
        inputData70.resetAllJourneyCourses()
        for _ in 0..<50 where !inputData70.isResetting {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertTrue(inputData70.isResetting)
        await inputData70.loadMe()
        for _ in 0..<50 where inputData70.snapshot.hasCompletedOnboarding {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertFalse(inputData70.snapshot.hasCompletedOnboarding)
        resetHold.open()
        XCTAssertTrue(AccountDeleteURLProtocol.records.contains(where: { $0.path.hasSuffix(ApiConst.mePath) }))
    }

    @MainActor
    func testケース71_再登録後に届いた古いgetMeのACCOUNT_DELETEDでは新しいデータを消さないことを確認する() async throws {
        let inputData71 = try Self.makeAPIModel()
        inputData71.snapshot.hasCompletedOnboarding = true
        await inputData71.persist()
        let meHold = ResponseHold()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.path.hasSuffix(ApiConst.mePath) {
                meHold.waitUntilOpen()
                return (401, #"{"code":"ACCOUNT_DELETED","message":"このアカウントは削除されています。"}"#)
            }
            return (200, "{}")
        }
        let loading = Task { await inputData71.loadMe() }
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.path.hasSuffix(ApiConst.mePath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        inputData71.noteRemoteWriteFailure(ApiFault.accountDeleted)
        for _ in 0..<50 where inputData71.snapshot.hasCompletedOnboarding {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertFalse(inputData71.snapshot.hasCompletedOnboarding)
        inputData71.snapshot.hasCompletedOnboarding = true
        await inputData71.persist()
        meHold.open()
        await loading.value
        try await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertTrue(inputData71.snapshot.hasCompletedOnboarding)
    }

    @MainActor
    func testケース72_再登録後に届いた古い保存のACCOUNT_DELETEDでは新しいデータを消さないことを確認する() async throws {
        let inputData72 = try Self.makeAPIModel()
        inputData72.snapshot.hasCompletedOnboarding = true
        await inputData72.persist()
        let saveHold = ResponseHold()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "POST", recorded.path.hasPrefix(ApiConst.weightsPath) {
                saveHold.waitUntilOpen()
                return (401, #"{"code":"ACCOUNT_DELETED","message":"このアカウントは削除されています。"}"#)
            }
            return (200, "{}")
        }
        inputData72.recordWeight(62.4)
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.method == "POST" && $0.path.hasPrefix(ApiConst.weightsPath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        inputData72.noteRemoteWriteFailure(ApiFault.accountDeleted)
        for _ in 0..<50 where inputData72.snapshot.hasCompletedOnboarding {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertFalse(inputData72.snapshot.hasCompletedOnboarding)
        inputData72.snapshot.hasCompletedOnboarding = true
        await inputData72.persist()
        saveHold.open()
        try await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertTrue(inputData72.snapshot.hasCompletedOnboarding)
    }

    @MainActor
    func testケース73_再登録後に届いた古い削除受付のreceiptを保存しないことを確認する() async throws {
        let receipt = "rcpt_01J8ZK9A1B7f3c9a1e5b8d2f4a6c0e9b"
        let inputData73 = try Self.makeAPIModel()
        inputData73.snapshot.hasCompletedOnboarding = true
        inputData73.accountDeleteStep = .confirm
        await inputData73.persist()
        let acceptHold = ResponseHold()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.hasSuffix(ApiConst.accountPath) {
                acceptHold.waitUntilOpen()
                return (202, Self.jobJSON(status: "pending", receipt: receipt))
            }
            return (200, Self.jobJSON(status: "pending", receipt: nil))
        }
        let deletion = Task { await inputData73.deleteAccount() }
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.method == "DELETE" && $0.path.hasSuffix(ApiConst.accountPath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        inputData73.noteRemoteWriteFailure(ApiFault.accountDeleted)
        for _ in 0..<50 where inputData73.snapshot.hasCompletedOnboarding {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertFalse(inputData73.snapshot.hasCompletedOnboarding)
        inputData73.snapshot.hasCompletedOnboarding = true
        await inputData73.persist()
        acceptHold.open()
        await deletion.value
        try await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertTrue(inputData73.snapshot.hasCompletedOnboarding)
        XCTAssertTrue(AccountDeleteCredentialStore.receipt().isEmpty)
    }

    @MainActor
    func testケース74_削除追跡が失敗したとき隠していた散歩を戻すことを確認する() async throws {
        let inputData74 = try Self.makeAPIModel()
        inputData74.snapshot.hasCompletedOnboarding = true
        let route = WalkRoute(
            name: "朝",
            startedAt: Date(),
            points: [],
            distanceKm: 1,
            remoteID: "walk_01J8ZM1A2B"
        )
        inputData74.snapshot.routes = [route]
        await inputData74.persist()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.hasPrefix(ApiConst.walksPath) {
                return (409, #"{"code":"ACCOUNT_DELETION_IN_PROGRESS","message":"アカウントを削除しています。"}"#)
            }
            return (500, #"{"code":"INTERNAL","message":"失敗"}"#)
        }
        inputData74.deleteRoute(id: route.id)
        for _ in 0..<80 where inputData74.accountDeleteStep != .failed || inputData74.snapshot.routes.isEmpty {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertEqual(inputData74.accountDeleteStep, .failed)
        XCTAssertEqual(inputData74.snapshot.routes.map(\.id), [route.id])
        XCTAssertFalse(inputData74.hiddenWalkRemoteIDs.contains("walk_01J8ZM1A2B"))
    }

    @MainActor
    func testケース75_削除追跡が失敗したとき隠していたスポットを戻すことを確認する() async throws {
        let inputData75 = try Self.makeAPIModel()
        inputData75.snapshot.hasCompletedOnboarding = true
        let spot = FavoriteSpot(
            name: "ベンチ",
            memo: "",
            point: GeoPoint(latitude: 35.68, longitude: 139.76),
            remoteID: "spot_01J8ZM2C3D"
        )
        inputData75.snapshot.spots = [spot]
        await inputData75.persist()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.hasPrefix(ApiConst.spotsPath) {
                return (409, #"{"code":"ACCOUNT_DELETION_IN_PROGRESS","message":"アカウントを削除しています。"}"#)
            }
            return (500, #"{"code":"INTERNAL","message":"失敗"}"#)
        }
        inputData75.deleteSpot(id: spot.id)
        for _ in 0..<80 where inputData75.accountDeleteStep != .failed || inputData75.snapshot.spots.isEmpty {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertEqual(inputData75.accountDeleteStep, .failed)
        XCTAssertEqual(inputData75.snapshot.spots.map(\.id), [spot.id])
        XCTAssertFalse(inputData75.hiddenSpotRemoteIDs.contains("spot_01J8ZM2C3D"))
    }

    @MainActor
    func testケース76_削除追跡が失敗したとき戻した散歩を保存することを確認する() async throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("account-delete-restore-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let snapshotURL = folder.appendingPathComponent("couple-snapshot.json")
        let sync = LocalCoupleSyncService(fileURL: snapshotURL)
        let store = SpotPhotoStore(directory: folder.appendingPathComponent("photos", isDirectory: true))
        let suite = "account-delete-restore-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        AccountDeleteCredentialStore.clear()
        let inputData76 = AppModel(sync: sync, photoStore: store, inviteDefaults: defaults)
        AccountDeleteConst.pollIntervalNanosecondsForTests = 1_000_000
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [AccountDeleteURLProtocol.self]
        inputData76.forcesApiForTests = true
        inputData76.replaceAPIForTests(
            PairFitClient(session: URLSession(configuration: configuration), env: .localMock)
        )
        inputData76.snapshot.hasCompletedOnboarding = true
        let route = WalkRoute(
            name: "朝",
            startedAt: Date(),
            points: [],
            distanceKm: 1,
            remoteID: "walk_01J8ZM1A2B"
        )
        inputData76.snapshot.routes = [route]
        await inputData76.persist()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.hasPrefix(ApiConst.walksPath) {
                return (409, #"{"code":"ACCOUNT_DELETION_IN_PROGRESS","message":"アカウントを削除しています。"}"#)
            }
            return (500, #"{"code":"INTERNAL","message":"失敗"}"#)
        }
        inputData76.deleteRoute(id: route.id)
        for _ in 0..<80 where inputData76.accountDeleteStep != .failed || inputData76.snapshot.routes.isEmpty {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        for _ in 0..<40 {
            let loaded = try await sync.loadSnapshot()
            if loaded.routes.map(\.id) == [route.id] { break }
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        let loaded = try await sync.loadSnapshot()
        XCTAssertEqual(loaded.routes.map(\.id), [route.id])
        XCTAssertNil(defaults.data(forKey: AccountDeleteConst.pendingRestoresDefaultsKey))
    }

    @MainActor
    func testケース77_同日の新しい体重を削除失敗の復元で上書きしないことを確認する() async throws {
        let inputData77 = try Self.makeAPIModel()
        inputData77.snapshot.hasCompletedOnboarding = true
        let old = WeightLog(date: Date(), weightKg: 61.0)
        inputData77.snapshot.weightLogs = [old]
        await inputData77.persist()
        let deleteHold = ResponseHold()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.hasPrefix(ApiConst.weightsPath) {
                deleteHold.waitUntilOpen()
                return (409, #"{"code":"ACCOUNT_DELETION_IN_PROGRESS","message":"アカウントを削除しています。"}"#)
            }
            if recorded.method == "POST", recorded.path.hasPrefix(ApiConst.weightsPath) {
                return (200, "{}")
            }
            return (500, #"{"code":"INTERNAL","message":"失敗"}"#)
        }
        inputData77.deleteWeight(old)
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.method == "DELETE" && $0.path.hasPrefix(ApiConst.weightsPath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        inputData77.recordWeight(63.2)
        deleteHold.open()
        for _ in 0..<80 where inputData77.accountDeleteStep != .failed {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertEqual(inputData77.accountDeleteStep, .failed)
        XCTAssertEqual(inputData77.snapshot.weightLogs.map(\.weightKg), [63.2])
    }

    @MainActor
    func testケース78_並行する散歩削除が追跡失敗したとき両方戻すことを確認する() async throws {
        let inputData78 = try Self.makeAPIModel()
        inputData78.snapshot.hasCompletedOnboarding = true
        let first = WalkRoute(name: "朝", startedAt: Date(), points: [], distanceKm: 1, remoteID: "walk_01J8ZM1A2B")
        let second = WalkRoute(name: "夜", startedAt: Date(), points: [], distanceKm: 2, remoteID: "walk_01J8ZM1A2C")
        inputData78.snapshot.routes = [first, second]
        await inputData78.persist()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.hasPrefix(ApiConst.walksPath) {
                return (409, #"{"code":"ACCOUNT_DELETION_IN_PROGRESS","message":"アカウントを削除しています。"}"#)
            }
            return (500, #"{"code":"INTERNAL","message":"失敗"}"#)
        }
        inputData78.deleteRoute(id: first.id)
        inputData78.deleteRoute(id: second.id)
        for _ in 0..<80 where inputData78.accountDeleteStep != .failed || inputData78.snapshot.routes.count < 2 {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertEqual(inputData78.accountDeleteStep, .failed)
        XCTAssertEqual(Set(inputData78.snapshot.routes.map(\.id)), Set([first.id, second.id]))
    }

    @MainActor
    func testケース79_端末消去の途中で始めた取得のACCOUNT_DELETEDでは再登録後のデータを消さないことを確認する() async throws {
        let inputData79 = try Self.makeAPIModel()
        inputData79.snapshot.hasCompletedOnboarding = true
        await inputData79.persist()
        let meHold = ResponseHold()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "GET", recorded.path.hasSuffix(ApiConst.mePath) {
                meHold.waitUntilOpen()
                return (401, #"{"code":"ACCOUNT_DELETED","message":"このアカウントは削除されています。"}"#)
            }
            return (200, "{}")
        }
        inputData79.noteRemoteWriteFailure(ApiFault.accountDeleted)
        for _ in 0..<80 where inputData79.snapshot.hasCompletedOnboarding || inputData79.accountDeleteServerDone {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertFalse(inputData79.snapshot.hasCompletedOnboarding)
        XCTAssertFalse(inputData79.accountDeleteServerDone)
        let loading = Task { await inputData79.loadMe() }
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.method == "GET" && $0.path.hasSuffix(ApiConst.mePath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        inputData79.completeOnboarding(
            OnboardingProfileInput(
                displayName: "みお",
                gender: .female,
                imageColor: ImageColor.defaultColor(for: .female),
                imageColorManuallySet: false,
                heightCm: 160,
                weightKg: 52,
                targetWeightKg: 50,
                residence: .unset
            )
        )
        meHold.open()
        await loading.value
        try await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertTrue(inputData79.snapshot.hasCompletedOnboarding)
    }

    @MainActor
    func testケース80_再登録後に古い削除処理中の応答で削除追跡を始めないことを確認する() async throws {
        let inputData80 = try Self.makeAPIModel()
        inputData80.snapshot.hasCompletedOnboarding = true
        await inputData80.persist()
        let startedGeneration = inputData80.resetGeneration
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.hasSuffix(ApiConst.accountPath) {
                return (202, Self.jobJSON(status: "pending", receipt: "rcpt_01J8ZK9A1B7f3c9a1e5b8d2f4a6c0e9b"))
            }
            return (200, Self.jobJSON(status: "pending", receipt: nil))
        }
        inputData80.noteRemoteWriteFailure(ApiFault.accountDeleted)
        for _ in 0..<80 where inputData80.snapshot.hasCompletedOnboarding || inputData80.accountDeleteServerDone {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertFalse(inputData80.snapshot.hasCompletedOnboarding)
        XCTAssertFalse(inputData80.accountDeleteServerDone)
        inputData80.completeOnboarding(
            OnboardingProfileInput(
                displayName: "みお",
                gender: .female,
                imageColor: ImageColor.defaultColor(for: .female),
                imageColorManuallySet: false,
                heightCm: 160,
                weightKg: 52,
                targetWeightKg: 50,
                residence: .unset
            )
        )
        await inputData80.resumeAccountDeletionIfNeeded(startedGeneration: startedGeneration)
        try await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertTrue(inputData80.snapshot.hasCompletedOnboarding)
        XCTAssertNotEqual(inputData80.accountDeleteStep, .confirm)
        XCTAssertTrue(AccountDeleteCredentialStore.receipt().isEmpty)
        XCTAssertFalse(AccountDeleteURLProtocol.records.contains(where: { $0.method == "DELETE" && $0.path.hasSuffix(ApiConst.accountPath) }))
    }

    @MainActor
    func testケース81_アカウント削除後に体重の日付世代を端末から消すことを確認する() async throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("account-delete-weight-days-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let sync = LocalCoupleSyncService(fileURL: folder.appendingPathComponent("couple-snapshot.json"))
        let store = SpotPhotoStore(directory: folder.appendingPathComponent("photos", isDirectory: true))
        let suite = "account-delete-weight-days-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        AccountDeleteCredentialStore.clearSucceedsForTests = true
        AccountDeleteCredentialStore.clear()
        AccountDeleteConst.pollIntervalNanosecondsForTests = 1_000_000
        AccountDeleteURLProtocol.reset()
        let inputData81 = AppModel(sync: sync, photoStore: store, inviteDefaults: defaults)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [AccountDeleteURLProtocol.self]
        inputData81.forcesApiForTests = true
        inputData81.replaceAPIForTests(
            PairFitClient(session: URLSession(configuration: configuration), env: .localMock)
        )
        inputData81.snapshot.hasCompletedOnboarding = true
        await inputData81.persist()
        AccountDeleteURLProtocol.handler = { _ in
            (200, "{}")
        }
        inputData81.recordWeight(62.4)
        for _ in 0..<50 where defaults.dictionary(forKey: AccountDeleteConst.weightDayGenerationDefaultsKey) == nil {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertNotNil(defaults.dictionary(forKey: AccountDeleteConst.weightDayGenerationDefaultsKey))
        XCTAssertFalse(inputData81.weightDayGeneration.isEmpty)
        AccountDeleteURLProtocol.handler = { _ in
            (401, #"{"code":"ACCOUNT_DELETED","message":"このアカウントは削除されています。"}"#)
        }
        await inputData81.resumeAccountDeletionIfNeeded()
        XCTAssertFalse(inputData81.snapshot.hasCompletedOnboarding)
        XCTAssertTrue(inputData81.weightDayGeneration.isEmpty)
        XCTAssertNil(defaults.object(forKey: AccountDeleteConst.weightDayGenerationDefaultsKey))
    }

    @MainActor
    func testケース82_削除中のリセットが両方失敗したとき散歩を戻すことを確認する() async throws {
        let inputData82 = try Self.makeAPIModel()
        inputData82.snapshot.hasCompletedOnboarding = true
        let route = WalkRoute(
            name: "朝",
            startedAt: Date(),
            points: [],
            distanceKm: 1,
            remoteID: "walk_01J8ZM1A2B"
        )
        inputData82.snapshot.routes = [route]
        await inputData82.persist()
        let deleteHold = ResponseHold()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.hasPrefix(ApiConst.walksPath) {
                deleteHold.waitUntilOpen()
                return (500, #"{"code":"INTERNAL","message":"失敗"}"#)
            }
            if recorded.method == "DELETE", recorded.path.hasSuffix(ApiConst.meDataPath) {
                return (500, #"{"code":"INTERNAL","message":"失敗"}"#)
            }
            return (200, "{}")
        }
        inputData82.deleteRoute(id: route.id)
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.method == "DELETE" && $0.path.hasPrefix(ApiConst.walksPath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        inputData82.resetAllJourneyCourses()
        deleteHold.open()
        for _ in 0..<80 where inputData82.snapshot.routes.isEmpty || inputData82.isResetting {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertEqual(inputData82.snapshot.routes.map(\.id), [route.id])
        XCTAssertFalse(inputData82.isResetting)
    }

    @MainActor
    func testケース83_削除中のリセットが両方失敗したときスポットを戻すことを確認する() async throws {
        let inputData83 = try Self.makeAPIModel()
        inputData83.snapshot.hasCompletedOnboarding = true
        let spot = FavoriteSpot(
            name: "ベンチ",
            memo: "",
            point: GeoPoint(latitude: 35.68, longitude: 139.76),
            remoteID: "spot_01J8ZM2C3D"
        )
        inputData83.snapshot.spots = [spot]
        await inputData83.persist()
        let deleteHold = ResponseHold()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.hasPrefix(ApiConst.spotsPath) {
                deleteHold.waitUntilOpen()
                return (500, #"{"code":"INTERNAL","message":"失敗"}"#)
            }
            if recorded.method == "DELETE", recorded.path.hasSuffix(ApiConst.meDataPath) {
                return (500, #"{"code":"INTERNAL","message":"失敗"}"#)
            }
            return (200, "{}")
        }
        inputData83.deleteSpot(id: spot.id)
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.method == "DELETE" && $0.path.hasPrefix(ApiConst.spotsPath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        inputData83.resetAllJourneyCourses()
        deleteHold.open()
        for _ in 0..<80 where inputData83.snapshot.spots.isEmpty || inputData83.isResetting {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertEqual(inputData83.snapshot.spots.map(\.id), [spot.id])
        XCTAssertFalse(inputData83.isResetting)
    }

    @MainActor
    func testケース84_削除中のリセットが両方失敗したとき体重を戻すことを確認する() async throws {
        let inputData84 = try Self.makeAPIModel()
        inputData84.snapshot.hasCompletedOnboarding = true
        let log = WeightLog(date: Date(), weightKg: 61.0)
        inputData84.snapshot.weightLogs = [log]
        await inputData84.persist()
        let deleteHold = ResponseHold()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.hasPrefix(ApiConst.weightsPath) {
                deleteHold.waitUntilOpen()
                return (500, #"{"code":"INTERNAL","message":"失敗"}"#)
            }
            if recorded.method == "DELETE", recorded.path.hasSuffix(ApiConst.meDataPath) {
                return (500, #"{"code":"INTERNAL","message":"失敗"}"#)
            }
            return (200, "{}")
        }
        inputData84.deleteWeight(log)
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.method == "DELETE" && $0.path.hasPrefix(ApiConst.weightsPath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        inputData84.resetAllJourneyCourses()
        deleteHold.open()
        for _ in 0..<80 where inputData84.snapshot.weightLogs.isEmpty || inputData84.isResetting {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertEqual(inputData84.snapshot.weightLogs.map(\.weightKg), [61.0])
        XCTAssertFalse(inputData84.isResetting)
    }

    @MainActor
    func testケース85_リセット中のプロフィール保存がACCOUNT_DELETEDなら端末データを消すことを確認する() async throws {
        let inputData85 = try Self.makeAPIModel()
        inputData85.snapshot.hasCompletedOnboarding = true
        await inputData85.persist()
        let saveHold = ResponseHold()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "PUT", recorded.path.hasSuffix(ApiConst.mePath) {
                saveHold.waitUntilOpen()
                return (401, #"{"code":"ACCOUNT_DELETED","message":"このアカウントは削除されています。"}"#)
            }
            if recorded.method == "DELETE", recorded.path.hasSuffix(ApiConst.meDataPath) {
                return (200, "{}")
            }
            return (200, "{}")
        }
        inputData85.saveProfile()
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.method == "PUT" && $0.path.hasSuffix(ApiConst.mePath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        inputData85.resetAllJourneyCourses()
        saveHold.open()
        for _ in 0..<50 where inputData85.snapshot.hasCompletedOnboarding {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertFalse(inputData85.snapshot.hasCompletedOnboarding)
    }

    @MainActor
    func testケース86_リセット前に始めたコース選択がACCOUNT_DELETEDなら端末データを消すことを確認する() async throws {
        let inputData86 = try Self.makeAPIModel()
        inputData86.snapshot.hasCompletedOnboarding = true
        await inputData86.persist()
        let selectHold = ResponseHold()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "PUT", recorded.path.contains(ApiConst.travelActivateSuffix) {
                selectHold.waitUntilOpen()
                return (401, #"{"code":"ACCOUNT_DELETED","message":"このアカウントは削除されています。"}"#)
            }
            if recorded.method == "DELETE", recorded.path.hasSuffix(ApiConst.meDataPath) {
                return (200, "{}")
            }
            return (200, "{}")
        }
        inputData86.selectCourse(.kanto, displayed: true)
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.method == "PUT" && $0.path.contains(ApiConst.travelActivateSuffix) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        inputData86.resetAllJourneyCourses()
        selectHold.open()
        for _ in 0..<50 where inputData86.snapshot.hasCompletedOnboarding {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertFalse(inputData86.snapshot.hasCompletedOnboarding)
    }

    @MainActor
    func testケース87_リセット中のペア参加がACCOUNT_DELETEDなら端末データを消すことを確認する() async throws {
        let inputData87 = try Self.makeAPIModel()
        inputData87.snapshot.hasCompletedOnboarding = true
        await inputData87.persist()
        let joinHold = ResponseHold()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "POST", recorded.path.hasSuffix(ApiConst.pairJoinPath) {
                joinHold.waitUntilOpen()
                return (401, #"{"code":"ACCOUNT_DELETED","message":"このアカウントは削除されています。"}"#)
            }
            if recorded.method == "DELETE", recorded.path.hasSuffix(ApiConst.meDataPath) {
                return (200, "{}")
            }
            return (200, "{}")
        }
        let joining = Task { await inputData87.joinPair(code: "PF-ABC123") }
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.method == "POST" && $0.path.hasSuffix(ApiConst.pairJoinPath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        inputData87.resetAllJourneyCourses()
        joinHold.open()
        _ = await joining.value
        for _ in 0..<50 where inputData87.snapshot.hasCompletedOnboarding {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertFalse(inputData87.snapshot.hasCompletedOnboarding)
    }

    @MainActor
    func testケース88_リセット中のペア解除がACCOUNT_DELETEDなら端末データを消すことを確認する() async throws {
        let inputData88 = try Self.makeAPIModel()
        inputData88.snapshot.hasCompletedOnboarding = true
        await inputData88.persist()
        let unlinkHold = ResponseHold()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.hasSuffix(ApiConst.pairPath) {
                unlinkHold.waitUntilOpen()
                return (401, #"{"code":"ACCOUNT_DELETED","message":"このアカウントは削除されています。"}"#)
            }
            if recorded.method == "DELETE", recorded.path.hasSuffix(ApiConst.meDataPath) {
                return (200, "{}")
            }
            return (200, "{}")
        }
        inputData88.unlinkPair()
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.method == "DELETE" && $0.path.hasSuffix(ApiConst.pairPath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        inputData88.resetAllJourneyCourses()
        unlinkHold.open()
        for _ in 0..<50 where inputData88.snapshot.hasCompletedOnboarding {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertFalse(inputData88.snapshot.hasCompletedOnboarding)
    }

    @MainActor
    func testケース89_リセット中の写真アップロード準備がACCOUNT_DELETEDなら端末データを消すことを確認する() async throws {
        let inputData89 = try Self.makeAPIModel()
        inputData89.snapshot.hasCompletedOnboarding = true
        await inputData89.persist()
        let uploadHold = ResponseHold()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "POST", recorded.path.hasSuffix(ApiConst.mediaUploadPath) {
                uploadHold.waitUntilOpen()
                return (401, #"{"code":"ACCOUNT_DELETED","message":"このアカウントは削除されています。"}"#)
            }
            if recorded.method == "DELETE", recorded.path.hasSuffix(ApiConst.meDataPath) {
                return (200, "{}")
            }
            return (200, "{}")
        }
        let uploading = Task { await inputData89.requestPhotoUpload(spotID: nil) }
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.method == "POST" && $0.path.hasSuffix(ApiConst.mediaUploadPath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        inputData89.resetAllJourneyCourses()
        uploadHold.open()
        _ = await uploading.value
        for _ in 0..<50 where inputData89.snapshot.hasCompletedOnboarding {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertFalse(inputData89.snapshot.hasCompletedOnboarding)
    }

    @MainActor
    func testケース90_リセット前に始めたスポット更新がACCOUNT_DELETEDなら端末データを消すことを確認する() async throws {
        let inputData90 = try Self.makeAPIModel()
        inputData90.snapshot.hasCompletedOnboarding = true
        let spot = FavoriteSpot(
            name: "ベンチ",
            memo: "",
            point: GeoPoint(latitude: 35.68, longitude: 139.76),
            remoteID: "spot_01J8ZM2C3D"
        )
        inputData90.snapshot.spots = [spot]
        await inputData90.persist()
        let updateHold = ResponseHold()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "PATCH", recorded.path.hasPrefix(ApiConst.spotsPath) {
                updateHold.waitUntilOpen()
                return (401, #"{"code":"ACCOUNT_DELETED","message":"このアカウントは削除されています。"}"#)
            }
            if recorded.method == "DELETE", recorded.path.hasSuffix(ApiConst.meDataPath) {
                return (200, "{}")
            }
            return (200, "{}")
        }
        var edited = spot
        edited.name = "川沿い"
        inputData90.updateSpot(edited)
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.method == "PATCH" && $0.path.hasPrefix(ApiConst.spotsPath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        inputData90.resetAllJourneyCourses()
        updateHold.open()
        for _ in 0..<50 where inputData90.snapshot.hasCompletedOnboarding {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertFalse(inputData90.snapshot.hasCompletedOnboarding)
    }

    @MainActor
    func testケース91_アカウント削除後にヘルスケアと非表示IDを残さないことを確認する() async throws {
        let inputData91 = try Self.makeAPIModel()
        inputData91.snapshot.hasCompletedOnboarding = true
        inputData91.rememberHealthKit(weeklyKm: 4.2, usedFallback: false)
        inputData91.hiddenWalkRemoteIDs.insert("walk_01J8ZM1A2B")
        inputData91.hiddenSpotRemoteIDs.insert("spot_01J8ZM2C3D")
        await inputData91.persist()
        AccountDeleteURLProtocol.handler = { _ in
            (401, #"{"code":"ACCOUNT_DELETED","message":"このアカウントは削除されています。"}"#)
        }
        await inputData91.resumeAccountDeletionIfNeeded()
        XCTAssertFalse(inputData91.snapshot.hasCompletedOnboarding)
        XCTAssertTrue(inputData91.hiddenWalkRemoteIDs.isEmpty)
        XCTAssertTrue(inputData91.hiddenSpotRemoteIDs.isEmpty)
        inputData91.snapshot.myWeeklyDistanceKm = 0
        inputData91.reapplyHealthKitIfNeeded()
        XCTAssertEqual(inputData91.snapshot.myWeeklyDistanceKm, 0)
    }

    @MainActor
    func testケース92_アカウント削除で世代が進んだあとは消した体重を戻さないことを確認する() async throws {
        let inputData92 = try Self.makeAPIModel()
        inputData92.snapshot.hasCompletedOnboarding = true
        let log = WeightLog(date: Date(), weightKg: 61.0)
        inputData92.snapshot.weightLogs = [log]
        await inputData92.persist()
        let deleteHold = ResponseHold()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.hasPrefix(ApiConst.weightsPath) {
                deleteHold.waitUntilOpen()
                return (500, #"{"code":"INTERNAL","message":"失敗"}"#)
            }
            if recorded.path.hasSuffix(ApiConst.accountDeletionPath) || recorded.path.hasSuffix(ApiConst.accountPath) {
                return (401, #"{"code":"ACCOUNT_DELETED","message":"このアカウントは削除されています。"}"#)
            }
            return (200, "{}")
        }
        inputData92.deleteWeight(log)
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.method == "DELETE" && $0.path.hasPrefix(ApiConst.weightsPath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        await inputData92.resumeAccountDeletionIfNeeded()
        deleteHold.open()
        for _ in 0..<50 where inputData92.snapshot.hasCompletedOnboarding {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        try await Task.sleep(nanoseconds: 80_000_000)
        XCTAssertFalse(inputData92.snapshot.hasCompletedOnboarding)
        XCTAssertTrue(inputData92.snapshot.weightLogs.isEmpty)
        AccountDeleteCredentialStore.clear()
    }

    @MainActor
    func testケース93_削除中の409を追跡しているあいだは隠した散歩を戻さないことを確認する() async throws {
        let inputData93 = try Self.makeAPIModel()
        inputData93.snapshot.hasCompletedOnboarding = true
        let route = WalkRoute(
            name: "朝",
            startedAt: Date(),
            points: [],
            distanceKm: 1,
            remoteID: "walk_01J8ZM1A2B"
        )
        inputData93.snapshot.routes = [route]
        await inputData93.persist()
        let trackingHold = ResponseHold()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.hasPrefix(ApiConst.walksPath) {
                return (409, #"{"code":"ACCOUNT_DELETION_IN_PROGRESS","message":"削除中"}"#)
            }
            if recorded.method == "DELETE", recorded.path.hasSuffix(ApiConst.meDataPath) {
                return (500, #"{"code":"INTERNAL","message":"失敗"}"#)
            }
            if recorded.path.hasSuffix(ApiConst.accountDeletionPath) {
                trackingHold.waitUntilOpen()
                return (500, #"{"code":"INTERNAL","message":"失敗"}"#)
            }
            return (200, "{}")
        }
        inputData93.deleteRoute(id: route.id)
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.path.hasSuffix(ApiConst.accountDeletionPath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        inputData93.resetAllJourneyCourses()
        for _ in 0..<40 where inputData93.isResetting {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertTrue(inputData93.snapshot.routes.isEmpty)
        trackingHold.open()
        for _ in 0..<80 where inputData93.snapshot.routes.isEmpty {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertEqual(inputData93.snapshot.routes.map(\.id), [route.id])
        AccountDeleteCredentialStore.clear()
    }

    @MainActor
    func testケース94_アカウント削除のあとに届いた散歩削除の失敗では位置情報を戻さないことを確認する() async throws {
        let inputData94 = try Self.makeAPIModel()
        inputData94.snapshot.hasCompletedOnboarding = true
        let route = WalkRoute(
            name: "朝",
            startedAt: Date(),
            points: [],
            distanceKm: 1,
            remoteID: "walk_01J8ZM1A2B"
        )
        inputData94.snapshot.routes = [route]
        await inputData94.persist()
        let deleteHold = ResponseHold()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.hasPrefix(ApiConst.walksPath) {
                deleteHold.waitUntilOpen()
                return (500, #"{"code":"INTERNAL","message":"失敗"}"#)
            }
            if recorded.path.hasSuffix(ApiConst.accountDeletionPath) || recorded.path.hasSuffix(ApiConst.accountPath) {
                return (401, #"{"code":"ACCOUNT_DELETED","message":"このアカウントは削除されています。"}"#)
            }
            return (200, "{}")
        }
        inputData94.deleteRoute(id: route.id)
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.method == "DELETE" && $0.path.hasPrefix(ApiConst.walksPath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        await inputData94.resumeAccountDeletionIfNeeded()
        deleteHold.open()
        for _ in 0..<50 where inputData94.snapshot.hasCompletedOnboarding {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        try await Task.sleep(nanoseconds: 80_000_000)
        XCTAssertFalse(inputData94.snapshot.hasCompletedOnboarding)
        XCTAssertTrue(inputData94.snapshot.routes.isEmpty)
        AccountDeleteCredentialStore.clear()
    }

    @MainActor
    func testケース95_端末消去後に残った体重送信を再登録後のリセット中でも送らないことを確認する() async throws {
        let inputData95 = try Self.makeAPIModel()
        inputData95.snapshot.hasCompletedOnboarding = true
        await inputData95.persist()
        let saveHold = ResponseHold()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "POST", recorded.path.hasPrefix(ApiConst.weightsPath) {
                saveHold.waitUntilOpen()
                return (200, "{}")
            }
            if recorded.path.hasSuffix(ApiConst.accountDeletionPath) || recorded.path.hasSuffix(ApiConst.accountPath) {
                return (401, #"{"code":"ACCOUNT_DELETED","message":"このアカウントは削除されています。"}"#)
            }
            return (200, "{}")
        }
        inputData95.recordWeight(61.0)
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.method == "POST" && $0.path.hasPrefix(ApiConst.weightsPath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        inputData95.recordWeight(62.0)
        inputData95.recordWeight(63.0)
        inputData95.noteRemoteWriteFailure(ApiFault.accountDeleted)
        for _ in 0..<80 where inputData95.snapshot.hasCompletedOnboarding || inputData95.accountDeleteServerDone {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertFalse(inputData95.snapshot.hasCompletedOnboarding)
        XCTAssertFalse(inputData95.accountDeleteServerDone)
        inputData95.completeOnboarding(
            OnboardingProfileInput(
                displayName: "みお",
                gender: .female,
                imageColor: ImageColor.defaultColor(for: .female),
                imageColorManuallySet: false,
                heightCm: 160,
                weightKg: 52,
                targetWeightKg: 50,
                residence: .unset
            )
        )
        inputData95.resetAllJourneyCourses()
        saveHold.open()
        try await Task.sleep(nanoseconds: 200_000_000)
        let weightPosts = AccountDeleteURLProtocol.records.filter { $0.method == "POST" && $0.path.hasPrefix(ApiConst.weightsPath) }
        XCTAssertEqual(weightPosts.count, 1)
        AccountDeleteCredentialStore.clear()
    }

    @MainActor
    func testケース96_削除照会が上限まで処理中のときは隠した散歩を戻さないことを確認する() async throws {
        let inputData96 = try Self.makeAPIModel()
        inputData96.snapshot.hasCompletedOnboarding = true
        let route = WalkRoute(
            name: "朝",
            startedAt: Date(),
            points: [],
            distanceKm: 1,
            remoteID: "walk_01J8ZM1A2B"
        )
        inputData96.snapshot.routes = [route]
        await inputData96.persist()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.hasPrefix(ApiConst.walksPath) {
                return (409, #"{"code":"ACCOUNT_DELETION_IN_PROGRESS","message":"削除中"}"#)
            }
            if recorded.path.hasSuffix(ApiConst.accountDeletionPath) {
                return (200, Self.jobJSON(status: "pending", receipt: nil))
            }
            return (200, "{}")
        }
        inputData96.deleteRoute(id: route.id)
        for _ in 0..<80 where inputData96.statusMessage != AccountDeleteConst.deletingMessage {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        try await Task.sleep(nanoseconds: 80_000_000)
        XCTAssertEqual(inputData96.statusMessage, AccountDeleteConst.deletingMessage)
        XCTAssertTrue(inputData96.snapshot.routes.isEmpty)
        AccountDeleteCredentialStore.clear()
    }

    @MainActor
    func testケース97_再登録後は旧世代の削除追跡を始めないことを確認する() async throws {
        let inputData97 = try Self.makeAPIModel()
        inputData97.snapshot.hasCompletedOnboarding = true
        let startedGeneration = inputData97.resetGeneration
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.path.hasSuffix(ApiConst.accountDeletionPath) || recorded.path.hasSuffix(ApiConst.accountPath) {
                return (401, #"{"code":"ACCOUNT_DELETED","message":"このアカウントは削除されています。"}"#)
            }
            return (200, "{}")
        }
        await inputData97.clearLocalDataAfterAccountDeleted(expectedGeneration: startedGeneration)
        XCTAssertFalse(inputData97.snapshot.hasCompletedOnboarding)
        inputData97.completeOnboarding(
            OnboardingProfileInput(
                displayName: "みお",
                gender: .female,
                imageColor: ImageColor.defaultColor(for: .female),
                imageColorManuallySet: false,
                heightCm: 160,
                weightKg: 52,
                targetWeightKg: 50,
                residence: .unset
            )
        )
        let deletesBefore = AccountDeleteURLProtocol.records.filter {
            $0.method == "DELETE" && $0.path.hasSuffix(ApiConst.accountPath)
        }.count
        await inputData97.resumeAccountDeletionIfNeeded(startedGeneration: startedGeneration)
        inputData97.noteRemoteWriteFailure(ApiFault.deletionInProgress, generation: startedGeneration)
        try await Task.sleep(nanoseconds: 80_000_000)
        let deletesAfter = AccountDeleteURLProtocol.records.filter {
            $0.method == "DELETE" && $0.path.hasSuffix(ApiConst.accountPath)
        }.count
        XCTAssertEqual(deletesAfter, deletesBefore)
        XCTAssertTrue(inputData97.snapshot.hasCompletedOnboarding)
        AccountDeleteCredentialStore.clear()
    }

    @MainActor
    func testケース98_リセットが削除中の409を返したとき追跡前に隠したスポットを戻さないことを確認する() async throws {
        let inputData98 = try Self.makeAPIModel()
        inputData98.snapshot.hasCompletedOnboarding = true
        let spot = FavoriteSpot(
            name: "ベンチ",
            memo: "",
            point: GeoPoint(latitude: 35.68, longitude: 139.76),
            remoteID: "spot_01J8ZM2C3D"
        )
        inputData98.snapshot.spots = [spot]
        await inputData98.persist()
        let trackingHold = ResponseHold()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.hasPrefix(ApiConst.spotsPath) {
                return (409, #"{"code":"ACCOUNT_DELETION_IN_PROGRESS","message":"削除中"}"#)
            }
            if recorded.method == "DELETE", recorded.path.hasSuffix(ApiConst.meDataPath) {
                return (409, #"{"code":"ACCOUNT_DELETION_IN_PROGRESS","message":"削除中"}"#)
            }
            if recorded.path.hasSuffix(ApiConst.accountDeletionPath) {
                trackingHold.waitUntilOpen()
                return (200, Self.jobJSON(status: "pending", receipt: nil))
            }
            return (200, "{}")
        }
        inputData98.deleteSpot(id: spot.id)
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.path.hasSuffix(ApiConst.accountDeletionPath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        inputData98.resetAllJourneyCourses()
        for _ in 0..<40 where inputData98.isResetting {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertTrue(inputData98.snapshot.spots.isEmpty)
        trackingHold.open()
        try await Task.sleep(nanoseconds: 80_000_000)
        XCTAssertTrue(inputData98.snapshot.spots.isEmpty)
        AccountDeleteCredentialStore.clear()
    }

    @MainActor
    func testケース99_リセット中に削除追跡が始まってもリセット成功後は記録を消したままにすることを確認する() async throws {
        let inputData99 = try Self.makeAPIModel()
        inputData99.snapshot.hasCompletedOnboarding = true
        let spot = FavoriteSpot(
            name: "ベンチ",
            memo: "",
            point: GeoPoint(latitude: 35.68, longitude: 139.76),
            remoteID: "spot_01J8ZM2C3D"
        )
        inputData99.snapshot.spots = [spot]
        inputData99.snapshot.weightLogs = [WeightLog(weightKg: 60)]
        await inputData99.persist()
        let spotDeleteHold = ResponseHold()
        let resetHold = ResponseHold()
        let trackingHold = ResponseHold()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.hasPrefix(ApiConst.spotsPath) {
                spotDeleteHold.waitUntilOpen()
                return (409, #"{"code":"ACCOUNT_DELETION_IN_PROGRESS","message":"削除中"}"#)
            }
            if recorded.method == "DELETE", recorded.path.hasSuffix(ApiConst.meDataPath) {
                resetHold.waitUntilOpen()
                return (200, #"{"reset":true}"#)
            }
            if recorded.path.hasSuffix(ApiConst.accountDeletionPath) {
                trackingHold.waitUntilOpen()
                return (200, Self.jobJSON(status: "pending", receipt: nil))
            }
            return (200, "{}")
        }
        inputData99.deleteSpot(id: spot.id)
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.method == "DELETE" && $0.path.hasPrefix(ApiConst.spotsPath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        inputData99.resetAllJourneyCourses()
        spotDeleteHold.open()
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.path.hasSuffix(ApiConst.accountDeletionPath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        resetHold.open()
        for _ in 0..<80 where inputData99.isResetting {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertTrue(inputData99.snapshot.weightLogs.isEmpty)
        XCTAssertTrue(inputData99.snapshot.spots.isEmpty)
        trackingHold.open()
        try await Task.sleep(nanoseconds: 80_000_000)
        XCTAssertTrue(inputData99.snapshot.weightLogs.isEmpty)
        XCTAssertTrue(inputData99.snapshot.spots.isEmpty)
        AccountDeleteCredentialStore.clear()
    }

    @MainActor
    func testケース100_保存済みreceiptの削除再開でもリセット成功後は記録を消したままにすることを確認する() async throws {
        let receipt = "rcpt_01J8ZK9A1B7f3c9a1e5b8d2f4a6c0e9b"
        let inputData100 = try Self.makeAPIModel()
        inputData100.snapshot.hasCompletedOnboarding = true
        let spot = FavoriteSpot(
            name: "ベンチ",
            memo: "",
            point: GeoPoint(latitude: 35.68, longitude: 139.76),
            remoteID: "spot_01J8ZM2C3D"
        )
        inputData100.snapshot.spots = [spot]
        inputData100.snapshot.weightLogs = [WeightLog(weightKg: 60)]
        await inputData100.persist()
        XCTAssertTrue(AccountDeleteCredentialStore.setReceipt(receipt))
        let spotDeleteHold = ResponseHold()
        let resetHold = ResponseHold()
        let trackingHold = ResponseHold()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.hasPrefix(ApiConst.spotsPath) {
                spotDeleteHold.waitUntilOpen()
                return (409, #"{"code":"ACCOUNT_DELETION_IN_PROGRESS","message":"削除中"}"#)
            }
            if recorded.method == "DELETE", recorded.path.hasSuffix(ApiConst.meDataPath) {
                resetHold.waitUntilOpen()
                return (200, #"{"reset":true}"#)
            }
            if recorded.path.hasSuffix(ApiConst.accountDeletionPath) {
                trackingHold.waitUntilOpen()
                return (500, #"{"code":"INTERNAL","message":"失敗"}"#)
            }
            return (200, "{}")
        }
        inputData100.deleteSpot(id: spot.id)
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.method == "DELETE" && $0.path.hasPrefix(ApiConst.spotsPath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        inputData100.resetAllJourneyCourses()
        spotDeleteHold.open()
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.path.hasSuffix(ApiConst.accountDeletionPath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        resetHold.open()
        for _ in 0..<80 where inputData100.isResetting {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertTrue(inputData100.snapshot.weightLogs.isEmpty)
        XCTAssertTrue(inputData100.snapshot.spots.isEmpty)
        trackingHold.open()
        for _ in 0..<80 where inputData100.accountDeleteStep != .failed {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertEqual(inputData100.accountDeleteStep, .failed)
        XCTAssertTrue(inputData100.snapshot.weightLogs.isEmpty)
        XCTAssertTrue(inputData100.snapshot.spots.isEmpty)
        AccountDeleteCredentialStore.clear()
    }

    @MainActor
    func testケース101_削除照会が上限まで処理中のあと別の散歩削除が失敗しても戻さないことを確認する() async throws {
        let inputData101 = try Self.makeAPIModel()
        inputData101.snapshot.hasCompletedOnboarding = true
        let first = WalkRoute(
            name: "朝",
            startedAt: Date(),
            points: [],
            distanceKm: 1,
            remoteID: "walk_01J8ZM1A2B"
        )
        let second = WalkRoute(
            name: "夜",
            startedAt: Date(),
            points: [],
            distanceKm: 2,
            remoteID: "walk_01J8ZM1A2C"
        )
        inputData101.snapshot.routes = [first, second]
        await inputData101.persist()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.contains("walk_01J8ZM1A2B") {
                return (409, #"{"code":"ACCOUNT_DELETION_IN_PROGRESS","message":"削除中"}"#)
            }
            if recorded.method == "DELETE", recorded.path.contains("walk_01J8ZM1A2C") {
                return (500, #"{"code":"INTERNAL","message":"失敗"}"#)
            }
            if recorded.path.hasSuffix(ApiConst.accountDeletionPath) {
                return (200, Self.jobJSON(status: "pending", receipt: nil))
            }
            return (200, "{}")
        }
        inputData101.deleteRoute(id: first.id)
        for _ in 0..<80 where inputData101.statusMessage != AccountDeleteConst.deletingMessage {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        try await Task.sleep(nanoseconds: 80_000_000)
        XCTAssertEqual(inputData101.accountDeleteStep, .confirm)
        inputData101.deleteRoute(id: second.id)
        try await Task.sleep(nanoseconds: 120_000_000)
        XCTAssertTrue(inputData101.snapshot.routes.isEmpty)
        XCTAssertEqual(inputData101.accountDeleteStep, .confirm)
        AccountDeleteCredentialStore.clear()
    }

    @MainActor
    func testケース102_リセット中に始まった削除追跡がリセット成功後に失敗しても削除中の表示を残さないことを確認する() async throws {
        let inputData102 = try Self.makeAPIModel()
        inputData102.snapshot.hasCompletedOnboarding = true
        let spot = FavoriteSpot(
            name: "ベンチ",
            memo: "",
            point: GeoPoint(latitude: 35.68, longitude: 139.76),
            remoteID: "spot_01J8ZM2C3D"
        )
        inputData102.snapshot.spots = [spot]
        inputData102.snapshot.weightLogs = [WeightLog(weightKg: 60)]
        await inputData102.persist()
        let spotDeleteHold = ResponseHold()
        let resetHold = ResponseHold()
        let trackingHold = ResponseHold()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.hasPrefix(ApiConst.spotsPath) {
                spotDeleteHold.waitUntilOpen()
                return (409, #"{"code":"ACCOUNT_DELETION_IN_PROGRESS","message":"削除中"}"#)
            }
            if recorded.method == "DELETE", recorded.path.hasSuffix(ApiConst.meDataPath) {
                resetHold.waitUntilOpen()
                return (200, #"{"reset":true}"#)
            }
            if recorded.path.hasSuffix(ApiConst.accountDeletionPath) {
                trackingHold.waitUntilOpen()
                return (500, #"{"code":"INTERNAL","message":"失敗"}"#)
            }
            return (200, "{}")
        }
        inputData102.deleteSpot(id: spot.id)
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.method == "DELETE" && $0.path.hasPrefix(ApiConst.spotsPath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        inputData102.resetAllJourneyCourses()
        spotDeleteHold.open()
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.path.hasSuffix(ApiConst.accountDeletionPath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        resetHold.open()
        for _ in 0..<80 where inputData102.isResetting {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertTrue(inputData102.snapshot.weightLogs.isEmpty)
        XCTAssertTrue(inputData102.snapshot.spots.isEmpty)
        trackingHold.open()
        for _ in 0..<80 where inputData102.accountDeleteStep != .failed {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertEqual(inputData102.accountDeleteStep, .failed)
        XCTAssertTrue(inputData102.snapshot.weightLogs.isEmpty)
        XCTAssertTrue(inputData102.snapshot.spots.isEmpty)
        AccountDeleteCredentialStore.clear()
    }

    @MainActor
    func testケース103_リセット成功後に新しい散歩の削除追跡が失敗したときその散歩を戻すことを確認する() async throws {
        let inputData103 = try Self.makeAPIModel()
        inputData103.snapshot.hasCompletedOnboarding = true
        inputData103.snapshot.weightLogs = [WeightLog(weightKg: 60)]
        await inputData103.persist()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.hasSuffix(ApiConst.meDataPath) {
                return (200, #"{"reset":true}"#)
            }
            if recorded.method == "DELETE", recorded.path.hasPrefix(ApiConst.walksPath) {
                return (409, #"{"code":"ACCOUNT_DELETION_IN_PROGRESS","message":"削除中"}"#)
            }
            if recorded.path.hasSuffix(ApiConst.accountDeletionPath) {
                return (500, #"{"code":"INTERNAL","message":"失敗"}"#)
            }
            return (200, "{}")
        }
        inputData103.resetAllJourneyCourses()
        for _ in 0..<80 where inputData103.isResetting {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertTrue(inputData103.snapshot.weightLogs.isEmpty)
        let route = WalkRoute(
            name: "朝",
            startedAt: Date(),
            points: [],
            distanceKm: 1,
            remoteID: "walk_01J8ZM1A2B"
        )
        inputData103.snapshot.routes = [route]
        await inputData103.persist()
        inputData103.deleteRoute(id: route.id)
        for _ in 0..<80 where inputData103.accountDeleteStep != .failed || inputData103.snapshot.routes.isEmpty {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertEqual(inputData103.accountDeleteStep, .failed)
        XCTAssertEqual(inputData103.snapshot.routes.map(\.id), [route.id])
        AccountDeleteCredentialStore.clear()
    }

    @MainActor
    func testケース104_リセット成功後に並行削除の一方が追跡失敗し他方が通信エラーでもその散歩を戻すことを確認する() async throws {
        let inputData104 = try Self.makeAPIModel()
        inputData104.snapshot.hasCompletedOnboarding = true
        inputData104.snapshot.weightLogs = [WeightLog(weightKg: 60)]
        await inputData104.persist()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.hasSuffix(ApiConst.meDataPath) {
                return (200, #"{"reset":true}"#)
            }
            return (200, "{}")
        }
        inputData104.resetAllJourneyCourses()
        for _ in 0..<80 where inputData104.isResetting {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertTrue(inputData104.snapshot.weightLogs.isEmpty)
        let first = WalkRoute(
            name: "朝",
            startedAt: Date(),
            points: [],
            distanceKm: 1,
            remoteID: "walk_01J8ZM1A2B"
        )
        let second = WalkRoute(
            name: "夜",
            startedAt: Date(),
            points: [],
            distanceKm: 1,
            remoteID: "walk_01J8ZM1A2C"
        )
        inputData104.snapshot.routes = [first, second]
        await inputData104.persist()
        let firstHold = ResponseHold()
        let secondHold = ResponseHold()
        let trackingHold = ResponseHold()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.contains("walk_01J8ZM1A2B") {
                firstHold.waitUntilOpen()
                return (500, #"{"code":"INTERNAL","message":"失敗"}"#)
            }
            if recorded.method == "DELETE", recorded.path.contains("walk_01J8ZM1A2C") {
                secondHold.waitUntilOpen()
                return (409, #"{"code":"ACCOUNT_DELETION_IN_PROGRESS","message":"削除中"}"#)
            }
            if recorded.path.hasSuffix(ApiConst.accountDeletionPath) {
                trackingHold.waitUntilOpen()
                return (500, #"{"code":"INTERNAL","message":"失敗"}"#)
            }
            return (200, "{}")
        }
        inputData104.deleteRoute(id: first.id)
        inputData104.deleteRoute(id: second.id)
        for _ in 0..<50 where AccountDeleteURLProtocol.records.filter({ $0.method == "DELETE" && $0.path.hasPrefix(ApiConst.walksPath) }).count < 2 {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        secondHold.open()
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.path.hasSuffix(ApiConst.accountDeletionPath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        trackingHold.open()
        for _ in 0..<80 where inputData104.accountDeleteStep != .failed {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        firstHold.open()
        for _ in 0..<80 where !inputData104.snapshot.routes.contains(where: { $0.id == first.id }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertEqual(inputData104.accountDeleteStep, .failed)
        XCTAssertTrue(inputData104.snapshot.routes.contains(where: { $0.id == first.id }))
        AccountDeleteCredentialStore.clear()
    }

    @MainActor
    func testケース105_旧アカウントの削除追跡中に再登録したあと新しい散歩の削除失敗でその散歩を戻すことを確認する() async throws {
        let inputData105 = try Self.makeAPIModel()
        inputData105.snapshot.hasCompletedOnboarding = true
        let oldRoute = WalkRoute(
            name: "旧",
            startedAt: Date(),
            points: [],
            distanceKm: 1,
            remoteID: "walk_01J8ZM1A2D"
        )
        inputData105.snapshot.routes = [oldRoute]
        await inputData105.persist()
        let trackingHold = ResponseHold()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.contains("walk_01J8ZM1A2D") {
                return (409, #"{"code":"ACCOUNT_DELETION_IN_PROGRESS","message":"削除中"}"#)
            }
            if recorded.path.hasSuffix(ApiConst.accountDeletionPath) {
                trackingHold.waitUntilOpen()
                return (401, #"{"code":"ACCOUNT_DELETED","message":"このアカウントは削除されています。"}"#)
            }
            return (200, "{}")
        }
        inputData105.deleteRoute(id: oldRoute.id)
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.path.hasSuffix(ApiConst.accountDeletionPath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        let startedGeneration = inputData105.resetGeneration
        await inputData105.clearLocalDataAfterAccountDeleted(expectedGeneration: startedGeneration)
        XCTAssertFalse(inputData105.snapshot.hasCompletedOnboarding)
        inputData105.completeOnboarding(
            OnboardingProfileInput(
                displayName: "みお",
                gender: .female,
                imageColor: ImageColor.defaultColor(for: .female),
                imageColorManuallySet: false,
                heightCm: 160,
                weightKg: 52,
                targetWeightKg: 50,
                residence: .unset
            )
        )
        let newRoute = WalkRoute(
            name: "新",
            startedAt: Date(),
            points: [],
            distanceKm: 1,
            remoteID: "walk_01J8ZM1A2E"
        )
        inputData105.snapshot.routes = [newRoute]
        await inputData105.persist()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.contains("walk_01J8ZM1A2E") {
                return (500, #"{"code":"INTERNAL","message":"失敗"}"#)
            }
            return (200, "{}")
        }
        inputData105.deleteRoute(id: newRoute.id)
        for _ in 0..<80 where !inputData105.snapshot.routes.contains(where: { $0.id == newRoute.id }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertEqual(inputData105.snapshot.routes.map(\.id), [newRoute.id])
        trackingHold.open()
        try await Task.sleep(nanoseconds: 80_000_000)
        XCTAssertEqual(inputData105.snapshot.routes.map(\.id), [newRoute.id])
        XCTAssertTrue(inputData105.snapshot.hasCompletedOnboarding)
        AccountDeleteCredentialStore.clear()
    }

    @MainActor
    func testケース106_リセット前の削除追跡がリセット後に再開しても再登録後は旧receiptを送らないことを確認する() async throws {
        let receipt = "rcpt_01J8ZK9A1B7f3c9a1e5b8d2f4a6c0e9b"
        let inputData106 = try Self.makeAPIModel()
        inputData106.snapshot.hasCompletedOnboarding = true
        inputData106.snapshot.weightLogs = [WeightLog(weightKg: 60)]
        await inputData106.persist()
        XCTAssertTrue(AccountDeleteCredentialStore.setReceipt(receipt))
        let startedGeneration = inputData106.resetGeneration
        let trackingHold = ResponseHold()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.path.hasSuffix(ApiConst.accountDeletionPath) {
                trackingHold.waitUntilOpen()
                return (200, Self.jobJSON(status: "completed", receipt: nil))
            }
            if recorded.method == "DELETE", recorded.path.hasSuffix(ApiConst.meDataPath) {
                return (200, #"{"reset":true}"#)
            }
            return (200, "{}")
        }
        let tracking = Task {
            await inputData106.resumeAccountDeletionIfNeeded(startedGeneration: startedGeneration)
        }
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.path.hasSuffix(ApiConst.accountDeletionPath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertTrue(AccountDeleteURLProtocol.records.contains(where: { $0.receipt == receipt }))
        inputData106.resetAllJourneyCourses()
        for _ in 0..<80 where inputData106.isResetting {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertFalse(inputData106.isResetting)
        await inputData106.clearLocalDataAfterAccountDeleted(expectedGeneration: inputData106.resetGeneration)
        XCTAssertFalse(inputData106.snapshot.hasCompletedOnboarding)
        inputData106.completeOnboarding(
            OnboardingProfileInput(
                displayName: "みお",
                gender: .female,
                imageColor: ImageColor.defaultColor(for: .female),
                imageColorManuallySet: false,
                heightCm: 160,
                weightKg: 52,
                targetWeightKg: 50,
                residence: .unset
            )
        )
        let deletesBefore = AccountDeleteURLProtocol.records.filter {
            $0.method == "DELETE" && $0.path.hasSuffix(ApiConst.accountPath)
        }.count
        let receiptGetsBefore = AccountDeleteURLProtocol.records.filter {
            $0.path.hasSuffix(ApiConst.accountDeletionPath) && $0.receipt == receipt
        }.count
        trackingHold.open()
        await tracking.value
        await inputData106.resumeAccountDeletionIfNeeded(startedGeneration: startedGeneration)
        try await Task.sleep(nanoseconds: 80_000_000)
        let deletesAfter = AccountDeleteURLProtocol.records.filter {
            $0.method == "DELETE" && $0.path.hasSuffix(ApiConst.accountPath)
        }.count
        let receiptGetsAfter = AccountDeleteURLProtocol.records.filter {
            $0.path.hasSuffix(ApiConst.accountDeletionPath) && $0.receipt == receipt
        }.count
        XCTAssertEqual(deletesAfter, deletesBefore)
        XCTAssertEqual(receiptGetsAfter, receiptGetsBefore)
        XCTAssertTrue(inputData106.snapshot.hasCompletedOnboarding)
        XCTAssertEqual(inputData106.snapshot.profile.displayName, "みお")
        XCTAssertNotEqual(inputData106.accountDeleteStep, .confirm)
        AccountDeleteCredentialStore.clear()
    }

    @MainActor
    func testケース107_リセット前の削除追跡はリセット後も同じアカウントのreceiptで照会を続けることを確認する() async throws {
        let receipt = "rcpt_01J8ZK9A1B7f3c9a1e5b8d2f4a6c0e9b"
        let inputData107 = try Self.makeAPIModel()
        inputData107.snapshot.hasCompletedOnboarding = true
        await inputData107.persist()
        XCTAssertTrue(AccountDeleteCredentialStore.setReceipt(receipt))
        let startedGeneration = inputData107.resetGeneration
        let trackingHold = ResponseHold()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.path.hasSuffix(ApiConst.accountDeletionPath) {
                trackingHold.waitUntilOpen()
                return (200, Self.jobJSON(status: "pending", receipt: nil))
            }
            if recorded.method == "DELETE", recorded.path.hasSuffix(ApiConst.meDataPath) {
                return (200, #"{"reset":true}"#)
            }
            return (200, "{}")
        }
        let tracking = Task {
            await inputData107.resumeAccountDeletionIfNeeded(startedGeneration: startedGeneration)
        }
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.path.hasSuffix(ApiConst.accountDeletionPath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        inputData107.resetAllJourneyCourses()
        for _ in 0..<80 where inputData107.isResetting {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertFalse(inputData107.isResetting)
        trackingHold.open()
        await tracking.value
        try await Task.sleep(nanoseconds: 80_000_000)
        XCTAssertTrue(AccountDeleteURLProtocol.records.contains(where: {
            $0.path.hasSuffix(ApiConst.accountDeletionPath) && $0.receipt == receipt
        }))
        XCTAssertTrue(inputData107.snapshot.hasCompletedOnboarding)
        XCTAssertEqual(inputData107.accountDeleteStep, .confirm)
        AccountDeleteCredentialStore.clear()
    }

    @MainActor
    func testケース108_旧アカウントの削除照会中に再登録し新しい削除が処理中でも旧照会のあと再開することを確認する() async throws {
        let inputData108 = try Self.makeAPIModel()
        inputData108.snapshot.hasCompletedOnboarding = true
        let oldRoute = WalkRoute(
            name: "旧",
            startedAt: Date(),
            points: [],
            distanceKm: 1,
            remoteID: "walk_01J8ZM1A2F"
        )
        inputData108.snapshot.routes = [oldRoute]
        await inputData108.persist()
        let trackingHold = ResponseHold()
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE", recorded.path.contains("walk_01J8ZM1A2F") {
                return (409, #"{"code":"ACCOUNT_DELETION_IN_PROGRESS","message":"削除中"}"#)
            }
            if recorded.method == "DELETE", recorded.path.contains("walk_01J8ZM1A2G") {
                return (409, #"{"code":"ACCOUNT_DELETION_IN_PROGRESS","message":"削除中"}"#)
            }
            if recorded.method == "DELETE", recorded.path.hasSuffix(ApiConst.accountPath) {
                return (409, #"{"code":"ACCOUNT_DELETION_IN_PROGRESS","message":"削除中"}"#)
            }
            if recorded.path.hasSuffix(ApiConst.accountDeletionPath) {
                trackingHold.waitUntilOpen()
                return (200, Self.jobJSON(status: "completed", receipt: nil))
            }
            return (200, "{}")
        }
        inputData108.deleteRoute(id: oldRoute.id)
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.path.hasSuffix(ApiConst.accountDeletionPath) }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        let startedGeneration = inputData108.resetGeneration
        await inputData108.clearLocalDataAfterAccountDeleted(expectedGeneration: startedGeneration)
        XCTAssertFalse(inputData108.snapshot.hasCompletedOnboarding)
        inputData108.completeOnboarding(
            OnboardingProfileInput(
                displayName: "みお",
                gender: .female,
                imageColor: ImageColor.defaultColor(for: .female),
                imageColorManuallySet: false,
                heightCm: 160,
                weightKg: 52,
                targetWeightKg: 50,
                residence: .unset
            )
        )
        let newRoute = WalkRoute(
            name: "新",
            startedAt: Date(),
            points: [],
            distanceKm: 1,
            remoteID: "walk_01J8ZM1A2G"
        )
        inputData108.snapshot.routes = [newRoute]
        await inputData108.persist()
        inputData108.deleteRoute(id: newRoute.id)
        for _ in 0..<50 where !AccountDeleteURLProtocol.records.contains(where: { $0.method == "DELETE" && $0.path.contains("walk_01J8ZM1A2G") }) {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertTrue(inputData108.snapshot.hasCompletedOnboarding)
        trackingHold.open()
        for _ in 0..<80 where inputData108.snapshot.hasCompletedOnboarding {
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertFalse(inputData108.snapshot.hasCompletedOnboarding)
        AccountDeleteCredentialStore.clear()
    }

    @MainActor
    func testケース60_保存データが壊れて削除が処理中なら削除中の文言を出すことを確認する() async throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("account-delete-broken-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let snapshotURL = folder.appendingPathComponent("couple-snapshot.json")
        try Data("{".utf8).write(to: snapshotURL)
        let sync = LocalCoupleSyncService(fileURL: snapshotURL)
        let store = SpotPhotoStore(directory: folder.appendingPathComponent("photos", isDirectory: true))
        let suite = "account-delete-broken-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        AccountDeleteCredentialStore.clear()
        XCTAssertTrue(AccountDeleteCredentialStore.setRequestKey("req_01J8ZK9A1B7f3c9a1e5b8d2f4a6c0e9b"))
        let inputData60 = AppModel(sync: sync, photoStore: store, inviteDefaults: defaults)
        AccountDeleteConst.pollIntervalNanosecondsForTests = 1_000_000
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [AccountDeleteURLProtocol.self]
        inputData60.forcesApiForTests = true
        inputData60.replaceAPIForTests(
            PairFitClient(session: URLSession(configuration: configuration), env: .localMock)
        )
        AccountDeleteURLProtocol.handler = { recorded in
            if recorded.method == "DELETE" {
                return (202, Self.jobJSON(status: "pending", receipt: "rcpt_01J8ZK9A1B7f3c9a1e5b8d2f4a6c0e9b"))
            }
            return (200, Self.jobJSON(status: "pending", receipt: nil))
        }
        await inputData60.bootstrap()
        XCTAssertTrue(inputData60.keepsStoredSnapshot)
        XCTAssertEqual(inputData60.statusMessage, AccountDeleteConst.deletingMessage)
        XCTAssertEqual(try String(contentsOf: snapshotURL, encoding: .utf8), "{")
    }

    @MainActor
    private static func makeAPIModel() throws -> AppModel {
        let model = try makeModel()
        AccountDeleteConst.pollIntervalNanosecondsForTests = 1_000_000
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [AccountDeleteURLProtocol.self]
        model.forcesApiForTests = true
        model.replaceAPIForTests(
            PairFitClient(session: URLSession(configuration: configuration), env: .localMock)
        )
        return model
    }

    private static let createdSpotJSON = """
    {"spot_id":"spot_01J8ZM2C3D","name":"ベンチ","lat":35.68,"lng":139.76,"memo":"","created_by_user_id":"usr_01J8ZK3M9Q","walk_id":null,"created_at":"2026-12-27T06:58:00+09:00","media":[]}
    """

    private static func jobJSON(status: String, receipt: String?) -> String {
        if let receipt {
            return #"{"deletion_id":"del_01J8ZK9A1B","deletion_receipt":"\#(receipt)","status":"\#(status)"}"#
        }
        return #"{"deletion_id":"del_01J8ZK9A1B","status":"\#(status)"}"#
    }
}

private final class CompletionGate: @unchecked Sendable {
    private let lock = NSLock()
    private var completed = false

    var allowCompleted: Bool {
        get {
            lock.lock()
            defer { lock.unlock() }
            return completed
        }
        set {
            lock.lock()
            completed = newValue
            lock.unlock()
        }
    }
}

private final class ResponseHold: @unchecked Sendable {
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

private final class CountingSnapshotSync: CoupleSyncService {
    private let inner: LocalCoupleSyncService
    private(set) var loadCount = 0

    init(inner: LocalCoupleSyncService) {
        self.inner = inner
    }

    func loadSnapshot() async throws -> CoupleSnapshot {
        loadCount += 1
        try await Task.sleep(nanoseconds: 80_000_000)
        return try await inner.loadSnapshot()
    }

    func clearStoredSnapshot() async throws {
        try await inner.clearStoredSnapshot()
    }

    func saveSnapshot(_ snapshot: CoupleSnapshot) async throws {
        try await inner.saveSnapshot(snapshot)
    }

    func sendCheer(_ stamp: CheerStamp) async throws {
        try await inner.sendCheer(stamp)
    }

    func makeShareURL() async throws -> URL {
        try await inner.makeShareURL()
    }
}

private final class AccountDeleteURLProtocol: URLProtocol {
    struct Recorded {
        var method: String
        var path: String
        var authorization: String?
        var requestKey: String?
        var receipt: String?
    }

    private static var storedRecords: [Recorded] = []
    static var records: [Recorded] {
        lock.lock()
        defer { lock.unlock() }
        return storedRecords
    }
    static var handler: ((Recorded) -> (Int, String))?
    private static let lock = NSLock()
    private static let queue = DispatchQueue(label: "account-delete-url", attributes: .concurrent)

    static func reset() {
        lock.lock()
        storedRecords = []
        handler = nil
        lock.unlock()
    }

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        let recorded = Recorded(
            method: request.httpMethod ?? "",
            path: request.url?.path ?? "",
            authorization: request.value(forHTTPHeaderField: "Authorization"),
            requestKey: request.value(forHTTPHeaderField: "Deletion-Request-Key"),
            receipt: request.value(forHTTPHeaderField: "Deletion-Receipt")
        )
        Self.lock.lock()
        Self.storedRecords.append(recorded)
        let handler = Self.handler
        Self.lock.unlock()
        Self.queue.async { [weak self] in
            guard let self else { return }
            let result = handler?(recorded) ?? (500, #"{"code":"UNHANDLED","message":"未処理"}"#)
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
