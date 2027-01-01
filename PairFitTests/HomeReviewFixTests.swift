import UIKit
import XCTest
@testable import PairFit
import PairFitAPI

final class HomeReviewFixTests: XCTestCase {
    func testケース11_未連携のホーム集計を変換したときパートナーを持たないことを確認する() throws {
        let inputData11 = Self.unpairedJSON
        let summary = try JSONDecoder().decode(HomeSummary.self, from: Data(inputData11.utf8))
        let screen = HomeSummaryMapper.map(summary)
        XCTAssertFalse(screen.hasPartner)
        XCTAssertTrue(screen.listPartnerWeightSeries.isEmpty)
        XCTAssertTrue(screen.listPartnerDistanceSeries.isEmpty)
        XCTAssertNil(screen.journeyPartnerKm)
    }

    func testケース12_ホーム集計の系列日付を残したとき横軸ラベルがその日付になることを確認する() throws {
        let inputData12 = PairFitAPITests.homeSummaryExampleJSON
        let summary = try JSONDecoder().decode(HomeSummary.self, from: Data(inputData12.utf8))
        let screen = HomeSummaryMapper.map(summary)
        XCTAssertEqual(screen.listSeriesDates.first, "2026-12-21")
        XCTAssertEqual(screen.listSeriesDates.last, "2026-12-27")
        XCTAssertEqual(HomeSummaryMapper.axisLabels(listDates: screen.listSeriesDates).first, "12/21")
        XCTAssertEqual(HomeSummaryMapper.axisLabels(listDates: screen.listSeriesDates).last, "12/27")
    }

    func testケース13_ホーム集計の旅チャレンジを変換したときコースと距離が取れることを確認する() throws {
        let inputData13 = PairFitAPITests.homeSummaryExampleJSON
        let summary = try JSONDecoder().decode(HomeSummary.self, from: Data(inputData13.utf8))
        let screen = HomeSummaryMapper.map(summary)
        XCTAssertEqual(screen.journeyCourseID, "kanto")
        XCTAssertEqual(screen.journeyMyKm, 18.4)
        XCTAssertEqual(screen.journeyPartnerKm, 31.2)
    }

    func testケース14_応答の期間が要求と違うとき一致しないことを確認する() throws {
        let inputData14 = PairFitAPITests.homeSummaryExampleJSON
        let summary = try JSONDecoder().decode(HomeSummary.self, from: Data(inputData14.utf8))
        XCTAssertTrue(HomeSummaryMapper.matches(summary, period: .week))
        XCTAssertFalse(HomeSummaryMapper.matches(summary, period: .month))
        XCTAssertFalse(HomeSummaryMapper.matches(summary, period: .start))
    }

    @MainActor
    func testケース15_古いホーム取得の結果が後から届いたとき新しい結果を上書きしないことを確認する() throws {
        let inputData15 = Self.isolatedModel()
        let first = inputData15.beginHomeLoad()
        let second = inputData15.beginHomeLoad()
        let older = HomeSummaryMapper.map(try JSONDecoder().decode(HomeSummary.self, from: Data(PairFitAPITests.homeSummaryExampleJSON.utf8)))
        var newer = older
        newer.myDistanceKm = 3.3
        inputData15.applyHomeScreen(newer, loadID: second)
        inputData15.applyHomeScreen(older, loadID: first)
        inputData15.applyHomeScreen(nil, loadID: first)
        XCTAssertEqual(inputData15.homeScreen?.myDistanceKm, 3.3)
    }

    @MainActor
    func testケース16_保存JSONの読み込みに失敗したとき元ファイルをデモデータで上書きしないことを確認する() async throws {
        let inputData16 = FileManager.default.temporaryDirectory
            .appendingPathComponent("pairfit-bad-\(UUID().uuidString).json")
        let broken = Data("{".utf8)
        try broken.write(to: inputData16)
        defer { try? FileManager.default.removeItem(at: inputData16) }

        let suite = "pairfit-bad-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        AccountDeleteCredentialStore.clear()
        let model = AppModel(
            sync: LocalCoupleSyncService(fileURL: inputData16),
            inviteDefaults: defaults
        )
        await model.bootstrap()
        await model.persist()
        XCTAssertTrue(model.keepsStoredSnapshot)
        XCTAssertEqual(try Data(contentsOf: inputData16), broken)
    }

    @MainActor
    func testケース17_ヘルスケアが代替値のとき散歩保存で週次距離が増えることを確認する() {
        let inputData17 = Self.isolatedModel()
        inputData17.snapshot.usedHealthKitFallback = true
        inputData17.snapshot.myWeeklyDistanceKm = 1.0
        inputData17.snapshot.routes = []
        let before = inputData17.snapshot.myWeeklyDistanceKm
        inputData17.saveRoute(Self.route(km: 2.0))
        XCTAssertEqual(inputData17.snapshot.myWeeklyDistanceKm, before + 2.0, accuracy: 0.001)
    }

    @MainActor
    func testケース18_保存した散歩を削除したとき距離と旅チャレンジの加算が戻ることを確認する() {
        let inputData18 = Self.isolatedModel()
        inputData18.snapshot.routes = []
        inputData18.snapshot.journey = .empty
        inputData18.snapshot.myMonthlyDistanceKm = 4.0
        inputData18.snapshot.myLifetimeDistanceKm = 4.0
        let route = Self.route(km: 2.5)
        inputData18.saveRoute(route)
        let saved = inputData18.snapshot.routes[0]
        XCTAssertEqual(inputData18.snapshot.journey.distance(for: .kanto), 2.5, accuracy: 0.001)
        inputData18.deleteRoute(id: saved.id)
        XCTAssertTrue(inputData18.snapshot.routes.isEmpty)
        XCTAssertEqual(inputData18.snapshot.myMonthlyDistanceKm, 4.0, accuracy: 0.001)
        XCTAssertEqual(inputData18.snapshot.myLifetimeDistanceKm, 4.0, accuracy: 0.001)
        XCTAssertEqual(inputData18.snapshot.journey.distance(for: .kanto), 0, accuracy: 0.001)
    }

    func testケース19_大きい写真を保存したとき長辺が1600ピクセルになることを確認する() throws {
        let inputData19 = FileManager.default.temporaryDirectory
            .appendingPathComponent("spot-scale-\(UUID().uuidString)", isDirectory: true)
        let store = SpotPhotoStore(directory: inputData19)
        defer { try? FileManager.default.removeItem(at: inputData19) }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: CGSize(width: 2000, height: 1000), format: format).image { context in
            UIColor.orange.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 2000, height: 1000))
        }
        let name = try store.saveJPEG(image, fileName: "wide.jpg")
        let saved = try XCTUnwrap(store.image(named: name))
        XCTAssertEqual(saved.cgImage?.width, 1600)
        XCTAssertEqual(saved.cgImage?.height, 800)
    }

    @MainActor
    func testケース20_現在地があるとき表示位置は直前の散歩終点より現在地を使うことを確認する() {
        let inputData20 = GeoPoint(latitude: 35.70, longitude: 139.80)
        let liveLast = GeoPoint(latitude: 35.68, longitude: 139.76)
        let shown = WalkTrackingService.displayedLocation(current: inputData20, liveLast: liveLast)
        XCTAssertEqual(shown, inputData20)
    }

    @MainActor
    func testケース21_実機で許可と現在地があるときシミュレーションしないことを確認する() {
        let inputData21 = WalkTrackingService.shouldSimulate(
            simulateIfNeeded: true,
            isSimulator: false,
            denied: false,
            authorized: true,
            hasFix: true
        )
        XCTAssertFalse(inputData21)
        XCTAssertTrue(
            WalkTrackingService.shouldSimulate(
                simulateIfNeeded: true,
                isSimulator: true,
                denied: false,
                authorized: true,
                hasFix: true
            )
        )
        XCTAssertFalse(
            WalkTrackingService.shouldSimulate(
                simulateIfNeeded: true,
                isSimulator: false,
                denied: true,
                authorized: false,
                hasFix: false
            )
        )
    }

    func testケース22_未保存の写真だけが破棄対象になることを確認する() {
        let inputData22 = ["keep.jpg", "new.jpg"]
        let extras = SpotPhotoDraft.unsaved(draft: inputData22, original: ["keep.jpg"])
        XCTAssertEqual(extras, ["new.jpg"])
    }

    func testケース23_親ディレクトリを含む写真名では保存先の外を読み書き削除しないことを確認する() throws {
        let inputData23 = FileManager.default.temporaryDirectory
            .appendingPathComponent("spot-safe-\(UUID().uuidString)", isDirectory: true)
        let store = SpotPhotoStore(directory: inputData23)
        let outside = inputData23.deletingLastPathComponent()
            .appendingPathComponent("outside-\(UUID().uuidString).jpg")
        try Data("secret".utf8).write(to: outside)
        defer {
            try? FileManager.default.removeItem(at: inputData23)
            try? FileManager.default.removeItem(at: outside)
        }
        let traversal = "../\(outside.lastPathComponent)"
        XCTAssertNil(store.safeFileURL(for: traversal))
        XCTAssertNil(store.image(named: traversal))
        store.delete(traversal)
        XCTAssertTrue(FileManager.default.fileExists(atPath: outside.path))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8), format: format).image { context in
            UIColor.blue.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        }
        XCTAssertThrowsError(try store.saveJPEG(image, fileName: traversal))
        XCTAssertEqual(try Data(contentsOf: outside), Data("secret".utf8))
    }

    func testケース24_旅チャレンジが表示オフのときホーム用のコースを持たないことを確認する() throws {
        let inputData24 = Self.hiddenChallengeJSON
        let summary = try JSONDecoder().decode(HomeSummary.self, from: Data(inputData24.utf8))
        let screen = HomeSummaryMapper.map(summary)
        XCTAssertNil(screen.journeyCourseID)
        XCTAssertNil(screen.journeyMyKm)
        XCTAssertNil(screen.journeyPartnerKm)
        XCTAssertFalse(HomeView.showsJourneyCard(homeScreen: screen))
        XCTAssertTrue(HomeView.showsJourneyCard(homeScreen: nil))
    }

    func testケース25_居住エリアを保存したときピンの精密座標を県の代表点へ置き換えることを確認する() throws {
        let inputData25 = ResidenceArea(
            latitude: 35.6812,
            longitude: 139.7671,
            countryCode: "JP",
            countryName: "日本",
            administrativeArea: "東京都",
            subRegion: "関東",
            locality: "千代田区",
            granularity: .area
        ).normalized()
        let tokyo = try XCTUnwrap(ResidenceResolver.japanPrefectureAnchors.first { $0.administrativeArea == "東京都" })
        XCTAssertEqual(inputData25.latitude, tokyo.latitude)
        XCTAssertEqual(inputData25.longitude, tokyo.longitude)
        XCTAssertNotEqual(inputData25.latitude, 35.6812)
        let encoded = try JSONEncoder().encode(inputData25)
        let object = try JSONSerialization.jsonObject(with: encoded) as! [String: Any]
        XCTAssertEqual(object["latitude"] as? Double, tokyo.latitude)
        XCTAssertEqual(object["longitude"] as? Double, tokyo.longitude)
        let stored = """
        {"latitude":35.6812,"longitude":139.7671,"countryCode":"JP","countryName":"日本","administrativeArea":"東京都","subRegion":"関東","granularity":"area"}
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(ResidenceArea.self, from: stored)
        XCTAssertEqual(decoded.latitude, tokyo.latitude)
        XCTAssertEqual(decoded.longitude, tokyo.longitude)
    }

    func testケース26_代表点のない海外の州を開き直したとき保存済みエリアを東京へ置き換えないことを確認する() {
        let inputData26 = ResidenceArea(
            latitude: 48.1351,
            longitude: 11.5820,
            countryCode: "DE",
            countryName: "ドイツ",
            administrativeArea: "Bayern",
            subRegion: nil,
            locality: nil,
            granularity: .area
        ).normalized()
        XCTAssertEqual(inputData26.administrativeArea, "Bayern")
        XCTAssertNil(inputData26.latitude)
        XCTAssertNil(inputData26.longitude)
        XCTAssertFalse(ResidenceAreaMapPickerSheet.shouldResolveOnAppear(inputData26))
        let start = ResidenceAreaMapPickerSheet.startCoordinate(for: inputData26)
        XCTAssertEqual(start.latitude, 52.5200, accuracy: 0.0001)
        XCTAssertEqual(start.longitude, 13.4050, accuracy: 0.0001)
        XCTAssertNotEqual(inputData26.administrativeArea, "東京都")
    }

    @MainActor
    func testケース27_短い移動を重ねたとき累計距離が切り捨てられないことを確認する() {
        let inputData27 = WalkTrackingService()
        let start = GeoPoint(latitude: 35.681236, longitude: 139.767125)
        inputData27.append(start)
        for step in 1...1000 {
            inputData27.append(
                GeoPoint(latitude: start.latitude + Double(step) * 0.000009, longitude: start.longitude)
            )
        }
        XCTAssertGreaterThan(inputData27.liveDistanceKm, 0.9)
        XCTAssertEqual(String(format: "%.2f", inputData27.liveDistanceKm), "1.00")
    }

    func testケース28_短い間隔で応援を2件送ったとき両方のスタンプが残ることを確認する() async throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("pairfit-cheer-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let sync = LocalCoupleSyncService(fileURL: url)
        _ = try await sync.loadSnapshot()
        async let first: Void = sync.sendCheer(CheerStamp(emoji: "💪", label: "がんばれ"))
        async let second: Void = sync.sendCheer(CheerStamp(emoji: "👏", label: "いいね"))
        _ = try await (first, second)
        let loaded = try await sync.loadSnapshot()
        let labels = Set(loaded.stamps.prefix(2).map(\.label))
        XCTAssertEqual(labels, ["がんばれ", "いいね"])
    }

    func testケース29_散歩保存で重複したヘルスケア分を戻したあと再加算しないことを確認する() {
        var inputData29 = JourneyState.empty
        inputData29.applyHealthKitWalkingDistance(
            weeklyKm: 10,
            usedFallback: false,
            weekStart: Date(),
            walkKmThisWeek: 0
        )
        XCTAssertEqual(inputData29.distance(for: .kanto), 10, accuracy: 0.001)
        inputData29.addToActiveCourses(2)
        inputData29.applyHealthKitWalkingDistance(
            weeklyKm: 10,
            usedFallback: false,
            weekStart: Date(),
            walkKmThisWeek: 2
        )
        XCTAssertEqual(inputData29.healthKitCreditedKm, 8, accuracy: 0.001)
        XCTAssertEqual(inputData29.distance(for: .kanto), 10, accuracy: 0.001)
        inputData29.applyHealthKitWalkingDistance(
            weeklyKm: 12,
            usedFallback: false,
            weekStart: Date(),
            walkKmThisWeek: 2
        )
        XCTAssertEqual(inputData29.distance(for: .kanto), 12, accuracy: 0.001)
        XCTAssertEqual(inputData29.healthKitCreditedKm, 10, accuracy: 0.001)
    }

    @MainActor
    func testケース30_リセット前の散歩を削除したときリセット後の距離を残すことを確認する() {
        let inputData30 = Self.isolatedModel()
        inputData30.snapshot.routes = []
        inputData30.snapshot.journey = .empty
        let first = Self.route(km: 2)
        inputData30.saveRoute(first)
        let firstID = inputData30.snapshot.routes[0].id
        inputData30.resetJourneyCourse(.kanto)
        inputData30.saveRoute(Self.route(km: 3))
        XCTAssertEqual(inputData30.snapshot.journey.distance(for: .kanto), 3, accuracy: 0.001)
        inputData30.deleteRoute(id: firstID)
        XCTAssertEqual(inputData30.snapshot.journey.distance(for: .kanto), 3, accuracy: 0.001)
    }

    @MainActor
    func testケース32_保存データを読めないとき記録を始めないことを確認する() async {
        let inputData32 = AppModel(sync: FailingCoupleSyncService())
        await inputData32.bootstrap()
        XCTAssertTrue(inputData32.keepsStoredSnapshot)
        let before = inputData32.snapshot.weightLogs.count
        inputData32.recordWeight(60)
        XCTAssertEqual(inputData32.snapshot.weightLogs.count, before)
        inputData32.saveRoute(Self.route(km: 1))
        XCTAssertTrue(inputData32.snapshot.routes.allSatisfy { $0.distanceKm != 1 })
    }

    @MainActor
    func testケース33_リセット後に以前の散歩を削除してもヘルスケア分を戻さないことを確認する() {
        let inputData33 = Self.isolatedModel()
        inputData33.snapshot.routes = []
        inputData33.snapshot.journey = .empty
        inputData33.saveRoute(Self.route(km: 2))
        let walkID = inputData33.snapshot.routes[0].id
        inputData33.applyHealthKitWalkingDistance(weeklyKm: 2, usedFallback: false)
        inputData33.resetJourneyCourse(.kanto)
        XCTAssertEqual(inputData33.snapshot.journey.distance(for: .kanto), 0, accuracy: 0.001)
        inputData33.deleteRoute(id: walkID)
        inputData33.applyHealthKitWalkingDistance(weeklyKm: 2, usedFallback: false)
        XCTAssertEqual(inputData33.snapshot.journey.distance(for: .kanto), 0, accuracy: 0.001)
    }

    @MainActor
    func testケース34_一部コースだけリセットして散歩を削除してもそのコースへヘルスケア分を戻さないことを確認する() {
        let inputData34 = Self.isolatedModel()
        inputData34.snapshot.routes = []
        inputData34.snapshot.journey = .empty
        inputData34.snapshot.journey.select(.japan)
        inputData34.saveRoute(Self.route(km: 2))
        let walkID = inputData34.snapshot.routes[0].id
        inputData34.applyHealthKitWalkingDistance(weeklyKm: 2, usedFallback: false)
        inputData34.resetJourneyCourse(.kanto)
        inputData34.deleteRoute(id: walkID)
        inputData34.applyHealthKitWalkingDistance(weeklyKm: 2, usedFallback: false)
        XCTAssertEqual(inputData34.snapshot.journey.distance(for: .kanto), 0, accuracy: 0.001)
        XCTAssertEqual(inputData34.snapshot.journey.distance(for: .japan), 2, accuracy: 0.001)
    }

    @MainActor
    func testケース35_開始前や精度のない測位は散歩距離に入れないことを確認する() {
        let startedAt = Date()
        XCTAssertFalse(
            WalkTrackingService.acceptsRecordedLocation(
                horizontalAccuracy: -1,
                timestamp: startedAt,
                startedAt: startedAt
            )
        )
        XCTAssertFalse(
            WalkTrackingService.acceptsRecordedLocation(
                horizontalAccuracy: 5,
                timestamp: startedAt.addingTimeInterval(-30),
                startedAt: startedAt
            )
        )
        XCTAssertTrue(
            WalkTrackingService.acceptsRecordedLocation(
                horizontalAccuracy: 5,
                timestamp: startedAt,
                startedAt: startedAt
            )
        )
    }

    func testケース31_カメラ表示中の一時非表示では未保存写真を破棄しないことを確認する() {
        XCTAssertTrue(SpotDetailSheet.keepsDraftOnDisappear(showCamera: true, showLibraryPicker: false))
        XCTAssertTrue(SpotDetailSheet.keepsDraftOnDisappear(showCamera: false, showLibraryPicker: true))
        XCTAssertFalse(SpotDetailSheet.keepsDraftOnDisappear(showCamera: false, showLibraryPicker: false))
    }

    @MainActor
    private static func isolatedModel() -> AppModel {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("pairfit-home-\(UUID().uuidString).json")
        return AppModel(sync: LocalCoupleSyncService(fileURL: url))
    }

    private static func route(km: Double) -> WalkRoute {
        WalkRoute(
            name: "確認用",
            startedAt: Date(),
            endedAt: Date().addingTimeInterval(600),
            points: [
                GeoPoint(latitude: 35.681236, longitude: 139.767125),
                GeoPoint(latitude: 35.682000, longitude: 139.768000)
            ],
            distanceKm: km
        )
    }

    private static let unpairedJSON = """
    {
      "period": "week",
      "me": {
        "user_id": "usr_01J8ZK3M9Q",
        "name": "あなた",
        "gender": "male",
        "color_code": "#3A668C",
        "body_stage": 2,
        "weight_change_kg": -0.6,
        "distance_km": 12.4
      },
      "partner": null,
      "lead": {
        "weight": { "leader": "me", "diff_kg": 0.2 },
        "distance": { "leader": "me", "diff_km": 2.6 }
      },
      "weight_series": [
        { "date": "2026-12-21", "me_change_kg": 0.0, "partner_change_kg": null }
      ],
      "distance_series": [
        { "date": "2026-12-21", "me_distance_km": 1.8, "partner_distance_km": null }
      ],
      "travel_challenge": {
        "course_id": "kanto",
        "course_name": "関東一周",
        "displayed": true,
        "total_distance_km": 520.0,
        "me_total_distance_km": 18.4,
        "partner_total_distance_km": null,
        "distance_diff_km": null,
        "next_checkpoint": { "name": "横浜", "remaining_km": 16.2 }
      }
    }
    """

    private static let hiddenChallengeJSON = """
    {
      "period": "week",
      "me": {
        "user_id": "usr_01J8ZK3M9Q",
        "name": "あなた",
        "gender": "male",
        "color_code": "#3A668C",
        "body_stage": 2,
        "weight_change_kg": -0.6,
        "distance_km": 12.4
      },
      "partner": null,
      "lead": {
        "weight": { "leader": "me", "diff_kg": 0.2 },
        "distance": { "leader": "me", "diff_km": 2.6 }
      },
      "weight_series": [],
      "distance_series": [],
      "travel_challenge": {
        "course_id": "world",
        "course_name": "世界一周",
        "displayed": false,
        "total_distance_km": 40075.0,
        "me_total_distance_km": 18.4,
        "partner_total_distance_km": null
      }
    }
    """
}

private final class FailingCoupleSyncService: CoupleSyncService {
    func loadSnapshot() async throws -> CoupleSnapshot {
        throw CoupleSyncError.persistenceFailed
    }

    func clearStoredSnapshot() async throws {}

    func saveSnapshot(_ snapshot: CoupleSnapshot) async throws {}

    func sendCheer(_ stamp: CheerStamp) async throws {}

    func makeShareURL() async throws -> URL {
        URL(string: "https://example.com")!
    }
}
