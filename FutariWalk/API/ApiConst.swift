import Foundation

/// API 接続の定数。URL と認証はここだけで持つ。
enum ApiConst {
    static let localMockURL = "http://localhost:4010"
    static let apiGatewayMockURL = ""
    static let productionURL = ""

    static let dummyToken = "mock-token"
    static let authHeader = "Authorization"
    static let bearerPrefix = "Bearer "
    static let homeSummaryPath = "/v1/home/summary"
    static let periodQuery = "period"

    static let envArg = "-PairFitAPIEnv"
    static let envDefaultsKey = "pairfit.api.env"
    static let testEnvKey = "XCTestConfigurationFilePath"
    static let timeoutSec: TimeInterval = 10
    static let okStatus = 200
}
