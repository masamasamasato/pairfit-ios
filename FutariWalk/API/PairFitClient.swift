import Foundation
import PairFitAPI

/// ホーム集計など、PairFit API を呼ぶ入口。
final class PairFitClient {
    let session: URLSession
    let env: ApiEnv
    let token: String

    init(
        session: URLSession = .shared,
        env: ApiEnv = .current(),
        token: String = ApiConst.dummyToken
    ) {
        self.session = session
        self.env = env
        self.token = token
    }

    func homeSummaryURL(period: HomeBattlePeriod) throws -> URL {
        let base = env.baseURL
        guard !base.isEmpty else { throw ApiFault.emptyURL }
        guard var parts = URLComponents(string: base + ApiConst.homeSummaryPath) else {
            throw ApiFault.badURL
        }
        parts.queryItems = [URLQueryItem(name: ApiConst.periodQuery, value: period.rawValue)]
        guard let url = parts.url else { throw ApiFault.badURL }
        return url
    }

    func getHomeSummary(period: HomeBattlePeriod) async throws -> HomeSummary {
        let url = try homeSummaryURL(period: period)
        var request = URLRequest(url: url, timeoutInterval: ApiConst.timeoutSec)
        request.httpMethod = "GET"
        request.setValue(ApiConst.bearerPrefix + token, forHTTPHeaderField: ApiConst.authHeader)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ApiFault.badBody }
        guard http.statusCode == ApiConst.okStatus else { throw ApiFault.badStatus(http.statusCode) }

        do {
            let summary = try JSONDecoder().decode(HomeSummary.self, from: data)
            guard HomeSummaryMapper.matches(summary, period: period) else { throw ApiFault.badBody }
            return summary
        } catch let fault as ApiFault {
            throw fault
        } catch {
            throw ApiFault.badBody
        }
    }
}
