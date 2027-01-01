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

    static func shouldStartDelete(step: AccountDeleteStep, inFlight: Bool) -> Bool {
        !inFlight && (step == .confirm || step == .failed)
    }

    /// API が成功するまで端末データを消さない。
    static func shouldClearLocalData(apiSucceeded: Bool) -> Bool {
        apiSucceeded
    }

    static func stepAfterAPI(succeeded: Bool) -> AccountDeleteStep {
        succeeded ? .idle : .failed
    }
}
