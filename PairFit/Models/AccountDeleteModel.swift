import Foundation

/// アカウント削除の確認段階。
enum AccountDeleteStep: Equatable {
    case idle
    case explain
    case confirm
    case failed
}

/// アカウント削除の進行。失敗時は端末データを消さない。
enum AccountDeleteModel {
    static func stepAfterTapDelete() -> AccountDeleteStep {
        .explain
    }

    static func stepAfterExplainContinue() -> AccountDeleteStep {
        .confirm
    }

    static func stepAfterCancel() -> AccountDeleteStep {
        .idle
    }

    static func shouldCallAPI(step: AccountDeleteStep, serverAlreadyDeleted: Bool = false) -> Bool {
        step == .confirm && !serverAlreadyDeleted
    }

    static func shouldStartDelete(step: AccountDeleteStep, inFlight: Bool, serverDone: Bool = false) -> Bool {
        !inFlight && (serverDone || step == .confirm || step == .failed)
    }

    /// API が成功するまで端末データを消さない。
    static func shouldClearLocalData(apiSucceeded: Bool) -> Bool {
        apiSucceeded
    }

    /// 削除ジョブが completed のときだけ端末データを消す。
    static func shouldClearLocalData(deletionStatus: String) -> Bool {
        deletionStatus == AccountDeleteConst.completedStatus
    }

    static func isPending(deletionStatus: String) -> Bool {
        deletionStatus == AccountDeleteConst.pendingStatus
    }

    static func isFailed(deletionStatus: String) -> Bool {
        deletionStatus == AccountDeleteConst.failedStatus
    }

    /// 中断した削除は、再試行キーを残して同じキーで再開する。
    static func shouldKeepDeletionCredentialsAfterFailure() -> Bool {
        true
    }

    static func stepAfterAPI(succeeded: Bool) -> AccountDeleteStep {
        succeeded ? .idle : .failed
    }

    /// 保存済みの receipt か再試行キー、または別端末の削除追跡があれば、起動時に削除を再開する。
    static func shouldResume(receipt: String, requestKey: String, serverDone: Bool, remoteFollow: Bool = false) -> Bool {
        serverDone || remoteFollow || !receipt.isEmpty || !requestKey.isEmpty
    }

    /// 削除の再開を処理した起動では、通常の読み込みへ進まない。
    static func shouldStopBootstrapAfterDeletionResume(resumed: Bool) -> Bool {
        resumed
    }

    /// 削除の再開が終わるまで、ホームへ進まず再試行を出す。
    static func shouldBlockLaunchUntilDeletionFinishes(step: AccountDeleteStep) -> Bool {
        step != .idle
    }

    /// 削除の世代が変わったあとは、遅れて返ったスポット更新を反映しない。
    static func shouldApplySpotUpdate(generationMatches: Bool, serverDone: Bool) -> Bool {
        generationMatches && !serverDone
    }

    /// 401 だけでは削除完了としない。
    static func shouldClearLocalDataAfterUnauthorized() -> Bool {
        false
    }

    /// 401 `ACCOUNT_DELETED` のときだけ、削除済みとして端末データを消す。
    static func shouldClearLocalDataAfterAccountDeleted() -> Bool {
        true
    }

    /// 起動時の再開が pending のまま時間切れになったら、削除中と出してホームへ進める。
    static func shouldContinueBootstrapAfterPendingTimeout(
        isLaunchResume: Bool,
        step: AccountDeleteStep,
        statusMessage: String?
    ) -> Bool {
        isLaunchResume && step == .confirm && statusMessage == AccountDeleteConst.deletingMessage
    }

    /// 照会が上限に達しても pending なら、失敗にせず次回の起動で照会を続ける。
    static func shouldKeepDeletionPendingAfterPollTimeout(deletionStatus: String) -> Bool {
        isPending(deletionStatus: deletionStatus)
    }

    /// Apple の code をまだ取れない起動では、再試行画面で止めない。
    static func shouldBlockLaunchWhenAppleCodeMissing(
        isLaunchResume: Bool,
        codeAvailable: Bool,
        keepsStoredSnapshot: Bool
    ) -> Bool {
        keepsStoredSnapshot || !(isLaunchResume && !codeAvailable)
    }

    /// code 不足で資格情報だけ残した起動では、通常の初期同期へ進む。
    static func shouldContinueBootstrapAfterDeferredDeletion(step: AccountDeleteStep, hasCredentials: Bool) -> Bool {
        step == .idle && hasCredentials
    }

    /// Apple の code が無効、または利用者が一致しない起動では、再試行画面で止めない。
    static func shouldDeferLaunchWhenAppleCodeRejected(
        isLaunchResume: Bool,
        keepsStoredSnapshot: Bool
    ) -> Bool {
        isLaunchResume && !keepsStoredSnapshot
    }

    /// receipt は 32〜128 文字の英数字と `_` `-` だけ。形式が違う値は照会に使わない。
    static func isWellFormedDeletionSecret(_ value: String) -> Bool {
        guard (32...128).contains(value.count) else { return false }
        return value.unicodeScalars.allSatisfy { scalar in
            switch scalar.value {
            case 48...57, 65...90, 97...122:
                return true
            default:
                return scalar == "_" || scalar == "-"
            }
        }
    }

    /// receipt を保存するのは、202 で受け取った形式の合う値だけ。
    static func shouldStoreDeletionReceipt(httpStatus: Int, receipt: String) -> Bool {
        httpStatus == 202 && isWellFormedDeletionSecret(receipt)
    }

    /// 別端末の削除を追跡中で receipt がまだないときは、再試行キーがあっても JWT 照会へ進む。
    /// サーバー削除が済んで端末消去だけ残っているときは、照会ではなく端末消去を再試行する。
    static func shouldFollowRemoteDeletion(remoteFollow: Bool, receipt: String, serverDone: Bool = false) -> Bool {
        !serverDone && remoteFollow && receipt.isEmpty
    }

    static func shouldKeepPolling(attempt: Int, limit: Int = AccountDeleteConst.maxPollAttempts) -> Bool {
        attempt < limit
    }

    static func shouldReaccept(attempt: Int, limit: Int = AccountDeleteConst.maxAcceptAttempts) -> Bool {
        attempt < limit
    }

    /// 削除で世代が進んだあとは、古い保存を書き戻さない。
    static func shouldRewriteSnapshot(generationMatches: Bool) -> Bool {
        generationMatches
    }

    /// 保存データを読めず、削除も終わっていないときは未読の JSON を守る。
    static func shouldProtectUnreadSnapshot(deletionFinished: Bool) -> Bool {
        !deletionFinished
    }

    /// 削除で世代が進んだあとや、サーバー削除済みのときは、失敗した削除の記録を戻さない。
    /// リセットで世代が進んでも、リセットが記録を消していなければ戻す。
    static func shouldRestoreDeletedRecord(
        generationMatches: Bool,
        serverDone: Bool,
        resetClearedRecords: Bool = false
    ) -> Bool {
        !serverDone && (generationMatches || !resetClearedRecords)
    }
}
