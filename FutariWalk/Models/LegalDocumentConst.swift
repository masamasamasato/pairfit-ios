import Foundation

/// 規約画面の文言、日付、同梱ファイル名。文面の差し替えはここか Markdown だけ触る。
enum LegalDocumentConst {
    static let termsTitle = "利用規約"
    static let privacyTitle = "プライバシーポリシー"
    static let licensesTitle = "著作権・ライセンス"

    static let termsFileName = "terms"
    static let privacyFileName = "privacy"
    static let licensesFileName = "licenses"
    static let markdownExtension = "md"
    static let markdownSubdirectory = "Legal"

    static let enactedOn = "2027年1月1日"
    static let updatedOn = "2027年1月1日"
    static let enactedLabel = "制定日"
    static let updatedLabel = "最終更新日"

    static let operatorPlaceholder = "（運営者名）"
    static let contactPlaceholder = "（問い合わせ先）"
    static let retentionPlaceholder = "（保存期間）"

    static let copyrightNotice = "© 2027 PairFit"
    static let agreementLead = "利用規約とプライバシーポリシーに同意してはじめる"
    static let agreementTermsLink = "利用規約"
    static let agreementPrivacyLink = "プライバシーポリシー"
    static let closeTitle = "閉じる"
    static let missingBody = "本文を読み込めませんでした"

    static let termsRowID = "row_profile_terms"
    static let privacyRowID = "row_profile_privacy"
    static let licensesRowID = "row_profile_licenses"
    static let screenID = "screen_legal_document"
    static let agreementID = "label_onboarding_agreement"
    static let agreementTermsID = "link_onboarding_terms"
    static let agreementPrivacyID = "link_onboarding_privacy"

    static let termsIcon = "doc.text"
    static let privacyIcon = "hand.raised"
    static let licensesIcon = "c.circle"
}
