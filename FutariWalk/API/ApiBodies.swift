import Foundation
import PairFitAPI

/// 一覧応答の包み。生成モデルに無い配列の入れ物。
struct WalkListBody: Codable, Equatable {
    var walks: [PairFitAPI.WalkSummary]
}

struct SpotListBody: Codable, Equatable {
    var spots: [Spot]
}

struct TravelListBody: Codable, Equatable {
    var courses: [TravelChallenge]
}

struct PairJoinInput: Codable, Equatable {
    var invite_code: String
}

/// DELETE /v1/account の削除ジョブ。GET /v1/account/deletion は receipt を返さない。
struct AccountDeletionJob: Codable, Equatable {
    var deletion_id: String
    var deletion_receipt: String?
    var status: String
}

/// リクエストの組み立て結果。テストからメソッド・パス・クエリ・ボディを見る。
struct ApiCall: Equatable {
    var method: String
    var path: String
    var listQuery: [URLQueryItem]
    var body: Data?
}
