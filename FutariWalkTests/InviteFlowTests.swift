import XCTest
@testable import FutariWalk

final class InviteFlowTests: XCTestCase {
    func testケース1_招待コードがPFと英数字6文字のとき有効であることを確認する() {
        XCTAssertEqual(InviteCode.validated("PF-7K2M9Q"), "PF-7K2M9Q")
        XCTAssertEqual(InviteCode.validated("  pf-7k2m9q  "), "PF-7K2M9Q")
        XCTAssertTrue(InviteCode.isValid("PF-ABCDEF"))
        XCTAssertTrue(InviteCode.isValid("PF-000000"))
    }

    func testケース2_招待コードの桁や文字が境界から外れたとき無効であることを確認する() {
        XCTAssertNil(InviteCode.validated(""))
        XCTAssertNil(InviteCode.validated("PF-"))
        XCTAssertNil(InviteCode.validated("PF-7K2M9"))
        XCTAssertNil(InviteCode.validated("PF-7K2M9QX"))
        XCTAssertNil(InviteCode.validated("PF-7K2M9!"))
        XCTAssertNil(InviteCode.validated("XX-7K2M9Q"))
        XCTAssertNil(InviteCode.validated("PF7K2M9Q"))
        XCTAssertNil(InviteCode.validated("PF-7K2M9 Q"))
        XCTAssertNil(InviteCode.validated("PF-12ß34"))
    }

    func testケース3_招待リンクを解析したとき正しいコードだけ取り出せることを確認する() {
        let valid = URL(string: "pairfit://invite?code=PF-7K2M9Q")!
        XCTAssertEqual(InviteCode.parse(valid), "PF-7K2M9Q")
        XCTAssertEqual(InviteCode.parse(URL(string: "pairfit://invite?code=pf-7k2m9q")!), "PF-7K2M9Q")

        XCTAssertNil(InviteCode.parse(URL(string: "pairfit://invite?code=PF-7K2M9")!))
        XCTAssertNil(InviteCode.parse(URL(string: "pairfit://invite?code=INVALID")!))
        XCTAssertNil(InviteCode.parse(URL(string: "pairfit://invite")!))
        XCTAssertNil(InviteCode.parse(URL(string: "https://invite?code=PF-7K2M9Q")!))
        XCTAssertNil(InviteCode.parse(URL(string: "pairfit://other?code=PF-7K2M9Q")!))
        XCTAssertNil(InviteCode.parse(URL(string: "pairfit://invite?code=PF-7K2M9Q%0AJOIN")!))
    }

    func testケース4_共有本文を作ったとき名前とコードとリンクが入ることを確認する() {
        let text = InviteCode.shareText(inviterName: "まさと", code: "PF-7K2M9Q")
        XCTAssertEqual(
            text,
            "まさとさんから PairFit の招待です。招待コード：PF-7K2M9Q\npairfit://invite?code=PF-7K2M9Q"
        )
        XCTAssertEqual(
            InviteCode.shareText(inviterName: "", code: "PF-7K2M9Q"),
            "あなたさんから PairFit の招待です。招待コード：PF-7K2M9Q\npairfit://invite?code=PF-7K2M9Q"
        )
        XCTAssertNil(InviteCode.shareText(inviterName: "まさと", code: "bad"))
    }

    func testケース5_連携済みのとき招待を出さず解除だけ出すことを確認する() {
        XCTAssertTrue(PartnerLinkPresentation.isPaired(status: .paired))
        XCTAssertFalse(PartnerLinkPresentation.isPaired(status: .none))
        XCTAssertFalse(PartnerLinkPresentation.isPaired(status: .invited))
        XCTAssertFalse(PartnerLinkPresentation.showsInvite(isPaired: true))
        XCTAssertFalse(PartnerLinkPresentation.showsJoinField(isPaired: true))
        XCTAssertTrue(PartnerLinkPresentation.showsUnlink(isPaired: true))
    }

    func testケース6_未連携のとき招待と入力を出し解除を出さないことを確認する() {
        XCTAssertFalse(PartnerLinkPresentation.isPaired(status: .none))
        XCTAssertTrue(PartnerLinkPresentation.showsInvite(isPaired: false))
        XCTAssertTrue(PartnerLinkPresentation.showsJoinField(isPaired: false))
        XCTAssertFalse(PartnerLinkPresentation.showsUnlink(isPaired: false))
    }

    func testケース7_招待リンクを開いたとき登録状態に応じた入力先になることを確認する() {
        XCTAssertEqual(
            InviteOpenRouter.route(code: "PF-7K2M9Q", hasCompletedOnboarding: false, isPaired: false),
            .welcomeEntry
        )
        XCTAssertEqual(
            InviteOpenRouter.route(code: "PF-7K2M9Q", hasCompletedOnboarding: true, isPaired: false),
            .partnerEntry
        )
        XCTAssertEqual(
            InviteOpenRouter.route(code: "PF-7K2M9Q", hasCompletedOnboarding: true, isPaired: true),
            .alreadyPaired
        )
        XCTAssertEqual(
            InviteOpenRouter.route(code: nil, hasCompletedOnboarding: false, isPaired: false),
            .ignore
        )
    }

    func testケース9_ペア状態の取得に失敗して招待コードが残っているとき再試行を出すことを確認する() {
        XCTAssertTrue(
            InvitePairStatusPresentation.showsRetry(
                hasPendingCode: true,
                isHome: true,
                inviteCheckConfirmed: false,
                fetchFailed: true
            )
        )
        XCTAssertFalse(
            InvitePairStatusPresentation.showsRetry(
                hasPendingCode: true,
                isHome: true,
                inviteCheckConfirmed: false,
                fetchFailed: false
            )
        )
        XCTAssertFalse(
            InvitePairStatusPresentation.showsRetry(
                hasPendingCode: false,
                isHome: true,
                inviteCheckConfirmed: false,
                fetchFailed: true
            )
        )
        XCTAssertFalse(
            InvitePairStatusPresentation.showsRetry(
                hasPendingCode: true,
                isHome: false,
                inviteCheckConfirmed: false,
                fetchFailed: true
            )
        )
    }

    func testケース10_今回のペア状態が取れたとき再試行を出さないことを確認する() {
        XCTAssertFalse(
            InvitePairStatusPresentation.showsRetry(
                hasPendingCode: true,
                isHome: true,
                inviteCheckConfirmed: true,
                fetchFailed: true
            )
        )
        XCTAssertEqual(InviteConst.pairStatusRetryTitle, "再試行")
        XCTAssertEqual(InviteConst.pairStatusFailedMessage, "連携状態を確認できませんでした")
        XCTAssertEqual(InviteConst.pairStatusCancelTitle, "キャンセル")
    }

    func testケース11_過去にペア状態を取れていても今回の確認前は招待を進めないことを確認する() {
        XCTAssertTrue(
            InvitePairStatusPresentation.shouldWaitForFreshStatus(
                hasPendingCode: true,
                isHome: true,
                skipsApi: false,
                inviteCheckConfirmed: false
            )
        )
        XCTAssertTrue(
            InvitePairStatusPresentation.showsRetry(
                hasPendingCode: true,
                isHome: true,
                inviteCheckConfirmed: false,
                fetchFailed: true
            )
        )
    }

    func testケース12_後から今回のペア状態が取れたとき保留中の招待を進められることを確認する() {
        XCTAssertFalse(
            InvitePairStatusPresentation.shouldWaitForFreshStatus(
                hasPendingCode: true,
                isHome: true,
                skipsApi: false,
                inviteCheckConfirmed: true
            )
        )
        XCTAssertEqual(
            InviteOpenRouter.route(code: "PF-7K2M9Q", hasCompletedOnboarding: true, isPaired: false),
            .partnerEntry
        )
    }

    func testケース13_再試行画面のキャンセル文言があることを確認する() {
        XCTAssertEqual(InviteConst.pairStatusCancelTitle, "キャンセル")
    }

    func testケース15_招待受信前の取得結果ではペア状態を上書きしないことを確認する() {
        XCTAssertFalse(
            InvitePairStatusPresentation.acceptsPairStatus(
                startedCheckID: 1,
                currentCheckID: 2
            )
        )
        XCTAssertTrue(
            InvitePairStatusPresentation.acceptsPairStatus(
                startedCheckID: 2,
                currentCheckID: 2
            )
        )
    }

    func testケース17_保留コードを捨てた後でも古い取得結果は受理しないことを確認する() {
        XCTAssertFalse(
            InvitePairStatusPresentation.acceptsPairStatus(
                startedCheckID: 1,
                currentCheckID: 2
            )
        )
    }

    func testケース18_古い世代の取得が残っていても今の取得が尽きたら失敗にすることを確認する() {
        XCTAssertTrue(
            InvitePairStatusPresentation.marksFetchFailed(
                startedCheckID: 2,
                currentCheckID: 2,
                hasPendingCode: true,
                inviteCheckConfirmed: false,
                inFlightCount: 0
            )
        )
    }

    func testケース16_古い招待取得の失敗では今の招待を失敗にしないことを確認する() {
        XCTAssertFalse(
            InvitePairStatusPresentation.marksFetchFailed(
                startedCheckID: 1,
                currentCheckID: 2,
                hasPendingCode: true,
                inviteCheckConfirmed: false,
                inFlightCount: 0
            )
        )
        XCTAssertFalse(
            InvitePairStatusPresentation.marksFetchFailed(
                startedCheckID: 2,
                currentCheckID: 2,
                hasPendingCode: true,
                inviteCheckConfirmed: false,
                inFlightCount: 1
            )
        )
        XCTAssertTrue(
            InvitePairStatusPresentation.marksFetchFailed(
                startedCheckID: 2,
                currentCheckID: 2,
                hasPendingCode: true,
                inviteCheckConfirmed: false,
                inFlightCount: 0
            )
        )
    }

    func testケース14_招待受信前に始めた取得では今回の確認済みにしないことを確認する() {
        XCTAssertFalse(
            InvitePairStatusPresentation.confirmsInvite(
                startedCheckID: 1,
                currentCheckID: 2,
                hasPendingCode: true
            )
        )
        XCTAssertTrue(
            InvitePairStatusPresentation.confirmsInvite(
                startedCheckID: 2,
                currentCheckID: 2,
                hasPendingCode: true
            )
        )
        XCTAssertFalse(
            InvitePairStatusPresentation.confirmsInvite(
                startedCheckID: 2,
                currentCheckID: 2,
                hasPendingCode: false
            )
        )
    }

    func testケース19_先に始めたペア取得の応答では新しい取得結果を上書きしないことを確認する() {
        XCTAssertFalse(InvitePairStatusPresentation.acceptsPairFetch(startedSeq: 1, currentSeq: 2))
        XCTAssertTrue(InvitePairStatusPresentation.acceptsPairFetch(startedSeq: 2, currentSeq: 2))
    }

    func testケース20_ペア状態の確認前は招待コードを入力欄へ入れないことを確認する() {
        XCTAssertFalse(
            InvitePairStatusPresentation.canFillPendingInvite(
                inviteCheckConfirmed: false,
                skipsApi: false
            )
        )
        XCTAssertTrue(
            InvitePairStatusPresentation.canFillPendingInvite(
                inviteCheckConfirmed: true,
                skipsApi: false
            )
        )
        XCTAssertEqual(InviteConst.issueRetryTitle, "再発行")
    }

    @MainActor
    func testケース21_招待コードを捨てたとき連携シートの表示要求も消えることを確認する() {
        XCTAssertEqual(InviteConst.pairStatusCancelTitle, "キャンセル")
        XCTAssertFalse(
            InvitePairStatusPresentation.marksFetchFailed(
                startedCheckID: 2,
                currentCheckID: 2,
                hasPendingCode: true,
                inviteCheckConfirmed: false,
                inFlightCount: 1
            )
        )
        XCTAssertTrue(
            InvitePairStatusPresentation.marksFetchFailed(
                startedCheckID: 2,
                currentCheckID: 2,
                hasPendingCode: true,
                inviteCheckConfirmed: false,
                inFlightCount: 0
            )
        )
        let model = AppModel()
        model.pendingInviteCode = "PF-7K2M9Q"
        model.shouldOpenPartnerLink = true
        model.clearPendingInviteCode()
        XCTAssertNil(model.pendingInviteCode)
        XCTAssertFalse(model.shouldOpenPartnerLink)
    }

    func testケース8_有効期限の文言を作ったとき日付だけを小さく出すことを確認する() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let date = calendar.date(from: DateComponents(year: 2027, month: 1, day: 7))!
        XCTAssertTrue(InviteCode.expiryCaption(expiresAt: date).hasSuffix(InviteConst.expirySuffix))
        XCTAssertEqual(InviteConst.expiresDays, 7)
        XCTAssertEqual(InviteConst.prefix + String(repeating: "A", count: InviteConst.bodyLength), "PF-AAAAAA")
    }
}
