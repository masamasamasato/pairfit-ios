// このファイルは scripts/generate_swift_models.py が openapi.yaml から自動生成します。直接編集しないでください。
// スキーマ数: 36

import Foundation

public struct AccountDeletionJob: Codable, Sendable, Equatable {
    /// 削除ジョブ ID
    public var deletion_id: String
    /// Cognito 削除後も状態を照会するための receipt。暗号学的に安全な乱数で作り、推測できない値にする。ログに出さない。
    public var deletion_receipt: String
    /// pending は削除処理中、completed は削除完了、failed は再試行が必要。開始前か開始後かは deletion_started で見分ける
    public var status: Status
    /// 削除を始めたあとなら true。開始前の failed は false。開始後の failed は true
    public var deletion_started: Bool

    public init(deletion_id: String, deletion_receipt: String, status: Status, deletion_started: Bool) {
        self.deletion_id = deletion_id
        self.deletion_receipt = deletion_receipt
        self.status = status
        self.deletion_started = deletion_started
    }

    /// pending は削除処理中、completed は削除完了、failed は再試行が必要。開始前か開始後かは deletion_started で見分ける
    public enum Status: String, Codable, Sendable, CaseIterable {
        case pending = "pending"
        case completed = "completed"
        case failed = "failed"
    }
}

public struct AccountDeletionStatus: Codable, Sendable, Equatable {
    /// 削除ジョブ ID
    public var deletion_id: String
    /// pending は削除処理中、completed は削除完了、failed は再試行が必要。開始前か開始後かは deletion_started で見分ける
    public var status: Status
    /// 削除を始めたあとなら true。開始前の failed は false。開始後の failed は true
    public var deletion_started: Bool

    public init(deletion_id: String, status: Status, deletion_started: Bool) {
        self.deletion_id = deletion_id
        self.status = status
        self.deletion_started = deletion_started
    }

    /// pending は削除処理中、completed は削除完了、failed は再試行が必要。開始前か開始後かは deletion_started で見分ける
    public enum Status: String, Codable, Sendable, CaseIterable {
        case pending = "pending"
        case completed = "completed"
        case failed = "failed"
    }
}

public struct Error: Codable, Sendable, Equatable {
    /// エラー種別
    public var code: String
    /// 画面に表示できる日本語のエラーメッセージ
    public var message: String

    public init(code: String, message: String) {
        self.code = code
        self.message = message
    }
}

/// 性別。female 女性 / male 男性 / other その他。イメージカラーの初期値は性別ごとに決まる（女性
public enum Gender: String, Codable, Sendable, CaseIterable {
    case female = "female"
    case male = "male"
    case other = "other"
}

/// イメージカラー（6色）。ホームと旅チャレンジの表示に連動する。
/// - #C25934 テラコッタ（女性の初期値）
/// - #3A668C スレートブルー（男性の初期値）
/// - #3D6E5E セージ（その他の初期値）
/// - #B85572 / #C3882E / #6B5A8E 残りの3色（画面デザインの表示色）
public enum ColorCode: String, Codable, Sendable, CaseIterable {
    case hexC25934 = "#C25934"
    case hex3A668C = "#3A668C"
    case hex3D6E5E = "#3D6E5E"
    case hexB85572 = "#B85572"
    case hexC3882E = "#C3882E"
    case hex6B5A8E = "#6B5A8E"
}

/// 体型ステージ（1〜10）。アバターの見た目に対応する。

public typealias BodyStage = Int

/// ペア状態。none 未連携 / invited 招待コード発行済み・相手待ち / paired 連携済み
public enum PairStatus: String, Codable, Sendable, CaseIterable {
    case none = "none"
    case invited = "invited"
    case paired = "paired"
}

/// コース ID。kanto 関東一周 / japan 日本一周 / world 世界一周
public enum CourseId: String, Codable, Sendable, CaseIterable {
    case kanto = "kanto"
    case japan = "japan"
    case world = "world"
}

/// 本人のプロフィール（Users テーブル）。本人向けなので体重・BMI を含む。
public struct Me: Codable, Sendable, Equatable {
    /// ユーザー ID（Users の PK）
    public var user_id: String
    /// 初回登録が済んでいるか。S-00a 起動画面の遷移先判定に使う。
    public var profile_registered: Bool
    /// ユーザー名
    public var name: String?
    public var gender: Gender?
    /// 身長（cm）
    public var height_cm: Double?
    public var color_code: ColorCode?
    /// 居住エリア（都道府県・州レベル）。S-08 居住エリア選択で地図ピンから登録する。
    public var area: String?
    /// 目標体重（kg）
    public var target_weight_kg: Double?
    /// 現在の体重（kg）。最新の体重記録。
    public var current_weight_kg: Double?
    /// 現在の BMI（身長と現在の体重から計算）
    public var bmi: Double?
    public var body_stage: BodyStage?
    public var pair_status: PairStatus
    /// ペア ID（未連携なら null）
    public var pair_id: String?

    public init(user_id: String, profile_registered: Bool, name: String? = nil, gender: Gender? = nil, height_cm: Double? = nil, color_code: ColorCode? = nil, area: String? = nil, target_weight_kg: Double? = nil, current_weight_kg: Double? = nil, bmi: Double? = nil, body_stage: BodyStage? = nil, pair_status: PairStatus, pair_id: String? = nil) {
        self.user_id = user_id
        self.profile_registered = profile_registered
        self.name = name
        self.gender = gender
        self.height_cm = height_cm
        self.color_code = color_code
        self.area = area
        self.target_weight_kg = target_weight_kg
        self.current_weight_kg = current_weight_kg
        self.bmi = bmi
        self.body_stage = body_stage
        self.pair_status = pair_status
        self.pair_id = pair_id
    }
}

/// プロフィールの登録・更新内容。送った項目だけを更新する。
public struct MeUpdate: Codable, Sendable, Equatable {
    public var name: String?
    public var gender: Gender?
    public var height_cm: Double?
    public var color_code: ColorCode?
    /// 居住エリア（都道府県・州レベル）
    public var area: String?
    /// 現在の体重（kg）。初回登録時に当日の体重記録として保存する。
    public var current_weight_kg: Double?
    /// 目標体重（kg）
    public var target_weight_kg: Double?

    public init(name: String? = nil, gender: Gender? = nil, height_cm: Double? = nil, color_code: ColorCode? = nil, area: String? = nil, current_weight_kg: Double? = nil, target_weight_kg: Double? = nil) {
        self.name = name
        self.gender = gender
        self.height_cm = height_cm
        self.color_code = color_code
        self.area = area
        self.current_weight_kg = current_weight_kg
        self.target_weight_kg = target_weight_kg
    }
}

public struct ResetResult: Codable, Sendable, Equatable {
    public var reset: Bool
    /// 削除した体重記録の件数
    public var deleted_weight_logs: Int?
    /// 削除した散歩記録の件数
    public var deleted_walk_sessions: Int?
    /// 旅チャレンジの進捗を 0 に戻したか
    public var travel_challenges_reset: Bool?
    public var reset_at: String?

    public init(reset: Bool, deleted_weight_logs: Int? = nil, deleted_walk_sessions: Int? = nil, travel_challenges_reset: Bool? = nil, reset_at: String? = nil) {
        self.reset = reset
        self.deleted_weight_logs = deleted_weight_logs
        self.deleted_walk_sessions = deleted_walk_sessions
        self.travel_challenges_reset = travel_challenges_reset
        self.reset_at = reset_at
    }
}

/// パートナーのプロフィール。生体重・BMI は含めない。
public struct PartnerProfile: Codable, Sendable, Equatable {
    public var user_id: String
    public var name: String
    public var gender: Gender?
    public var color_code: ColorCode?
    /// 居住エリア（都道府県・州レベル）
    public var area: String?
    public var body_stage: BodyStage

    public init(user_id: String, name: String, gender: Gender? = nil, color_code: ColorCode? = nil, area: String? = nil, body_stage: BodyStage) {
        self.user_id = user_id
        self.name = name
        self.gender = gender
        self.color_code = color_code
        self.area = area
        self.body_stage = body_stage
    }
}

/// ペア情報（Pairs テーブル）
public struct Pair: Codable, Sendable, Equatable {
    public var pair_status: PairStatus
    public var pair_id: String?
    public var created_at: String?
    public var partner: PartnerProfile?

    public init(pair_status: PairStatus, pair_id: String? = nil, created_at: String? = nil, partner: PartnerProfile? = nil) {
        self.pair_status = pair_status
        self.pair_id = pair_id
        self.created_at = created_at
        self.partner = partner
    }
}

public struct PairInvite: Codable, Sendable, Equatable {
    /// 招待コード
    public var invite_code: String
    public var pair_id: String
    /// 招待コードの有効期限
    public var expires_at: String?

    public init(invite_code: String, pair_id: String, expires_at: String? = nil) {
        self.invite_code = invite_code
        self.pair_id = pair_id
        self.expires_at = expires_at
    }
}

/// ホーム画面の1人分の比較情報。生体重・BMI は含めない。
public struct HomeMember: Codable, Sendable, Equatable {
    public var user_id: String
    public var name: String?
    public var gender: Gender?
    public var color_code: ColorCode?
    public var body_stage: BodyStage
    /// 期間開始時点からの体重変化（kg）。減少はマイナス。期間内に記録がなければ null。
    public var weight_change_kg: Double?
    /// 期間内の実測散歩距離の合計（km）
    public var distance_km: Double

    public init(user_id: String, name: String? = nil, gender: Gender? = nil, color_code: ColorCode? = nil, body_stage: BodyStage, weight_change_kg: Double? = nil, distance_km: Double) {
        self.user_id = user_id
        self.name = name
        self.gender = gender
        self.color_code = color_code
        self.body_stage = body_stage
        self.weight_change_kg = weight_change_kg
        self.distance_km = distance_km
    }
}

/// リードしている側
public enum Leader: String, Codable, Sendable, CaseIterable {
    case me = "me"
    case partner = "partner"
    case tie = "tie"
}

/// 先週の勝敗。me と partner は勝者、tie は同距離、none は勝敗なし。week、month、start では null。last_week で確定の前も null とし、未確定を表す。
public enum HomeWeeklyResult: String, Codable, Sendable, CaseIterable {
    case me = "me"
    case partner = "partner"
    case tie = "tie"
    case none = "none"
}

/// S-01 ホーム画面の集計。生体重・BMI は含めない。
public struct HomeSummary: Codable, Sendable, Equatable {
    public var period: Period
    public var period_start_date: String?
    public var period_end_date: String?
    public var me: HomeMember
    /// 未連携なら null
    public var partner: HomeMember?
    public var lead: Lead
    /// last_week の勝敗。勝敗なしは none。tie は同距離。week、month、start では null。last_week で確定の前も null。
    public var weekly_result: HomeWeeklyResult?
    /// 体重変化の2本折れ線グラフ用データ（期間開始時点からの差分）
    public var weight_series: [WeightSeriesItem]
    /// 距離の2本折れ線グラフ用データ（期間開始からの累計距離）
    public var distance_series: [DistanceSeriesItem]
    /// ホームのミニマップに表示中の旅チャレンジ概要
    public var travel_challenge: TravelChallenge?

    public init(period: Period, period_start_date: String? = nil, period_end_date: String? = nil, me: HomeMember, partner: HomeMember? = nil, lead: Lead, weekly_result: HomeWeeklyResult? = nil, weight_series: [WeightSeriesItem], distance_series: [DistanceSeriesItem], travel_challenge: TravelChallenge? = nil) {
        self.period = period
        self.period_start_date = period_start_date
        self.period_end_date = period_end_date
        self.me = me
        self.partner = partner
        self.lead = lead
        self.weekly_result = weekly_result
        self.weight_series = weight_series
        self.distance_series = distance_series
        self.travel_challenge = travel_challenge
    }

    public enum Period: String, Codable, Sendable, CaseIterable {
        case week = "week"
        case month = "month"
        case start = "start"
        case lastWeek = "last_week"
    }

    public struct Lead: Codable, Sendable, Equatable {
        /// 体重変化のリード差（より減った方がリード）
        public var weight: Weight?
        /// 距離のリード差（より歩いた方がリード）
        public var distance: Distance?

        public init(weight: Weight? = nil, distance: Distance? = nil) {
            self.weight = weight
            self.distance = distance
        }

        /// 体重変化のリード差（より減った方がリード）
        public struct Weight: Codable, Sendable, Equatable {
            public var leader: Leader?
            public var diff_kg: Double?

            public init(leader: Leader? = nil, diff_kg: Double? = nil) {
                self.leader = leader
                self.diff_kg = diff_kg
            }
        }

        /// 距離のリード差（より歩いた方がリード）
        public struct Distance: Codable, Sendable, Equatable {
            /// 距離のリード。last_week で weekly_result が none、null、tie のときは null。
            public var leader: Leader?
            public var diff_km: Double?

            public init(leader: Leader? = nil, diff_km: Double? = nil) {
                self.leader = leader
                self.diff_km = diff_km
            }

            /// 距離のリード。last_week で weekly_result が none、null、tie のときは null。
            public enum Leader: String, Codable, Sendable, CaseIterable {
                case me = "me"
                case partner = "partner"
                case tie = "tie"
            }
        }
    }

    public struct WeightSeriesItem: Codable, Sendable, Equatable {
        public var date: String?
        public var me_change_kg: Double?
        public var partner_change_kg: Double?

        public init(date: String? = nil, me_change_kg: Double? = nil, partner_change_kg: Double? = nil) {
            self.date = date
            self.me_change_kg = me_change_kg
            self.partner_change_kg = partner_change_kg
        }
    }

    public struct DistanceSeriesItem: Codable, Sendable, Equatable {
        public var date: String?
        public var me_distance_km: Double?
        public var partner_distance_km: Double?

        public init(date: String? = nil, me_distance_km: Double? = nil, partner_distance_km: Double? = nil) {
            self.date = date
            self.me_distance_km = me_distance_km
            self.partner_distance_km = partner_distance_km
        }
    }

    /// ホームのミニマップに表示中の旅チャレンジ概要
    public struct TravelChallenge: Codable, Sendable, Equatable {
        public var course_id: CourseId?
        public var course_name: String?
        public var displayed: Bool?
        public var total_distance_km: Double?
        public var me_total_distance_km: Double?
        public var partner_total_distance_km: Double?
        public var distance_diff_km: Double?
        public var next_checkpoint: NextCheckpoint?

        public init(course_id: CourseId? = nil, course_name: String? = nil, displayed: Bool? = nil, total_distance_km: Double? = nil, me_total_distance_km: Double? = nil, partner_total_distance_km: Double? = nil, distance_diff_km: Double? = nil, next_checkpoint: NextCheckpoint? = nil) {
            self.course_id = course_id
            self.course_name = course_name
            self.displayed = displayed
            self.total_distance_km = total_distance_km
            self.me_total_distance_km = me_total_distance_km
            self.partner_total_distance_km = partner_total_distance_km
            self.distance_diff_km = distance_diff_km
            self.next_checkpoint = next_checkpoint
        }
    }
}

/// 日次の体重記録（WeightLogs テーブル）
public struct WeightLog: Codable, Sendable, Equatable {
    public var recorded_date: String
    public var weight_kg: Double
    public var updated_at: String?

    public init(recorded_date: String, weight_kg: Double, updated_at: String? = nil) {
        self.recorded_date = recorded_date
        self.weight_kg = weight_kg
        self.updated_at = updated_at
    }
}

public struct WalkingDistanceInput: Codable, Sendable, Equatable {
    /// その日の歩行距離（km）。0.1km 単位。
    public var distance_km: Double
    /// healthkit はヘルスケアの自動取り込み。
    public var source: Source

    public init(distance_km: Double, source: Source) {
        self.distance_km = distance_km
        self.source = source
    }

    /// healthkit はヘルスケアの自動取り込み。
    public enum Source: String, Codable, Sendable, CaseIterable {
        case healthkit = "healthkit"
    }
}

public struct WalkingDistance: Codable, Sendable, Equatable {
    public var recorded_date: String
    public var distance_km: Double
    public var source: Source
    public var updated_at: String

    public init(recorded_date: String, distance_km: Double, source: Source, updated_at: String) {
        self.recorded_date = recorded_date
        self.distance_km = distance_km
        self.source = source
        self.updated_at = updated_at
    }

    public enum Source: String, Codable, Sendable, CaseIterable {
        case healthkit = "healthkit"
    }
}

public struct WeightInput: Codable, Sendable, Equatable {
    public var recorded_date: String
    /// 体重（kg）。±0.1kg 単位。
    public var weight_kg: Double

    public init(recorded_date: String, weight_kg: Double) {
        self.recorded_date = recorded_date
        self.weight_kg = weight_kg
    }
}

public struct WeightHistory: Codable, Sendable, Equatable {
    public var period: Period
    public var latest_weight_kg: Double?
    /// 期間内の体重変化（kg）
    public var change_kg: Double?
    /// 目標体重（kg）。グラフの目標ラインに使う。
    public var target_weight_kg: Double?
    /// 新しい順の体重記録
    public var records: [WeightLog]

    public init(period: Period, latest_weight_kg: Double? = nil, change_kg: Double? = nil, target_weight_kg: Double? = nil, records: [WeightLog]) {
        self.period = period
        self.latest_weight_kg = latest_weight_kg
        self.change_kg = change_kg
        self.target_weight_kg = target_weight_kg
        self.records = records
    }

    public enum Period: String, Codable, Sendable, CaseIterable {
        case week = "week"
        case month = "month"
        case start = "start"
    }
}

/// GPS ルート（GeoJSON LineString）。座標は [経度, 緯度] の順。
public struct GeoJsonLineString: Codable, Sendable, Equatable {
    public var type: TypeValue
    public var coordinates: [[Double]]

    public init(type: TypeValue, coordinates: [[Double]]) {
        self.type = type
        self.coordinates = coordinates
    }

    public enum TypeValue: String, Codable, Sendable, CaseIterable {
        case lineString = "LineString"
    }
}

/// 過去の散歩一覧の1件
public struct WalkSummary: Codable, Sendable, Equatable {
    public var walk_id: String
    /// コース名（例：皇居外苑〜丸の内）
    public var title: String?
    public var started_at: String
    public var ended_at: String?
    /// 実測距離（m）
    public var distance_m: Int
    /// 所要時間（秒）
    public var duration_sec: Int
    public var spot_count: Int?
    /// サムネイル写真の CloudFront 署名付き URL
    public var thumbnail_url: String?

    public init(walk_id: String, title: String? = nil, started_at: String, ended_at: String? = nil, distance_m: Int, duration_sec: Int, spot_count: Int? = nil, thumbnail_url: String? = nil) {
        self.walk_id = walk_id
        self.title = title
        self.started_at = started_at
        self.ended_at = ended_at
        self.distance_m = distance_m
        self.duration_sec = duration_sec
        self.spot_count = spot_count
        self.thumbnail_url = thumbnail_url
    }
}

public struct WalkInput: Codable, Sendable, Equatable {
    public var title: String?
    public var started_at: String
    public var ended_at: String
    /// CoreLocation で実測した距離（m）
    public var distance_m: Int
    public var duration_sec: Int
    public var route_geojson: GeoJsonLineString
    /// 散歩中に登録したスポット ID
    public var spot_ids: [String]?

    public init(title: String? = nil, started_at: String, ended_at: String, distance_m: Int, duration_sec: Int, route_geojson: GeoJsonLineString, spot_ids: [String]? = nil) {
        self.title = title
        self.started_at = started_at
        self.ended_at = ended_at
        self.distance_m = distance_m
        self.duration_sec = duration_sec
        self.route_geojson = route_geojson
        self.spot_ids = spot_ids
    }
}

/// 散歩詳細（WalkSessions テーブル）
public struct WalkDetail: Codable, Sendable, Equatable {
    public var walk_id: String
    public var title: String?
    public var started_at: String
    public var ended_at: String?
    public var distance_m: Int
    public var duration_sec: Int
    /// 平均ペース（1km あたりの秒数）
    public var average_pace_sec_per_km: Int?
    public var spot_count: Int?
    public var route_geojson: GeoJsonLineString
    public var spots: [Spot]?

    public init(walk_id: String, title: String? = nil, started_at: String, ended_at: String? = nil, distance_m: Int, duration_sec: Int, average_pace_sec_per_km: Int? = nil, spot_count: Int? = nil, route_geojson: GeoJsonLineString, spots: [Spot]? = nil) {
        self.walk_id = walk_id
        self.title = title
        self.started_at = started_at
        self.ended_at = ended_at
        self.distance_m = distance_m
        self.duration_sec = duration_sec
        self.average_pace_sec_per_km = average_pace_sec_per_km
        self.spot_count = spot_count
        self.route_geojson = route_geojson
        self.spots = spots
    }
}

public struct Media: Codable, Sendable, Equatable {
    /// S3 オブジェクトキー（Spots テーブルの photo_s3_keys）。アップロードする利用者の Cognito sub を含む。
    public var s3_key: String
    public var media_type: MediaType
    /// CloudFront 署名付き URL（閲覧用）
    public var url: String

    public init(s3_key: String, media_type: MediaType, url: String) {
        self.s3_key = s3_key
        self.media_type = media_type
        self.url = url
    }

    public enum MediaType: String, Codable, Sendable, CaseIterable {
        case photo = "photo"
        case video = "video"
    }
}

/// スポット（Spots テーブル）
public struct Spot: Codable, Sendable, Equatable {
    public var spot_id: String
    public var name: String
    /// 緯度
    public var lat: Double
    /// 経度
    public var lng: Double
    public var memo: String?
    /// 登録したユーザー ID（Spots の user_id）
    public var created_by_user_id: String?
    /// 登録したときの散歩 ID
    public var walk_id: String?
    public var created_at: String?
    public var media: [Media]?

    public init(spot_id: String, name: String, lat: Double, lng: Double, memo: String? = nil, created_by_user_id: String? = nil, walk_id: String? = nil, created_at: String? = nil, media: [Media]? = nil) {
        self.spot_id = spot_id
        self.name = name
        self.lat = lat
        self.lng = lng
        self.memo = memo
        self.created_by_user_id = created_by_user_id
        self.walk_id = walk_id
        self.created_at = created_at
        self.media = media
    }
}

public struct SpotInput: Codable, Sendable, Equatable {
    public var name: String
    public var lat: Double
    public var lng: Double
    public var memo: String?
    public var walk_id: String?
    public var photo_s3_keys: [String]?

    public init(name: String, lat: Double, lng: Double, memo: String? = nil, walk_id: String? = nil, photo_s3_keys: [String]? = nil) {
        self.name = name
        self.lat = lat
        self.lng = lng
        self.memo = memo
        self.walk_id = walk_id
        self.photo_s3_keys = photo_s3_keys
    }
}

public struct SpotUpdate: Codable, Sendable, Equatable {
    public var name: String?
    public var memo: String?
    /// 更新後の写真・動画の S3 キー一覧（この配列で置き換える）
    public var photo_s3_keys: [String]?

    public init(name: String? = nil, memo: String? = nil, photo_s3_keys: [String]? = nil) {
        self.name = name
        self.memo = memo
        self.photo_s3_keys = photo_s3_keys
    }
}

public struct PresignedUploadInput: Codable, Sendable, Equatable {
    public var media_type: MediaType
    public var content_type: ContentType
    /// 既存スポットへ追加する場合のスポット ID。新規スポットなら省略する。
    public var spot_id: String?

    public init(media_type: MediaType, content_type: ContentType, spot_id: String? = nil) {
        self.media_type = media_type
        self.content_type = content_type
        self.spot_id = spot_id
    }

    public enum MediaType: String, Codable, Sendable, CaseIterable {
        case photo = "photo"
        case video = "video"
    }

    public enum ContentType: String, Codable, Sendable, CaseIterable {
        case imageJpeg = "image/jpeg"
        case imagePng = "image/png"
        case imageHeic = "image/heic"
        case videoMp4 = "video/mp4"
        case videoQuicktime = "video/quicktime"
    }
}

public struct PresignedUpload: Codable, Sendable, Equatable {
    /// S3 署名付き PUT URL
    public var upload_url: String
    public var method: Method
    /// アップロード時に付けるヘッダ
    public var headers: [String: String]?
    /// アップロードする利用者の Cognito sub を含む写真キー
    public var s3_key: String
    /// URL の有効期間（秒）。常に 900 を返す。
    public var expires_in_sec: Int

    public init(upload_url: String, method: Method, headers: [String: String]? = nil, s3_key: String, expires_in_sec: Int) {
        self.upload_url = upload_url
        self.method = method
        self.headers = headers
        self.s3_key = s3_key
        self.expires_in_sec = expires_in_sec
    }

    public enum Method: String, Codable, Sendable, CaseIterable {
        case pUT = "PUT"
    }
}

public struct NextCheckpoint: Codable, Sendable, Equatable {
    public var name: String?
    /// 次のチェックポイントまでの残り距離（km）。自分の累計距離を基準にする。
    public var remaining_km: Double?

    public init(name: String? = nil, remaining_km: Double? = nil) {
        self.name = name
        self.remaining_km = remaining_km
    }
}

/// 1人分の旅の進捗
public struct TravelProgress: Codable, Sendable, Equatable {
    public var user_id: String?
    public var color_code: ColorCode?
    /// 累計の実測散歩距離（km）
    public var total_distance_km: Double?
    /// コース全体に対する進捗率（0〜1）
    public var progress_rate: Double?
    /// 実道路ルート上の現在地
    public var current_position: CurrentPosition?

    public init(user_id: String? = nil, color_code: ColorCode? = nil, total_distance_km: Double? = nil, progress_rate: Double? = nil, current_position: CurrentPosition? = nil) {
        self.user_id = user_id
        self.color_code = color_code
        self.total_distance_km = total_distance_km
        self.progress_rate = progress_rate
        self.current_position = current_position
    }

    /// 実道路ルート上の現在地
    public struct CurrentPosition: Codable, Sendable, Equatable {
        public var lat: Double?
        public var lng: Double?

        public init(lat: Double? = nil, lng: Double? = nil) {
            self.lat = lat
            self.lng = lng
        }
    }
}

/// 旅チャレンジの1コース（TravelChallenges テーブル）
public struct TravelChallenge: Codable, Sendable, Equatable {
    public var course_id: CourseId
    public var course_name: String
    /// 挑戦ステータス
    public var status: Status
    /// ホームのミニマップに表示中のコースか
    public var displayed: Bool
    public var started_at: String?
    /// コースの実道路ルート全長（km）
    public var total_distance_km: Double?
    public var me: TravelProgress?
    public var partner: TravelProgress?
    /// ふたりの累計距離の差（km）
    public var distance_diff_km: Double?
    public var next_checkpoint: NextCheckpoint?
    public var checkpoints: [CheckpointsItem]?

    public init(course_id: CourseId, course_name: String, status: Status, displayed: Bool, started_at: String? = nil, total_distance_km: Double? = nil, me: TravelProgress? = nil, partner: TravelProgress? = nil, distance_diff_km: Double? = nil, next_checkpoint: NextCheckpoint? = nil, checkpoints: [CheckpointsItem]? = nil) {
        self.course_id = course_id
        self.course_name = course_name
        self.status = status
        self.displayed = displayed
        self.started_at = started_at
        self.total_distance_km = total_distance_km
        self.me = me
        self.partner = partner
        self.distance_diff_km = distance_diff_km
        self.next_checkpoint = next_checkpoint
        self.checkpoints = checkpoints
    }

    /// 挑戦ステータス
    public enum Status: String, Codable, Sendable, CaseIterable {
        case notStarted = "not_started"
        case inProgress = "in_progress"
        case completed = "completed"
    }

    public struct CheckpointsItem: Codable, Sendable, Equatable {
        public var name: String?
        /// スタートからの距離（km）
        public var distance_km: Double?
        public var passed_by_me: Bool?
        public var passed_by_partner: Bool?

        public init(name: String? = nil, distance_km: Double? = nil, passed_by_me: Bool? = nil, passed_by_partner: Bool? = nil) {
            self.name = name
            self.distance_km = distance_km
            self.passed_by_me = passed_by_me
            self.passed_by_partner = passed_by_partner
        }
    }
}
