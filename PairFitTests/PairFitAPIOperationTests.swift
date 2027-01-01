import XCTest
@testable import PairFit
import PairFitAPI

final class PairFitAPIOperationTests: XCTestCase {
    private let client = PairFitClient(env: .localMock, token: ApiConst.dummyToken)

    func testケース11_プロフィールのexampleJSONをデコードしたとき名前と現在体重が取れることを確認する() throws {
        let inputData11 = Self.json11
        let me = try JSONDecoder().decode(Me.self, from: Data(inputData11.utf8))
        XCTAssertEqual(me.name, "まさと")
        XCTAssertEqual(me.current_weight_kg, 77.3)
        XCTAssertTrue(me.profile_registered)
    }

    func testケース12_プロフィール取得のリクエストを組み立てたときGETとパスが合うことを確認する() throws {
        let inputData12 = try client.getMeRequest()
        XCTAssertEqual(inputData12.httpMethod, "GET")
        XCTAssertEqual(inputData12.url?.path, "/v1/me")
        XCTAssertNil(inputData12.httpBody)
    }

    func testケース13_プロフィール更新のexampleJSONをデコードしたとき登録済みになることを確認する() throws {
        let inputData13 = Self.json13
        let me = try JSONDecoder().decode(Me.self, from: Data(inputData13.utf8))
        XCTAssertEqual(me.user_id, "usr_01J8ZK3M9Q")
        XCTAssertTrue(me.profile_registered)
    }

    func testケース14_プロフィール更新のリクエストを組み立てたときPUTとボディが合うことを確認する() throws {
        let inputData14 = MeUpdate(name: "まさと", gender: .male, height_cm: 165, color_code: .hex3A668C, area: "東京都", current_weight_kg: 77.3, target_weight_kg: 58.0)
        let request = try client.updateMeRequest(body: inputData14)
        XCTAssertEqual(request.httpMethod, "PUT")
        XCTAssertEqual(request.url?.path, "/v1/me")
        let body = try JSONDecoder().decode(MeUpdate.self, from: request.httpBody ?? Data())
        XCTAssertEqual(body.name, inputData14.name)
        XCTAssertEqual(body.current_weight_kg, 77.3)
    }

    func testケース15_記録リセットのexampleJSONをデコードしたときリセット済みになることを確認する() throws {
        let inputData15 = Self.json15
        let result = try JSONDecoder().decode(ResetResult.self, from: Data(inputData15.utf8))
        XCTAssertTrue(result.reset)
        XCTAssertEqual(result.deleted_weight_logs, 42)
    }

    func testケース16_記録リセットのリクエストを組み立てたときDELETEとパスが合うことを確認する() throws {
        let inputData16 = try client.resetMyDataRequest()
        XCTAssertEqual(inputData16.httpMethod, "DELETE")
        XCTAssertEqual(inputData16.url?.path, "/v1/me/data")
    }

    func testケース17_ペア情報のexampleJSONをデコードしたときパートナー名とステージだけが取れることを確認する() throws {
        let inputData17 = Self.json17
        let pair = try JSONDecoder().decode(Pair.self, from: Data(inputData17.utf8))
        XCTAssertEqual(pair.partner?.name, "パートナー")
        XCTAssertEqual(pair.partner?.body_stage, 7)
        XCTAssertFalse(inputData17.contains("\"weight_kg\""))
        XCTAssertFalse(inputData17.contains("\"bmi\""))
    }

    func testケース18_ペア情報取得のリクエストを組み立てたときGETとパスが合うことを確認する() throws {
        let inputData18 = try client.getPairRequest()
        XCTAssertEqual(inputData18.httpMethod, "GET")
        XCTAssertEqual(inputData18.url?.path, "/v1/pair")
    }

    func testケース19_招待コード発行のexampleJSONをデコードしたときコードが取れることを確認する() throws {
        let inputData19 = Self.json19
        let invite = try JSONDecoder().decode(PairInvite.self, from: Data(inputData19.utf8))
        XCTAssertEqual(invite.invite_code, "PF-7K2M9Q")
    }

    func testケース20_招待コード発行のリクエストを組み立てたときPOSTとパスが合うことを確認する() throws {
        let inputData20 = try client.createPairInviteRequest()
        XCTAssertEqual(inputData20.httpMethod, "POST")
        XCTAssertEqual(inputData20.url?.path, "/v1/pair/invite")
    }

    func testケース21_ペア連携のexampleJSONをデコードしたとき連携済みになることを確認する() throws {
        let inputData21 = Self.json21
        let pair = try JSONDecoder().decode(Pair.self, from: Data(inputData21.utf8))
        XCTAssertEqual(pair.pair_status, .paired)
        XCTAssertEqual(pair.partner?.name, "パートナー")
    }

    func testケース22_ペア連携のリクエストを組み立てたときPOSTと招待コードが合うことを確認する() throws {
        let inputData22 = PairJoinInput(invite_code: "PF-7K2M9Q")
        let request = try client.joinPairRequest(body: inputData22)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/v1/pair/join")
        let body = try JSONDecoder().decode(PairJoinInput.self, from: request.httpBody ?? Data())
        XCTAssertEqual(body.invite_code, inputData22.invite_code)
    }

    func testケース23_ペア解除のexampleJSONをデコードしたとき未連携になることを確認する() throws {
        let inputData23 = Self.json23
        let pair = try JSONDecoder().decode(Pair.self, from: Data(inputData23.utf8))
        XCTAssertEqual(pair.pair_status, .none)
    }

    func testケース24_ペア解除のリクエストを組み立てたときDELETEとパスが合うことを確認する() throws {
        let inputData24 = try client.deletePairRequest()
        XCTAssertEqual(inputData24.httpMethod, "DELETE")
        XCTAssertEqual(inputData24.url?.path, "/v1/pair")
    }

    func testケース25_体重一覧のexampleJSONをデコードしたとき最新体重と件数が取れることを確認する() throws {
        let inputData25 = Self.json25
        let history = try JSONDecoder().decode(WeightHistory.self, from: Data(inputData25.utf8))
        XCTAssertEqual(history.latest_weight_kg, 77.3)
        XCTAssertEqual(history.records.count, 5)
        XCTAssertEqual(history.records.first?.recorded_date, "2026-12-27")
    }

    func testケース26_体重一覧のリクエストを組み立てたときGETとperiodが付くことを確認する() throws {
        let inputData26 = "month"
        let request = try client.listWeightsRequest(period: inputData26)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/v1/weights")
        XCTAssertEqual(request.url?.query, "period=\(inputData26)")
    }

    func testケース27_体重保存のexampleJSONをデコードしたとき記録日と体重が取れることを確認する() throws {
        let inputData27 = Self.json27
        let log = try JSONDecoder().decode(PairFitAPI.WeightLog.self, from: Data(inputData27.utf8))
        XCTAssertEqual(log.recorded_date, "2026-12-27")
        XCTAssertEqual(log.weight_kg, 77.3)
    }

    func testケース28_体重保存のリクエストを組み立てたときPOSTとボディが合うことを確認する() throws {
        let inputData28 = WeightInput(recorded_date: "2026-12-27", weight_kg: 77.3)
        let request = try client.saveWeightRequest(body: inputData28)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/v1/weights")
        let body = try JSONDecoder().decode(WeightInput.self, from: request.httpBody ?? Data())
        XCTAssertEqual(body, inputData28)
    }

    func testケース29_体重削除のリクエストを組み立てたときDELETEと記録日がパスに入ることを確認する() throws {
        let inputData29 = "2026-12-27"
        let request = try client.deleteWeightRequest(recordedDate: inputData29)
        XCTAssertEqual(request.httpMethod, "DELETE")
        XCTAssertEqual(request.url?.path, "/v1/weights/\(inputData29)")
    }

    func testケース30_散歩一覧のexampleJSONをデコードしたとき先頭のコース名と距離が取れることを確認する() throws {
        let inputData30 = Self.json30
        let list = try JSONDecoder().decode(WalkListBody.self, from: Data(inputData30.utf8))
        XCTAssertEqual(list.walks.count, 3)
        XCTAssertEqual(list.walks.first?.title, "皇居外苑〜丸の内")
        XCTAssertEqual(list.walks.first?.distance_m, 2460)
    }

    func testケース31_散歩一覧のリクエストを組み立てたときGETとパスが合うことを確認する() throws {
        let inputData31 = try client.listWalksRequest()
        XCTAssertEqual(inputData31.httpMethod, "GET")
        XCTAssertEqual(inputData31.url?.path, "/v1/walks")
    }

    func testケース32_散歩登録のexampleJSONをデコードしたときルート座標が取れることを確認する() throws {
        let inputData32 = Self.json32
        let detail = try JSONDecoder().decode(WalkDetail.self, from: Data(inputData32.utf8))
        XCTAssertEqual(detail.walk_id, "walk_01J8ZM1A2B")
        XCTAssertEqual(detail.route_geojson.coordinates.count, 4)
    }

    func testケース33_散歩登録のリクエストを組み立てたときPOSTとボディが合うことを確認する() throws {
        let inputData33 = WalkInput(title: "丸の内の散歩", started_at: "2026-12-27T06:40:00+09:00", ended_at: "2026-12-27T07:03:00+09:00", distance_m: 1890, duration_sec: 1380, route_geojson: GeoJsonLineString(type: .lineString, coordinates: [[139.7671, 35.6812], [139.7655, 35.6798], [139.7632, 35.6781], [139.7618, 35.6765]]), spot_ids: ["spot_01J8ZM2C3D"])
        let request = try client.createWalkRequest(body: inputData33)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/v1/walks")
        let body = try JSONDecoder().decode(WalkInput.self, from: request.httpBody ?? Data())
        XCTAssertEqual(body.distance_m, inputData33.distance_m)
        XCTAssertEqual(body.route_geojson.coordinates.count, 4)
    }

    func testケース34_散歩詳細のexampleJSONをデコードしたときスポット名が取れることを確認する() throws {
        let inputData34 = Self.json34
        let detail = try JSONDecoder().decode(WalkDetail.self, from: Data(inputData34.utf8))
        XCTAssertEqual(detail.title, "丸の内の散歩")
        XCTAssertEqual(detail.spots?.first?.name, "川沿いのベンチ")
    }

    func testケース35_散歩詳細のリクエストを組み立てたときGETと散歩IDがパスに入ることを確認する() throws {
        let inputData35 = "walk_01J8ZM1A2B"
        let request = try client.getWalkRequest(walkId: inputData35)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/v1/walks/\(inputData35)")
    }

    func testケース36_散歩削除のリクエストを組み立てたときDELETEと散歩IDがパスに入ることを確認する() throws {
        let inputData36 = "walk_01J8ZM1A2B"
        let request = try client.deleteWalkRequest(walkId: inputData36)
        XCTAssertEqual(request.httpMethod, "DELETE")
        XCTAssertEqual(request.url?.path, "/v1/walks/\(inputData36)")
    }

    func testケース37_スポット一覧のexampleJSONをデコードしたとき件数と先頭の名前が取れることを確認する() throws {
        let inputData37 = Self.json37
        let list = try JSONDecoder().decode(SpotListBody.self, from: Data(inputData37.utf8))
        XCTAssertEqual(list.spots.count, 2)
        XCTAssertEqual(list.spots.first?.name, "川沿いのベンチ")
    }

    func testケース38_スポット一覧のリクエストを組み立てたときGETとパスが合うことを確認する() throws {
        let inputData38 = try client.listSpotsRequest()
        XCTAssertEqual(inputData38.httpMethod, "GET")
        XCTAssertEqual(inputData38.url?.path, "/v1/spots")
    }

    func testケース39_スポット登録のexampleJSONをデコードしたとき座標が取れることを確認する() throws {
        let inputData39 = Self.json39
        let spot = try JSONDecoder().decode(Spot.self, from: Data(inputData39.utf8))
        XCTAssertEqual(spot.spot_id, "spot_01J8ZM2C3D")
        XCTAssertEqual(spot.lat, 35.6798)
    }

    func testケース40_スポット登録のリクエストを組み立てたときPOSTとボディが合うことを確認する() throws {
        let inputData40 = SpotInput(name: "川沿いのベンチ", lat: 35.6798, lng: 139.7655, memo: "夕焼けがきれいに見えた川沿いのベンチ。今度コーヒー持ってまた来たい。", walk_id: "walk_01J8ZM1A2B", photo_s3_keys: ["spots/pair_01J8ZK5T2A/spot_01J8ZM2C3D/photo_01.jpg"])
        let request = try client.createSpotRequest(body: inputData40)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/v1/spots")
        let body = try JSONDecoder().decode(SpotInput.self, from: request.httpBody ?? Data())
        XCTAssertEqual(body.name, inputData40.name)
    }

    func testケース41_スポット更新のexampleJSONをデコードしたとき写真が2件になることを確認する() throws {
        let inputData41 = Self.json41
        let spot = try JSONDecoder().decode(Spot.self, from: Data(inputData41.utf8))
        XCTAssertEqual(spot.media?.count, 2)
    }

    func testケース42_スポット更新のリクエストを組み立てたときPATCHとスポットIDが合うことを確認する() throws {
        let inputData42 = SpotUpdate(name: "川沿いのベンチ", memo: "夕焼けがきれいに見えた川沿いのベンチ。今度コーヒー持ってまた来たい。", photo_s3_keys: ["spots/pair_01J8ZK5T2A/spot_01J8ZM2C3D/photo_01.jpg", "spots/pair_01J8ZK5T2A/spot_01J8ZM2C3D/photo_02.jpg"])
        let request = try client.updateSpotRequest(spotId: "spot_01J8ZM2C3D", body: inputData42)
        XCTAssertEqual(request.httpMethod, "PATCH")
        XCTAssertEqual(request.url?.path, "/v1/spots/spot_01J8ZM2C3D")
        let body = try JSONDecoder().decode(SpotUpdate.self, from: request.httpBody ?? Data())
        XCTAssertEqual(body.photo_s3_keys, inputData42.photo_s3_keys)
    }

    func testケース43_スポット削除のリクエストを組み立てたときDELETEとスポットIDがパスに入ることを確認する() throws {
        let inputData43 = "spot_01J8ZM2C3D"
        let request = try client.deleteSpotRequest(spotId: inputData43)
        XCTAssertEqual(request.httpMethod, "DELETE")
        XCTAssertEqual(request.url?.path, "/v1/spots/\(inputData43)")
    }

    func testケース44_署名付きURLのexampleJSONをデコードしたときアップロード先が取れることを確認する() throws {
        let inputData44 = Self.json44
        let upload = try JSONDecoder().decode(PresignedUpload.self, from: Data(inputData44.utf8))
        XCTAssertEqual(upload.method, .pUT)
        XCTAssertEqual(upload.expires_in_sec, 900)
        XCTAssertFalse(upload.upload_url.isEmpty)
    }

    func testケース45_署名付きURL発行のリクエストを組み立てたときPOSTとボディが合うことを確認する() throws {
        let inputData45 = PresignedUploadInput(media_type: .photo, content_type: .imageJpeg, spot_id: "spot_01J8ZM2C3D")
        let request = try client.createPresignedUploadRequest(body: inputData45)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/v1/media/presigned-upload")
        let body = try JSONDecoder().decode(PresignedUploadInput.self, from: request.httpBody ?? Data())
        XCTAssertEqual(body.spot_id, inputData45.spot_id)
    }

    func testケース46_旅チャレンジ一覧のexampleJSONをデコードしたとき表示中コースと距離が取れることを確認する() throws {
        let inputData46 = Self.json46
        let list = try JSONDecoder().decode(TravelListBody.self, from: Data(inputData46.utf8))
        XCTAssertEqual(list.courses.first?.course_id, .kanto)
        XCTAssertEqual(list.courses.first?.displayed, true)
        XCTAssertEqual(list.courses.first?.me?.total_distance_km, 18.4)
    }

    func testケース47_旅チャレンジ一覧のリクエストを組み立てたときGETとパスが合うことを確認する() throws {
        let inputData47 = try client.listTravelChallengesRequest()
        XCTAssertEqual(inputData47.httpMethod, "GET")
        XCTAssertEqual(inputData47.url?.path, "/v1/travel-challenges")
    }

    func testケース48_旅チャレンジ選択のexampleJSONをデコードしたとき日本一周が表示中になることを確認する() throws {
        let inputData48 = Self.json48
        let course = try JSONDecoder().decode(TravelChallenge.self, from: Data(inputData48.utf8))
        XCTAssertEqual(course.course_id, .japan)
        XCTAssertTrue(course.displayed)
    }

    func testケース49_旅チャレンジ選択のリクエストを組み立てたときPUTとコースIDがパスに入ることを確認する() throws {
        let inputData49 = "japan"
        let request = try client.selectTravelChallengeRequest(courseId: inputData49)
        XCTAssertEqual(request.httpMethod, "PUT")
        XCTAssertEqual(request.url?.path, "/v1/travel-challenges/\(inputData49)/activate")
    }

    func testケース50_先週のホーム集計リクエストを組み立てたときperiodがlast_weekであることを確認する() throws {
        let inputData50 = ApiConst.lastWeekPeriod
        let request = try client.getHomeSummaryRequest(periodRaw: inputData50)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/v1/home/summary")
        XCTAssertEqual(request.url?.query, "period=\(inputData50)")
    }

    // OpenAPI の example。
    private static let json11 = """
    {
      "user_id": "usr_01J8ZK3M9Q",
      "profile_registered": true,
      "name": "まさと",
      "gender": "male",
      "height_cm": 165,
      "color_code": "#3A668C",
      "area": "東京都",
      "target_weight_kg": 58.0,
      "current_weight_kg": 77.3,
      "bmi": 28.4,
      "body_stage": 7,
      "pair_status": "paired",
      "pair_id": "pair_01J8ZK5T2A"
    }
    """

    private static let json13 = """
    {
      "user_id": "usr_01J8ZK3M9Q",
      "profile_registered": true,
      "name": "まさと",
      "gender": "male",
      "height_cm": 165,
      "color_code": "#3A668C",
      "area": "東京都",
      "target_weight_kg": 58.0,
      "current_weight_kg": 77.3,
      "bmi": 28.4,
      "body_stage": 7,
      "pair_status": "none",
      "pair_id": null
    }
    """

    private static let json15 = """
    {
      "reset": true,
      "deleted_weight_logs": 42,
      "deleted_walk_sessions": 18,
      "travel_challenges_reset": true,
      "reset_at": "2026-12-28T17:00:00+09:00"
    }
    """

    private static let json17 = """
    {
      "pair_status": "paired",
      "pair_id": "pair_01J8ZK5T2A",
      "created_at": "2026-11-01T20:15:00+09:00",
      "partner": {
    "user_id": "usr_01J8ZK4P7B",
    "name": "パートナー",
    "gender": "female",
    "color_code": "#C25934",
    "area": "神奈川県",
    "body_stage": 7
      }
    }
    """

    private static let json19 = """
    {
      "invite_code": "PF-7K2M9Q",
      "pair_id": "pair_01J8ZK5T2A",
      "expires_at": "2027-01-04T17:00:00+09:00"
    }
    """

    private static let json21 = """
    {
      "pair_status": "paired",
      "pair_id": "pair_01J8ZK5T2A",
      "created_at": "2026-12-28T17:05:00+09:00",
      "partner": {
    "user_id": "usr_01J8ZK4P7B",
    "name": "パートナー",
    "gender": "female",
    "color_code": "#C25934",
    "area": "神奈川県",
    "body_stage": 7
      }
    }
    """

    private static let json23 = """
    {
      "pair_status": "none"
    }
    """

    private static let json25 = """
    {
      "period": "month",
      "latest_weight_kg": 77.3,
      "change_kg": -1.4,
      "target_weight_kg": 58.0,
      "records": [
    {
      "recorded_date": "2026-12-27",
      "weight_kg": 77.3,
      "updated_at": "2026-12-27T07:10:00+09:00"
    },
    {
      "recorded_date": "2026-12-20",
      "weight_kg": 77.6,
      "updated_at": "2026-12-20T07:05:00+09:00"
    },
    {
      "recorded_date": "2026-12-13",
      "weight_kg": 78.1,
      "updated_at": "2026-12-13T07:02:00+09:00"
    },
    {
      "recorded_date": "2026-12-06",
      "weight_kg": 78.4,
      "updated_at": "2026-12-06T07:15:00+09:00"
    },
    {
      "recorded_date": "2026-11-29",
      "weight_kg": 78.7,
      "updated_at": "2026-11-29T07:08:00+09:00"
    }
      ]
    }
    """

    private static let json27 = """
    {
      "recorded_date": "2026-12-27",
      "weight_kg": 77.3,
      "updated_at": "2026-12-27T07:10:00+09:00"
    }
    """

    private static let json30 = """
    {
      "walks": [
    {
      "walk_id": "walk_01J8ZM1A2B",
      "title": "皇居外苑〜丸の内",
      "started_at": "2026-12-27T06:40:00+09:00",
      "ended_at": "2026-12-27T07:12:00+09:00",
      "distance_m": 2460,
      "duration_sec": 1920,
      "spot_count": 1,
      "thumbnail_url": "https://d1234pairfit.cloudfront.net/spots/pair_01J8ZK5T2A/spot_01J8ZM2C3D/photo_01.jpg?Expires=1798531200&Signature=EXAMPLE&Key-Pair-Id=KEXAMPLE"
    },
    {
      "walk_id": "walk_01J8ZL9X8Y",
      "title": "隅田川テラス夕暮れ散歩",
      "started_at": "2026-12-15T16:30:00+09:00",
      "ended_at": "2026-12-15T17:11:00+09:00",
      "distance_m": 3180,
      "duration_sec": 2460,
      "spot_count": 0,
      "thumbnail_url": null
    },
    {
      "walk_id": "walk_01J8ZK8W7V",
      "title": "代々木公園おさんぽ",
      "started_at": "2026-12-07T10:05:00+09:00",
      "ended_at": "2026-12-07T10:29:00+09:00",
      "distance_m": 1820,
      "duration_sec": 1440,
      "spot_count": 0,
      "thumbnail_url": null
    }
      ]
    }
    """

    private static let json32 = """
    {
      "walk_id": "walk_01J8ZM1A2B",
      "title": "丸の内の散歩",
      "started_at": "2026-12-27T06:40:00+09:00",
      "ended_at": "2026-12-27T07:03:00+09:00",
      "distance_m": 1890,
      "duration_sec": 1380,
      "average_pace_sec_per_km": 730,
      "spot_count": 1,
      "route_geojson": {
    "type": "LineString",
    "coordinates": [
      [
        139.7671,
        35.6812
      ],
      [
        139.7655,
        35.6798
      ],
      [
        139.7632,
        35.6781
      ],
      [
        139.7618,
        35.6765
      ]
    ]
      },
      "spots": [
    {
      "spot_id": "spot_01J8ZM2C3D",
      "name": "川沿いのベンチ",
      "lat": 35.6798,
      "lng": 139.7655,
      "memo": "夕焼けがきれいに見えた川沿いのベンチ。今度コーヒー持ってまた来たい。",
      "created_by_user_id": "usr_01J8ZK3M9Q",
      "walk_id": "walk_01J8ZM1A2B",
      "created_at": "2026-12-27T06:58:00+09:00",
      "media": [
        {
          "s3_key": "spots/pair_01J8ZK5T2A/spot_01J8ZM2C3D/photo_01.jpg",
          "media_type": "photo",
          "url": "https://d1234pairfit.cloudfront.net/spots/pair_01J8ZK5T2A/spot_01J8ZM2C3D/photo_01.jpg?Expires=1798531200&Signature=EXAMPLE&Key-Pair-Id=KEXAMPLE"
        }
      ]
    }
      ]
    }
    """

    private static let json34 = """
    {
      "walk_id": "walk_01J8ZM1A2B",
      "title": "丸の内の散歩",
      "started_at": "2026-12-27T06:40:00+09:00",
      "ended_at": "2026-12-27T07:03:00+09:00",
      "distance_m": 1890,
      "duration_sec": 1380,
      "average_pace_sec_per_km": 730,
      "spot_count": 1,
      "route_geojson": {
    "type": "LineString",
    "coordinates": [
      [
        139.7671,
        35.6812
      ],
      [
        139.7655,
        35.6798
      ],
      [
        139.7632,
        35.6781
      ],
      [
        139.7618,
        35.6765
      ]
    ]
      },
      "spots": [
    {
      "spot_id": "spot_01J8ZM2C3D",
      "name": "川沿いのベンチ",
      "lat": 35.6798,
      "lng": 139.7655,
      "memo": "夕焼けがきれいに見えた川沿いのベンチ。今度コーヒー持ってまた来たい。",
      "created_by_user_id": "usr_01J8ZK3M9Q",
      "walk_id": "walk_01J8ZM1A2B",
      "created_at": "2026-12-27T06:58:00+09:00",
      "media": [
        {
          "s3_key": "spots/pair_01J8ZK5T2A/spot_01J8ZM2C3D/photo_01.jpg",
          "media_type": "photo",
          "url": "https://d1234pairfit.cloudfront.net/spots/pair_01J8ZK5T2A/spot_01J8ZM2C3D/photo_01.jpg?Expires=1798531200&Signature=EXAMPLE&Key-Pair-Id=KEXAMPLE"
        }
      ]
    }
      ]
    }
    """

    private static let json37 = """
    {
      "spots": [
    {
      "spot_id": "spot_01J8ZM2C3D",
      "name": "川沿いのベンチ",
      "lat": 35.6798,
      "lng": 139.7655,
      "memo": "夕焼けがきれいに見えた川沿いのベンチ。今度コーヒー持ってまた来たい。",
      "created_by_user_id": "usr_01J8ZK3M9Q",
      "walk_id": "walk_01J8ZM1A2B",
      "created_at": "2026-12-27T06:58:00+09:00",
      "media": [
        {
          "s3_key": "spots/pair_01J8ZK5T2A/spot_01J8ZM2C3D/photo_01.jpg",
          "media_type": "photo",
          "url": "https://d1234pairfit.cloudfront.net/spots/pair_01J8ZK5T2A/spot_01J8ZM2C3D/photo_01.jpg?Expires=1798531200&Signature=EXAMPLE&Key-Pair-Id=KEXAMPLE"
        },
        {
          "s3_key": "spots/pair_01J8ZK5T2A/spot_01J8ZM2C3D/photo_02.jpg",
          "media_type": "photo",
          "url": "https://d1234pairfit.cloudfront.net/spots/pair_01J8ZK5T2A/spot_01J8ZM2C3D/photo_02.jpg?Expires=1798531200&Signature=EXAMPLE&Key-Pair-Id=KEXAMPLE"
        }
      ]
    },
    {
      "spot_id": "spot_01J8ZL3E4F",
      "name": "隅田川の桜並木",
      "lat": 35.7101,
      "lng": 139.8015,
      "memo": "春にふたりでお花見したい場所。",
      "created_by_user_id": "usr_01J8ZK4P7B",
      "walk_id": "walk_01J8ZL9X8Y",
      "created_at": "2026-12-15T16:52:00+09:00",
      "media": []
    }
      ]
    }
    """

    private static let json39 = """
    {
      "spot_id": "spot_01J8ZM2C3D",
      "name": "川沿いのベンチ",
      "lat": 35.6798,
      "lng": 139.7655,
      "memo": "夕焼けがきれいに見えた川沿いのベンチ。今度コーヒー持ってまた来たい。",
      "created_by_user_id": "usr_01J8ZK3M9Q",
      "walk_id": "walk_01J8ZM1A2B",
      "created_at": "2026-12-27T06:58:00+09:00",
      "media": [
    {
      "s3_key": "spots/pair_01J8ZK5T2A/spot_01J8ZM2C3D/photo_01.jpg",
      "media_type": "photo",
      "url": "https://d1234pairfit.cloudfront.net/spots/pair_01J8ZK5T2A/spot_01J8ZM2C3D/photo_01.jpg?Expires=1798531200&Signature=EXAMPLE&Key-Pair-Id=KEXAMPLE"
    }
      ]
    }
    """

    private static let json41 = """
    {
      "spot_id": "spot_01J8ZM2C3D",
      "name": "川沿いのベンチ",
      "lat": 35.6798,
      "lng": 139.7655,
      "memo": "夕焼けがきれいに見えた川沿いのベンチ。今度コーヒー持ってまた来たい。",
      "created_by_user_id": "usr_01J8ZK3M9Q",
      "walk_id": "walk_01J8ZM1A2B",
      "created_at": "2026-12-27T06:58:00+09:00",
      "media": [
    {
      "s3_key": "spots/pair_01J8ZK5T2A/spot_01J8ZM2C3D/photo_01.jpg",
      "media_type": "photo",
      "url": "https://d1234pairfit.cloudfront.net/spots/pair_01J8ZK5T2A/spot_01J8ZM2C3D/photo_01.jpg?Expires=1798531200&Signature=EXAMPLE&Key-Pair-Id=KEXAMPLE"
    },
    {
      "s3_key": "spots/pair_01J8ZK5T2A/spot_01J8ZM2C3D/photo_02.jpg",
      "media_type": "photo",
      "url": "https://d1234pairfit.cloudfront.net/spots/pair_01J8ZK5T2A/spot_01J8ZM2C3D/photo_02.jpg?Expires=1798531200&Signature=EXAMPLE&Key-Pair-Id=KEXAMPLE"
    }
      ]
    }
    """

    private static let json44 = """
    {
      "upload_url": "https://pairfit-media-dev.s3.ap-northeast-1.amazonaws.com/spots/pair_01J8ZK5T2A/spot_01J8ZM2C3D/photo_03.jpg?X-Amz-Algorithm=AWS4-HMAC-SHA256&X-Amz-Expires=900&X-Amz-Signature=EXAMPLE",
      "method": "PUT",
      "headers": {
    "Content-Type": "image/jpeg"
      },
      "s3_key": "spots/pair_01J8ZK5T2A/spot_01J8ZM2C3D/photo_03.jpg",
      "expires_in_sec": 900
    }
    """

    private static let json46 = """
    {
      "courses": [
    {
      "course_id": "kanto",
      "course_name": "関東一周",
      "status": "in_progress",
      "displayed": true,
      "started_at": "2026-11-01T20:15:00+09:00",
      "total_distance_km": 520.0,
      "me": {
        "user_id": "usr_01J8ZK3M9Q",
        "color_code": "#3A668C",
        "total_distance_km": 18.4,
        "progress_rate": 0.035,
        "current_position": {
          "lat": 35.6586,
          "lng": 139.7016
        }
      },
      "partner": {
        "user_id": "usr_01J8ZK4P7B",
        "color_code": "#C25934",
        "total_distance_km": 31.2,
        "progress_rate": 0.06,
        "current_position": {
          "lat": 35.6284,
          "lng": 139.7387
        }
      },
      "distance_diff_km": 12.8,
      "next_checkpoint": {
        "name": "横浜",
        "remaining_km": 16.2
      },
      "checkpoints": [
        {
          "name": "東京",
          "distance_km": 0.0,
          "passed_by_me": true,
          "passed_by_partner": true
        },
        {
          "name": "横浜",
          "distance_km": 34.6,
          "passed_by_me": false,
          "passed_by_partner": false
        },
        {
          "name": "鎌倉",
          "distance_km": 56.0,
          "passed_by_me": false,
          "passed_by_partner": false
        },
        {
          "name": "箱根",
          "distance_km": 112.5,
          "passed_by_me": false,
          "passed_by_partner": false
        },
        {
          "name": "日光",
          "distance_km": 290.0,
          "passed_by_me": false,
          "passed_by_partner": false
        }
      ]
    },
    {
      "course_id": "japan",
      "course_name": "日本一周",
      "status": "in_progress",
      "displayed": false,
      "started_at": "2026-11-01T20:15:00+09:00",
      "total_distance_km": 7800.0,
      "me": {
        "user_id": "usr_01J8ZK3M9Q",
        "color_code": "#3A668C",
        "total_distance_km": 18.4,
        "progress_rate": 0.002,
        "current_position": {
          "lat": 35.6812,
          "lng": 139.7671
        }
      },
      "partner": {
        "user_id": "usr_01J8ZK4P7B",
        "color_code": "#C25934",
        "total_distance_km": 31.2,
        "progress_rate": 0.004,
        "current_position": {
          "lat": 35.67,
          "lng": 139.763
        }
      },
      "distance_diff_km": 12.8,
      "next_checkpoint": {
        "name": "横浜",
        "remaining_km": 16.2
      },
      "checkpoints": [
        {
          "name": "東京",
          "distance_km": 0.0,
          "passed_by_me": true,
          "passed_by_partner": true
        },
        {
          "name": "横浜",
          "distance_km": 34.6,
          "passed_by_me": false,
          "passed_by_partner": false
        }
      ]
    },
    {
      "course_id": "world",
      "course_name": "世界一周",
      "status": "not_started",
      "displayed": false,
      "started_at": null,
      "total_distance_km": 40075.0,
      "me": {
        "user_id": "usr_01J8ZK3M9Q",
        "color_code": "#3A668C",
        "total_distance_km": 0.0,
        "progress_rate": 0.0,
        "current_position": {
          "lat": 35.6812,
          "lng": 139.7671
        }
      },
      "partner": {
        "user_id": "usr_01J8ZK4P7B",
        "color_code": "#C25934",
        "total_distance_km": 0.0,
        "progress_rate": 0.0,
        "current_position": {
          "lat": 35.6812,
          "lng": 139.7671
        }
      },
      "distance_diff_km": 0.0,
      "next_checkpoint": {
        "name": "東京",
        "remaining_km": 0.0
      },
      "checkpoints": [
        {
          "name": "東京",
          "distance_km": 0.0,
          "passed_by_me": false,
          "passed_by_partner": false
        }
      ]
    }
      ]
    }
    """

    private static let json48 = """
    {
      "course_id": "japan",
      "course_name": "日本一周",
      "status": "in_progress",
      "displayed": true,
      "started_at": "2026-11-01T20:15:00+09:00",
      "total_distance_km": 7800.0,
      "me": {
    "user_id": "usr_01J8ZK3M9Q",
    "color_code": "#3A668C",
    "total_distance_km": 18.4,
    "progress_rate": 0.002,
    "current_position": {
      "lat": 35.6812,
      "lng": 139.7671
    }
      },
      "partner": {
    "user_id": "usr_01J8ZK4P7B",
    "color_code": "#C25934",
    "total_distance_km": 31.2,
    "progress_rate": 0.004,
    "current_position": {
      "lat": 35.67,
      "lng": 139.763
    }
      },
      "distance_diff_km": 12.8,
      "next_checkpoint": {
    "name": "横浜",
    "remaining_km": 16.2
      },
      "checkpoints": [
    {
      "name": "東京",
      "distance_km": 0.0,
      "passed_by_me": true,
      "passed_by_partner": true
    },
    {
      "name": "横浜",
      "distance_km": 34.6,
      "passed_by_me": false,
      "passed_by_partner": false
    }
      ]
    }
    """
}
