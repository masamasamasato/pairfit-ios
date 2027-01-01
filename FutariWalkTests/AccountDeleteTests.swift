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
    func testケース7_削除に失敗したとき登録状態と招待コードが残ることを確認する() async {
        let inputData7 = AppModel()
        inputData7.snapshot.hasCompletedOnboarding = true
        inputData7.pendingInviteCode = "PF-7K2M9Q"
        inputData7.accountDeleteStep = .confirm
        await inputData7.deleteAccount(apiSucceeded: false)
        XCTAssertTrue(inputData7.snapshot.hasCompletedOnboarding)
        XCTAssertEqual(inputData7.pendingInviteCode, "PF-7K2M9Q")
        XCTAssertEqual(inputData7.accountDeleteStep, .failed)
    }

    @MainActor
    func testケース8_削除に成功したときウェルカムへ戻り招待コードが消えることを確認する() async {
        let inputData8 = AppModel()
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
    }
}
