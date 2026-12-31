import CoreGraphics
import Foundation

/// 招待コードと招待リンクの定数。形式は OpenAPI の PF-7K2M9Q と 7 日間有効に合わせる。
enum InviteConst {
    static let prefix = "PF-"
    static let bodyLength = 6
    static let expiresDays = 7
    static let charset = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
    static let urlScheme = "pairfit"
    static let urlHost = "invite"
    static let urlCodeQuery = "code"
    static let secondsPerDay: TimeInterval = 86_400
    static let expiryDateFormat = "yyyy年M月d日"
    static let expiryLocale = "ja_JP"
    static let expirySuffix = "まで"
    static let codeFontSize: CGFloat = 32
    static let actionHeight: CGFloat = 52
    static let partnerTitle = "パートナー連携"
    static let inviteTitle = "招待する"
    static let unpairedLabel = "未連携"
    static let sendTitle = "招待を送る"
    static let copyTitle = "コードをコピー"
    static let copiedToast = "コピーしました"
    static let joinTitle = "続ける"
    static let codePlaceholder = "招待コード"
    static let invalidCodeToast = "招待コードが正しくありません"
    static let issueFailedToast = "招待コードを発行できませんでした"
    static let pairStatusFailedMessage = "連携状態を確認できませんでした"
    static let pairStatusRetryTitle = "再試行"
    static let pairStatusCancelTitle = "キャンセル"
    static let issueRetryTitle = "再発行"
    static let shareLead = "さんから PairFit の招待です。招待コード："
    static let localCodeDefaultsKey = "pairfit.invite.local.code"
    static let localExpiryDefaultsKey = "pairfit.invite.local.expiresAt"
}
