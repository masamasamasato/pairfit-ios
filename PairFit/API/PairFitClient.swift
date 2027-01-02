import Foundation
import PairFitAPI

/// PairFit API を呼ぶ入口。メソッド名は operationId と同じ。
final class PairFitClient {
    let session: URLSession
    let env: ApiEnv
    let token: String
    private let encoder = JSONEncoder()

    init(
        session: URLSession = .shared,
        env: ApiEnv = .current(),
        token: String = ApiConst.dummyToken
    ) {
        self.session = session
        self.env = env
        self.token = token
    }

    func getMe() async throws -> Me {
        try await send(try getMeRequest(), as: Me.self, status: ApiConst.okStatus)
    }

    func updateMe(body: MeUpdate) async throws -> Me {
        try await send(try updateMeRequest(body: body), as: Me.self, status: ApiConst.okStatus)
    }

    func resetMyData() async throws -> ResetResult {
        try await send(try resetMyDataRequest(), as: ResetResult.self, status: ApiConst.okStatus)
    }

    func requestAccountDeletion(
        requestKey: String,
        includeAuthorization: Bool = true,
        appleAuthorizationCode: String? = nil
    ) async throws -> AccountDeletionJob {
        try await send(
            try deleteAccountRequest(
                requestKey: requestKey,
                includeAuthorization: includeAuthorization,
                appleAuthorizationCode: appleAuthorizationCode
            ),
            as: AccountDeletionJob.self,
            status: ApiConst.acceptedStatus
        )
    }

    func getAccountDeletion(receipt: String) async throws -> AccountDeletionJob {
        try await send(
            try getAccountDeletionRequest(receipt: receipt),
            as: AccountDeletionJob.self,
            status: ApiConst.okStatus
        )
    }

    func getPair() async throws -> Pair {
        try await send(try getPairRequest(), as: Pair.self, status: ApiConst.okStatus)
    }

    func createPairInvite() async throws -> PairInvite {
        try await send(try createPairInviteRequest(), as: PairInvite.self, status: ApiConst.createdStatus)
    }

    func joinPair(body: PairJoinInput) async throws -> Pair {
        try await send(try joinPairRequest(body: body), as: Pair.self, status: ApiConst.okStatus)
    }

    func deletePair() async throws -> Pair {
        try await send(try deletePairRequest(), as: Pair.self, status: ApiConst.okStatus)
    }

    func getHomeSummary(period: HomeBattlePeriod) async throws -> HomeSummary {
        try await getHomeSummary(periodRaw: period.rawValue)
    }

    func getHomeSummary(periodRaw: String) async throws -> HomeSummary {
        let summary = try await send(try getHomeSummaryRequest(periodRaw: periodRaw), as: HomeSummary.self, status: ApiConst.okStatus)
        guard HomeSummaryMapper.matches(summary, periodRaw: periodRaw) else { throw ApiFault.badBody }
        return summary
    }

    func listWeights(period: String) async throws -> WeightHistory {
        try await send(try listWeightsRequest(period: period), as: WeightHistory.self, status: ApiConst.okStatus)
    }

    func saveWalkingDistance(recordedDate: String, body: WalkingDistanceInput) async throws -> WalkingDistance {
        try await send(
            try saveWalkingDistanceRequest(recordedDate: recordedDate, body: body),
            as: WalkingDistance.self,
            status: ApiConst.okStatus
        )
    }

    func saveWeight(body: WeightInput) async throws -> PairFitAPI.WeightLog {
        try await send(try saveWeightRequest(body: body), as: PairFitAPI.WeightLog.self, status: ApiConst.createdStatus)
    }

    func deleteWeight(recordedDate: String) async throws {
        try await sendEmpty(try deleteWeightRequest(recordedDate: recordedDate), status: ApiConst.noContentStatus)
    }

    func listWalks() async throws -> [PairFitAPI.WalkSummary] {
        try await send(try listWalksRequest(), as: WalkListBody.self, status: ApiConst.okStatus).walks
    }

    func createWalk(body: WalkInput) async throws -> WalkDetail {
        try await send(try createWalkRequest(body: body), as: WalkDetail.self, status: ApiConst.createdStatus)
    }

    func getWalk(walkId: String) async throws -> WalkDetail {
        try await send(try getWalkRequest(walkId: walkId), as: WalkDetail.self, status: ApiConst.okStatus)
    }

    func deleteWalk(walkId: String) async throws {
        try await sendEmpty(try deleteWalkRequest(walkId: walkId), status: ApiConst.noContentStatus)
    }

    func listSpots() async throws -> [Spot] {
        try await send(try listSpotsRequest(), as: SpotListBody.self, status: ApiConst.okStatus).spots
    }

    func createSpot(body: SpotInput) async throws -> Spot {
        try await send(try createSpotRequest(body: body), as: Spot.self, status: ApiConst.createdStatus)
    }

    func updateSpot(spotId: String, body: SpotUpdate) async throws -> Spot {
        try await send(try updateSpotRequest(spotId: spotId, body: body), as: Spot.self, status: ApiConst.okStatus)
    }

    func deleteSpot(spotId: String) async throws {
        try await sendEmpty(try deleteSpotRequest(spotId: spotId), status: ApiConst.noContentStatus)
    }

    func createPresignedUpload(body: PresignedUploadInput) async throws -> PresignedUpload {
        try await send(try createPresignedUploadRequest(body: body), as: PresignedUpload.self, status: ApiConst.createdStatus)
    }

    func listTravelChallenges() async throws -> [TravelChallenge] {
        try await send(try listTravelChallengesRequest(), as: TravelListBody.self, status: ApiConst.okStatus).courses
    }

    func selectTravelChallenge(courseId: String) async throws -> TravelChallenge {
        try await send(try selectTravelChallengeRequest(courseId: courseId), as: TravelChallenge.self, status: ApiConst.okStatus)
    }

    func homeSummaryURL(period: HomeBattlePeriod) throws -> URL {
        try url(for: try getHomeSummaryCall(period: period))
    }

    func getMeRequest() throws -> URLRequest { try urlRequest(getMeCall()) }
    func updateMeRequest(body: MeUpdate) throws -> URLRequest { try urlRequest(try updateMeCall(body: body)) }
    func resetMyDataRequest() throws -> URLRequest { try urlRequest(resetMyDataCall()) }
    func deleteAccountRequest(
        requestKey: String,
        includeAuthorization: Bool = true,
        appleAuthorizationCode: String? = nil
    ) throws -> URLRequest {
        var request = try urlRequest(deleteAccountCall())
        if !includeAuthorization {
            request.setValue(nil, forHTTPHeaderField: ApiConst.authHeader)
        }
        request.setValue(requestKey, forHTTPHeaderField: ApiConst.deletionRequestKeyHeader)
        if let appleAuthorizationCode, !appleAuthorizationCode.isEmpty {
            request.setValue(appleAuthorizationCode, forHTTPHeaderField: ApiConst.appleAuthorizationCodeHeader)
        }
        return request
    }
    func getAccountDeletionRequest(receipt: String) throws -> URLRequest {
        var request = try urlRequest(getAccountDeletionCall())
        if AccountDeleteModel.isWellFormedDeletionSecret(receipt) {
            request.setValue(receipt, forHTTPHeaderField: ApiConst.deletionReceiptHeader)
            request.setValue(nil, forHTTPHeaderField: ApiConst.authHeader)
        }
        return request
    }
    func getPairRequest() throws -> URLRequest { try urlRequest(getPairCall()) }
    func createPairInviteRequest() throws -> URLRequest { try urlRequest(createPairInviteCall()) }
    func joinPairRequest(body: PairJoinInput) throws -> URLRequest { try urlRequest(try joinPairCall(body: body)) }
    func deletePairRequest() throws -> URLRequest { try urlRequest(deletePairCall()) }
    func getHomeSummaryRequest(period: HomeBattlePeriod) throws -> URLRequest { try urlRequest(try getHomeSummaryCall(period: period)) }
    func getHomeSummaryRequest(periodRaw: String) throws -> URLRequest { try urlRequest(getHomeSummaryCall(periodRaw: periodRaw)) }
    func listWeightsRequest(period: String) throws -> URLRequest { try urlRequest(try listWeightsCall(period: period)) }
    func saveWalkingDistanceRequest(recordedDate: String, body: WalkingDistanceInput) throws -> URLRequest {
        try urlRequest(try saveWalkingDistanceCall(recordedDate: recordedDate, body: body))
    }
    func saveWeightRequest(body: WeightInput) throws -> URLRequest { try urlRequest(try saveWeightCall(body: body)) }
    func deleteWeightRequest(recordedDate: String) throws -> URLRequest { try urlRequest(deleteWeightCall(recordedDate: recordedDate)) }
    func listWalksRequest() throws -> URLRequest { try urlRequest(listWalksCall()) }
    func createWalkRequest(body: WalkInput) throws -> URLRequest { try urlRequest(try createWalkCall(body: body)) }
    func getWalkRequest(walkId: String) throws -> URLRequest { try urlRequest(getWalkCall(walkId: walkId)) }
    func deleteWalkRequest(walkId: String) throws -> URLRequest { try urlRequest(deleteWalkCall(walkId: walkId)) }
    func listSpotsRequest() throws -> URLRequest { try urlRequest(listSpotsCall()) }
    func createSpotRequest(body: SpotInput) throws -> URLRequest { try urlRequest(try createSpotCall(body: body)) }
    func updateSpotRequest(spotId: String, body: SpotUpdate) throws -> URLRequest { try urlRequest(try updateSpotCall(spotId: spotId, body: body)) }
    func deleteSpotRequest(spotId: String) throws -> URLRequest { try urlRequest(deleteSpotCall(spotId: spotId)) }
    func createPresignedUploadRequest(body: PresignedUploadInput) throws -> URLRequest { try urlRequest(try createPresignedUploadCall(body: body)) }
    func listTravelChallengesRequest() throws -> URLRequest { try urlRequest(listTravelChallengesCall()) }
    func selectTravelChallengeRequest(courseId: String) throws -> URLRequest { try urlRequest(selectTravelChallengeCall(courseId: courseId)) }

    func getMeCall() -> ApiCall { call(ApiConst.getMethod, ApiConst.mePath) }
    func updateMeCall(body: MeUpdate) throws -> ApiCall { try call(ApiConst.putMethod, ApiConst.mePath, body: body) }
    func resetMyDataCall() -> ApiCall { call(ApiConst.deleteMethod, ApiConst.meDataPath) }
    func deleteAccountCall() -> ApiCall { call(ApiConst.deleteMethod, ApiConst.accountPath) }
    func getAccountDeletionCall() -> ApiCall { call(ApiConst.getMethod, ApiConst.accountDeletionPath) }
    func getPairCall() -> ApiCall { call(ApiConst.getMethod, ApiConst.pairPath) }
    func createPairInviteCall() -> ApiCall { call(ApiConst.postMethod, ApiConst.pairInvitePath) }
    func joinPairCall(body: PairJoinInput) throws -> ApiCall { try call(ApiConst.postMethod, ApiConst.pairJoinPath, body: body) }
    func deletePairCall() -> ApiCall { call(ApiConst.deleteMethod, ApiConst.pairPath) }

    func getHomeSummaryCall(period: HomeBattlePeriod) throws -> ApiCall {
        getHomeSummaryCall(periodRaw: period.rawValue)
    }

    func getHomeSummaryCall(periodRaw: String) -> ApiCall {
        call(ApiConst.getMethod, ApiConst.homeSummaryPath, query: [URLQueryItem(name: ApiConst.periodQuery, value: periodRaw)])
    }

    func listWeightsCall(period: String) throws -> ApiCall {
        call(ApiConst.getMethod, ApiConst.weightsPath, query: [URLQueryItem(name: ApiConst.periodQuery, value: period)])
    }

    func saveWalkingDistanceCall(recordedDate: String, body: WalkingDistanceInput) throws -> ApiCall {
        try call(ApiConst.putMethod, ApiConst.walkingDistancesPath + "/" + recordedDate, body: body)
    }
    func saveWeightCall(body: WeightInput) throws -> ApiCall { try call(ApiConst.postMethod, ApiConst.weightsPath, body: body) }
    func deleteWeightCall(recordedDate: String) -> ApiCall { call(ApiConst.deleteMethod, ApiConst.weightsPath + "/" + recordedDate) }
    func listWalksCall() -> ApiCall { call(ApiConst.getMethod, ApiConst.walksPath) }
    func createWalkCall(body: WalkInput) throws -> ApiCall { try call(ApiConst.postMethod, ApiConst.walksPath, body: body) }
    func getWalkCall(walkId: String) -> ApiCall { call(ApiConst.getMethod, ApiConst.walksPath + "/" + walkId) }
    func deleteWalkCall(walkId: String) -> ApiCall { call(ApiConst.deleteMethod, ApiConst.walksPath + "/" + walkId) }
    func listSpotsCall() -> ApiCall { call(ApiConst.getMethod, ApiConst.spotsPath) }
    func createSpotCall(body: SpotInput) throws -> ApiCall { try call(ApiConst.postMethod, ApiConst.spotsPath, body: body) }
    func updateSpotCall(spotId: String, body: SpotUpdate) throws -> ApiCall { try call(ApiConst.patchMethod, ApiConst.spotsPath + "/" + spotId, body: body) }
    func deleteSpotCall(spotId: String) -> ApiCall { call(ApiConst.deleteMethod, ApiConst.spotsPath + "/" + spotId) }
    func createPresignedUploadCall(body: PresignedUploadInput) throws -> ApiCall { try call(ApiConst.postMethod, ApiConst.mediaUploadPath, body: body) }
    func listTravelChallengesCall() -> ApiCall { call(ApiConst.getMethod, ApiConst.travelPath) }
    func selectTravelChallengeCall(courseId: String) -> ApiCall {
        call(ApiConst.putMethod, ApiConst.travelPath + "/" + courseId + ApiConst.travelActivateSuffix)
    }

    private func call(_ method: String, _ path: String, query: [URLQueryItem] = [], body: Data? = nil) -> ApiCall {
        ApiCall(method: method, path: path, listQuery: query, body: body)
    }

    private func call<Body: Encodable>(_ method: String, _ path: String, body: Body) throws -> ApiCall {
        ApiCall(method: method, path: path, listQuery: [], body: try encoder.encode(body))
    }

    private func url(for call: ApiCall) throws -> URL {
        let base = env.baseURL
        guard !base.isEmpty else { throw ApiFault.emptyURL }
        guard var parts = URLComponents(string: base + call.path) else { throw ApiFault.badURL }
        if !call.listQuery.isEmpty {
            parts.queryItems = call.listQuery
        }
        guard let url = parts.url else { throw ApiFault.badURL }
        return url
    }

    private func urlRequest(_ call: ApiCall) throws -> URLRequest {
        var request = URLRequest(url: try url(for: call), timeoutInterval: ApiConst.timeoutSec)
        request.httpMethod = call.method
        request.setValue(ApiConst.bearerPrefix + token, forHTTPHeaderField: ApiConst.authHeader)
        if let body = call.body {
            request.httpBody = body
            request.setValue(ApiConst.jsonType, forHTTPHeaderField: ApiConst.contentTypeHeader)
        }
        return request
    }

    private func send<T: Decodable>(_ request: URLRequest, as type: T.Type, status: Int) async throws -> T {
        let (data, response) = try await session.data(for: request)
        try check(response, data: data, status: status)
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw ApiFault.badBody
        }
    }

    private func sendEmpty(_ request: URLRequest, status: Int) async throws {
        let (data, response) = try await session.data(for: request)
        try check(response, data: data, status: status)
    }

    private func check(_ response: URLResponse, data: Data, status: Int) throws {
        guard let http = response as? HTTPURLResponse else { throw ApiFault.badBody }
        if http.statusCode == ApiConst.conflictStatus,
           let error = try? JSONDecoder().decode(PairFitAPI.Error.self, from: data),
           error.code == ApiConst.deletionInProgressCode {
            throw ApiFault.deletionInProgress
        }
        if http.statusCode == ApiConst.conflictStatus,
           let error = try? JSONDecoder().decode(PairFitAPI.Error.self, from: data),
           error.code == ApiConst.weeklyResultClosedCode {
            throw ApiFault.weeklyResultClosed
        }
        if http.statusCode == 400,
           let error = try? JSONDecoder().decode(PairFitAPI.Error.self, from: data) {
            if error.code == ApiConst.appleAuthorizationCodeRequired {
                throw ApiFault.appleAuthorizationCodeRequired
            }
            if error.code == ApiConst.appleAuthorizationCodeInvalid {
                throw ApiFault.appleAuthorizationCodeInvalid
            }
            if error.code == ApiConst.appleSubjectMismatch {
                throw ApiFault.appleSubjectMismatch
            }
        }
        if http.statusCode == ApiConst.unauthorizedStatus,
           let error = try? JSONDecoder().decode(PairFitAPI.Error.self, from: data),
           error.code == ApiConst.accountDeletedCode {
            throw ApiFault.accountDeleted
        }
        guard http.statusCode == status else { throw ApiFault.badStatus(http.statusCode) }
    }
}
