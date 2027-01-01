import XCTest
@testable import PairFit
import PairFitAPI

final class PairFitAPITests: XCTestCase {
    func testケース1_ローカルモックを選んだとき接続先がローカルURLであることを検証する() {
        let inputData1 = ApiConst.localMockURL(host: nil)
        XCTAssertEqual(inputData1, "http://localhost:4010")
    }

    func testケース2_APIGatewayモックを選んだとき接続先URLが空であることを確認する() {
        let inputData2 = ApiEnv.apiGatewayMock
        XCTAssertEqual(inputData2.baseURL, "")
    }

    func testケース3_本番を選んだとき接続先が設定した本番URLであることを確認する() {
        let inputData3 = ApiEnv.production
        XCTAssertEqual(inputData3.baseURL, ApiConst.productionURL)
    }

    func testケース4_起動引数で接続先を指定したときその接続先になることを確認する() {
        let inputData4 = ["PairFit", ApiConst.envArg, ApiEnv.production.rawValue]
        XCTAssertEqual(ApiEnv.envFromArguments(inputData4), .production)
        XCTAssertEqual(
            ApiEnv.current(arguments: inputData4, defaults: UserDefaults(suiteName: "pairfit.api.test.case4")!).baseURL,
            ApiConst.productionURL
        )
    }

    func testケース5_保存した接続先があるとき起動引数がなければその接続先になることを確認する() {
        let inputData5 = UserDefaults(suiteName: "pairfit.api.test.case5")!
        inputData5.set(ApiEnv.apiGatewayMock.rawValue, forKey: ApiConst.envDefaultsKey)
        XCTAssertEqual(
            ApiEnv.current(arguments: ["PairFit"], defaults: inputData5, isDebugBuild: true),
            .apiGatewayMock
        )
    }

    func testケース6_ホーム集計のexampleJSONをデコードしたとき自分の体重変化と距離が取れることを確認する() throws {
        let inputData6 = Self.homeSummaryExampleJSON
        let summary = try JSONDecoder().decode(HomeSummary.self, from: Data(inputData6.utf8))
        XCTAssertEqual(summary.period, .week)
        XCTAssertEqual(summary.me.weight_change_kg, -0.6)
        XCTAssertEqual(summary.me.distance_km, 12.4)
        XCTAssertEqual(summary.me.body_stage, 2)
        XCTAssertEqual(summary.partner?.weight_change_kg, -0.4)
        XCTAssertEqual(summary.partner?.distance_km, 9.8)
        XCTAssertEqual(summary.partner?.body_stage, 7)
        XCTAssertEqual(summary.weight_series.count, 7)
        XCTAssertEqual(summary.distance_series.last?.me_distance_km, 12.4)
    }

    func testケース7_ホーム集計のexampleJSONにパートナーの生体重とBMIが含まれないことを確認する() {
        let inputData7 = Self.homeSummaryExampleJSON
        XCTAssertFalse(inputData7.contains("\"weight_kg\""))
        XCTAssertFalse(inputData7.contains("\"bmi\""))
        XCTAssertFalse(inputData7.contains("\"current_weight_kg\""))
    }

    func testケース8_ホーム集計を表示用に変換したとき差分とステージだけを持つことを確認する() throws {
        let inputData8 = Self.homeSummaryExampleJSON
        let summary = try JSONDecoder().decode(HomeSummary.self, from: Data(inputData8.utf8))
        let screen = HomeSummaryMapper.map(summary)
        XCTAssertEqual(screen.myName, "あなた")
        XCTAssertEqual(screen.partnerName, "パートナー")
        XCTAssertEqual(screen.myGender, .male)
        XCTAssertEqual(screen.partnerGender, .female)
        XCTAssertEqual(screen.myStage, 2)
        XCTAssertEqual(screen.partnerStage, 7)
        XCTAssertEqual(screen.myWeightChangeKg, -0.6)
        XCTAssertEqual(screen.partnerWeightChangeKg, -0.4)
        XCTAssertEqual(screen.myDistanceKm, 12.4)
        XCTAssertEqual(screen.partnerDistanceKm, 9.8)
        XCTAssertEqual(screen.listMyWeightSeries.last ?? nil, -0.6)
        XCTAssertEqual(screen.myColorHex, 0x3A668C)
        XCTAssertEqual(screen.partnerColorHex, 0xC25934)
    }

    func testケース9_ローカルモックで週次ホーム集計URLを作ったときperiodが付くことを確認する() throws {
        let inputData9 = PairFitClient(env: .localMock, token: ApiConst.dummyToken)
        let url = try inputData9.homeSummaryURL(period: .week)
        XCTAssertEqual(url.absoluteString, "\(ApiConst.localMockURL)/v1/home/summary?period=week")
    }

    func testケース134_モックホストが未設定のとき接続先がlocalhostになることを検証する() {
        XCTAssertEqual(ApiConst.localMockURL(host: nil), "http://localhost:4010")
        XCTAssertEqual(ApiConst.localMockURL(host: ""), "http://localhost:4010")
        XCTAssertEqual(ApiConst.localMockURL(host: "  "), "http://localhost:4010")
        XCTAssertEqual(ApiConst.normalizedMockHost("$(PAIRFIT_MOCK_HOST)"), "localhost")
        XCTAssertNil(ApiConst.resolvedMockHost(plistHost: "masato-mac.local", isDebugBuild: false))
    }

    func testケース135_モックホストを設定したときそのホストのURLになることを検証する() {
        XCTAssertEqual(ApiConst.localMockURL(host: "masato-mac.local"), "http://masato-mac.local:4010")
        XCTAssertEqual(ApiConst.localMockURL(host: "192.168.1.10"), "http://192.168.1.10:4010")
        XCTAssertEqual(
            ApiConst.resolvedMockHost(plistHost: "masato-mac.local", isDebugBuild: true),
            "masato-mac.local"
        )
    }

    func testケース136_Releaseビルドの既定接続先が本番になることを検証する() {
        let defaults = UserDefaults(suiteName: "pairfit.api.test.case136")!
        defaults.removePersistentDomain(forName: "pairfit.api.test.case136")
        XCTAssertEqual(
            ApiEnv.current(arguments: ["PairFit"], defaults: defaults, isDebugBuild: false),
            .production
        )
        XCTAssertEqual(ApiEnv.production.baseURL, ApiConst.productionURL)
        XCTAssertEqual(
            ApiEnv.current(arguments: ["PairFit"], defaults: defaults, isDebugBuild: true),
            .localMock
        )
    }

    func testケース137_Releaseでは起動引数でモックへ切り替えられないことを確認する() {
        let inputData137 = UserDefaults(suiteName: "pairfit.api.test.case137")!
        inputData137.removePersistentDomain(forName: "pairfit.api.test.case137")
        XCTAssertEqual(
            ApiEnv.current(
                arguments: ["PairFit", ApiConst.envArg, ApiEnv.localMock.rawValue],
                defaults: inputData137,
                isDebugBuild: false
            ),
            .production
        )
    }

    func testケース138_Releaseでは保存値でモックへ切り替えられないことを確認する() {
        let inputData138 = UserDefaults(suiteName: "pairfit.api.test.case138")!
        inputData138.removePersistentDomain(forName: "pairfit.api.test.case138")
        inputData138.set(ApiEnv.localMock.rawValue, forKey: ApiConst.envDefaultsKey)
        XCTAssertEqual(
            ApiEnv.current(arguments: ["PairFit"], defaults: inputData138, isDebugBuild: false),
            .production
        )
    }

    func testケース10_接続先URLが空のときホーム集計URLを作れないことを確認する() {
        let inputData10 = PairFitClient(env: .apiGatewayMock)
        XCTAssertEqual(ApiEnv.apiGatewayMock.baseURL, "")
        XCTAssertThrowsError(try inputData10.homeSummaryURL(period: .month)) { error in
            XCTAssertEqual(error as? ApiFault, .emptyURL)
        }
    }

    /// ホーム集計の仕様例。
    static let homeSummaryExampleJSON = """
    {
      "period": "week",
      "period_start_date": "2026-12-21",
      "period_end_date": "2026-12-27",
      "me": {
        "user_id": "usr_01J8ZK3M9Q",
        "name": "あなた",
        "gender": "male",
        "color_code": "#3A668C",
        "body_stage": 2,
        "weight_change_kg": -0.6,
        "distance_km": 12.4
      },
      "partner": {
        "user_id": "usr_01J8ZK4P7B",
        "name": "パートナー",
        "gender": "female",
        "color_code": "#C25934",
        "body_stage": 7,
        "weight_change_kg": -0.4,
        "distance_km": 9.8
      },
      "lead": {
        "weight": { "leader": "me", "diff_kg": 0.2 },
        "distance": { "leader": "me", "diff_km": 2.6 }
      },
      "weight_series": [
        { "date": "2026-12-21", "me_change_kg": 0.0, "partner_change_kg": 0.0 },
        { "date": "2026-12-22", "me_change_kg": -0.1, "partner_change_kg": -0.1 },
        { "date": "2026-12-23", "me_change_kg": -0.2, "partner_change_kg": -0.1 },
        { "date": "2026-12-24", "me_change_kg": -0.3, "partner_change_kg": -0.2 },
        { "date": "2026-12-25", "me_change_kg": -0.4, "partner_change_kg": -0.3 },
        { "date": "2026-12-26", "me_change_kg": -0.5, "partner_change_kg": -0.3 },
        { "date": "2026-12-27", "me_change_kg": -0.6, "partner_change_kg": -0.4 }
      ],
      "distance_series": [
        { "date": "2026-12-21", "me_distance_km": 1.8, "partner_distance_km": 0.0 },
        { "date": "2026-12-22", "me_distance_km": 3.6, "partner_distance_km": 3.2 },
        { "date": "2026-12-23", "me_distance_km": 5.1, "partner_distance_km": 3.2 },
        { "date": "2026-12-24", "me_distance_km": 6.9, "partner_distance_km": 5.5 },
        { "date": "2026-12-25", "me_distance_km": 8.7, "partner_distance_km": 7.1 },
        { "date": "2026-12-26", "me_distance_km": 10.2, "partner_distance_km": 8.4 },
        { "date": "2026-12-27", "me_distance_km": 12.4, "partner_distance_km": 9.8 }
      ],
      "travel_challenge": {
        "course_id": "kanto",
        "course_name": "関東一周",
        "displayed": true,
        "total_distance_km": 520.0,
        "me_total_distance_km": 18.4,
        "partner_total_distance_km": 31.2,
        "distance_diff_km": 12.8,
        "next_checkpoint": { "name": "横浜", "remaining_km": 16.2 }
      }
    }
    """
}
