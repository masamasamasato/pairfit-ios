import Foundation

/// アカウント削除の文言と保存キー。
enum AccountDeleteConst {
    static let rowTitle = "アカウントを削除"
    static let firstTitle = "アカウントを削除"
    static let firstMessage = "プロフィール、記録、写真、招待コード、パートナー連携が消えます。"
    static let firstContinue = "続ける"
    static let secondTitle = "本当に削除しますか"
    static let secondMessage = "この操作は取り消せません。"
    static let secondConfirm = "削除する"
    static let cancel = "キャンセル"
    static let retry = "再試行"
    static let failedTitle = "削除できませんでした"
    static let deletingMessage = "アカウントを削除しています"
    static let apiPath = "/v1/account"
    static let deletionPath = "/v1/account/deletion"
    static let receiptDefaultsKey = "pairfit.accountDeletion.receipt"
    static let requestKeyDefaultsKey = "pairfit.accountDeletion.requestKey"
    static let serverDoneDefaultsKey = "pairfit.accountDeletion.serverDone"
    static let remoteFollowDefaultsKey = "pairfit.accountDeletion.remoteFollow"
    static let sawDeletionJobDefaultsKey = "pairfit.accountDeletion.sawDeletionJob"
    static let pendingRestoresDefaultsKey = "pairfit.accountDeletion.pendingRestores"
    static let weightDayGenerationDefaultsKey = "pairfit.accountDeletion.weightDayGeneration"
    static let defaultPollIntervalNanoseconds: UInt64 = 2_000_000_000
#if DEBUG
    /// テストだけが、照会の待ち時間を短くする。
    static var pollIntervalNanosecondsForTests: UInt64?
#endif
    static var pollIntervalNanoseconds: UInt64 {
#if DEBUG
        pollIntervalNanosecondsForTests ?? defaultPollIntervalNanoseconds
#else
        defaultPollIntervalNanoseconds
#endif
    }
    static let maxPollAttempts = 45
    static let maxAcceptAttempts = 3
    static let completedStatus = "completed"
    static let failedStatus = "failed"
    static let pendingStatus = "pending"
}
