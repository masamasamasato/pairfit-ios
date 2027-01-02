import Foundation

/// API 接続の定数。URL と認証はここだけで持つ。
enum ApiConst {
    static let localMockPort = 4010
    static let localMockDefaultHost = "localhost"
    static let localMockHostPlistKey = "PairFitMockHost"
    static let productionURLPlistKey = "PairFitProductionURL"
    static let urlPathSeparator = "/"
    static let apiGatewayMockURL = ""
    static var productionURL: String {
        resolvedProductionURL(
            plistURL: Bundle.main.object(forInfoDictionaryKey: productionURLPlistKey) as? String
        )
    }

    /// 空、空白、未展開のビルド変数は空文字にする。実 URL はビルド設定から入れる。
    static func resolvedProductionURL(plistURL: String?) -> String {
        let trimmed = (plistURL ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed.hasPrefix("$(") {
            return ""
        }
        return trimmedWithoutTrailingSeparator(trimmed)
    }

    /// ベース URL の末尾の区切りを除き、パス結合で二重スラッシュにしない。
    static func trimmedWithoutTrailingSeparator(_ url: String) -> String {
        var value = url
        while value.hasSuffix(urlPathSeparator) {
            value.removeLast()
        }
        return value
    }

    /// 未設定時のローカルモック URL。
    static var localMockURL: String {
        localMockURL(host: resolvedMockHost())
    }

    /// ホストからローカルモック URL を作る。空なら localhost。
    static func localMockURL(host: String?) -> String {
        "http://\(normalizedMockHost(host)):\(localMockPort)"
    }

    /// 空、空白、未展開のビルド変数は localhost にする。
    static func normalizedMockHost(_ host: String?) -> String {
        let trimmed = (host ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed.hasPrefix("$(") {
            return localMockDefaultHost
        }
        return trimmed
    }

    /// Debug だけ Info.plist のホストを読む。Release では使わない。
    static func resolvedMockHost(
        plistHost: String? = Bundle.main.object(forInfoDictionaryKey: localMockHostPlistKey) as? String,
        isDebugBuild: Bool = ApiEnv.isDebugBuild
    ) -> String? {
        guard isDebugBuild else { return nil }
        return plistHost
    }

    static let dummyToken = "mock-token"
    static let authHeader = "Authorization"
    static let bearerPrefix = "Bearer "
    static let contentTypeHeader = "Content-Type"
    static let jsonType = "application/json"

    static let mePath = "/v1/me"
    static let meDataPath = "/v1/me/data"
    static let accountPath = "/v1/account"
    static let accountDeletionPath = "/v1/account/deletion"
    static let deletionReceiptHeader = "Deletion-Receipt"
    static let deletionRequestKeyHeader = "Deletion-Request-Key"
    static let appleAuthorizationCodeHeader = "Apple-Authorization-Code"
    static let deletionInProgressCode = "ACCOUNT_DELETION_IN_PROGRESS"
    static let weeklyResultClosedCode = "WEEKLY_RESULT_CLOSED"
    static let accountDeletedCode = "ACCOUNT_DELETED"
    static let appleAuthorizationCodeRequired = "APPLE_AUTHORIZATION_CODE_REQUIRED"
    static let appleAuthorizationCodeInvalid = "APPLE_AUTHORIZATION_CODE_INVALID"
    static let appleSubjectMismatch = "APPLE_SUBJECT_MISMATCH"
    static let pairPath = "/v1/pair"
    static let pairInvitePath = "/v1/pair/invite"
    static let pairJoinPath = "/v1/pair/join"
    static let homeSummaryPath = "/v1/home/summary"
    static let walkingDistancesPath = "/v1/walking-distances"
    static let weightsPath = "/v1/weights"
    static let walksPath = "/v1/walks"
    static let spotsPath = "/v1/spots"
    static let mediaUploadPath = "/v1/media/presigned-upload"
    static let travelPath = "/v1/travel-challenges"
    static let travelActivateSuffix = "/activate"
    static let periodQuery = "period"
    static let lastWeekPeriod = "last_week"

    static let getMethod = "GET"
    static let postMethod = "POST"
    static let putMethod = "PUT"
    static let patchMethod = "PATCH"
    static let deleteMethod = "DELETE"

    static let envArg = "-PairFitAPIEnv"
    static let envDefaultsKey = "pairfit.api.env"
    static let testEnvKey = "XCTestConfigurationFilePath"
    static let timeoutSec: TimeInterval = 10
    static let okStatus = 200
    static let createdStatus = 201
    static let acceptedStatus = 202
    static let noContentStatus = 204
    static let badRequestStatus = 400
    static let unauthorizedStatus = 401
    static let notFoundStatus = 404
    static let conflictStatus = 409

    static let metersPerKm = 1000.0
    static let uuidByteCount = 16
    static let geoPairCount = 2
    static let dayFormat = "yyyy-MM-dd"
    static let posixLocale = "en_US_POSIX"
    static let httpPrefix = "http"
    static let defaultWalkTitle = "散歩"
    static let saveFailed = "保存できませんでした"
    static let deleteFailed = "削除できませんでした"
    static let japanCountryCode = "JP"
    static let japanCountryName = "日本"
}
