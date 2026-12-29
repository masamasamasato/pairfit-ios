import Foundation

/// 接続先。未デプロイの URL は空文字。
enum ApiEnv: String, CaseIterable {
    case localMock
    case apiGatewayMock
    case production

    var baseURL: String {
        switch self {
        case .localMock: return ApiConst.localMockURL
        case .apiGatewayMock: return ApiConst.apiGatewayMockURL
        case .production: return ApiConst.productionURL
        }
    }

    /// 起動引数、保存値、ビルド構成の順で決める。
    static func current(
        arguments: [String] = ProcessInfo.processInfo.arguments,
        defaults: UserDefaults = .standard
    ) -> ApiEnv {
        if let argEnv = envFromArguments(arguments) {
            return argEnv
        }
        if let raw = defaults.string(forKey: ApiConst.envDefaultsKey),
           let saved = ApiEnv(rawValue: raw) {
            return saved
        }
        #if DEBUG
        return .localMock
        #else
        return .production
        #endif
    }

    static func envFromArguments(_ arguments: [String]) -> ApiEnv? {
        guard let index = arguments.firstIndex(of: ApiConst.envArg) else { return nil }
        let valueIndex = arguments.index(after: index)
        guard arguments.indices.contains(valueIndex) else { return nil }
        return ApiEnv(rawValue: arguments[valueIndex])
    }
}
