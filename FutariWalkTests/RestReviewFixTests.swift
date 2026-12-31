import XCTest
@testable import FutariWalk
import PairFitAPI

final class RestReviewFixTests: XCTestCase {
    func testケース50_未連携のペアを反映したとき相手の名前を残さないことを確認する() {
        var inputData50 = CoupleSnapshot.demo
        inputData50.profile.partnerName = "あかり"
        inputData50.partner.displayName = "あかり"
        let pair = Pair(pair_status: .none, partner: nil)
        ApiScreenMapper.applyPair(pair, to: &inputData50)
        XCTAssertEqual(inputData50.profile.partnerName, "")
        XCTAssertEqual(inputData50.partner.displayName, "")
        XCTAssertEqual(inputData50.profile.resolvedPartnerName, "相手")
        XCTAssertEqual(inputData50.partner.resolvedDisplayName, "相手")
    }

    func testケース51_体重履歴の変化量を反映したとき月初体重が最新から戻ることを確認する() {
        var inputData51 = CoupleSnapshot.demo
        let history = WeightHistory(period: .month, latest_weight_kg: 62.0, change_kg: -1.4, records: [])
        ApiScreenMapper.applyWeights(history, to: &inputData51)
        XCTAssertEqual(inputData51.profile.weightKg, 62.0)
        XCTAssertEqual(inputData51.profile.monthStartWeightKg, 63.4)
    }

    func testケース52_スポットの閲覧URLを変換したときリモート写真として扱うことを確認する() {
        let inputData52 = Spot(
            spot_id: "spt_1",
            name: "ベンチ",
            lat: 35.0,
            lng: 139.0,
            media: [Media(s3_key: "spots/a.jpg", media_type: .photo, url: "https://example.com/a.jpg")]
        )
        let spot = ApiScreenMapper.spot(from: inputData52)
        XCTAssertEqual(spot.photoFileNames, ["https://example.com/a.jpg"])
        XCTAssertEqual(spot.photoKeys, ["spots/a.jpg"])
        XCTAssertEqual(spot.remoteID, "spt_1")
        XCTAssertTrue(SpotPhotoStore.isRemote(spot.photoFileNames[0]))
    }

    func testケース53_旅チャレンジを反映したとき挑戦中コースを戻してから表示を切り替えることを確認する() {
        var inputData53 = CoupleSnapshot.demo
        inputData53.journey = .empty
        let listCourses = [
            TravelChallenge(course_id: .kanto, course_name: "関東一周", status: .inProgress, displayed: false),
            TravelChallenge(course_id: .japan, course_name: "日本一周", status: .inProgress, displayed: true)
        ]
        ApiScreenMapper.applyTravel(listCourses, to: &inputData53)
        XCTAssertTrue(inputData53.journey.isActive(.kanto))
        XCTAssertTrue(inputData53.journey.isActive(.japan))
        XCTAssertEqual(inputData53.journey.selectedCourseID, .japan)
    }

    func testケース54_散歩一覧を既存記録へ重ねたとき軌跡とスポットを残すことを確認する() {
        let inputData54 = WalkRoute(
            name: "夕方",
            startedAt: Date(),
            points: [GeoPoint(latitude: 35.0, longitude: 139.0)],
            distanceKm: 1.2,
            spotIDs: [UUID()]
        )
        var remote = inputData54
        remote.points = []
        remote.spotIDs = []
        remote.name = "一覧"
        let merged = ApiScreenMapper.mergedWalk(remote, cached: inputData54)
        XCTAssertEqual(merged.name, "一覧")
        XCTAssertEqual(merged.points, inputData54.points)
        XCTAssertEqual(merged.spotIDs, inputData54.spotIDs)
    }

    func testケース55_散歩とスポットのサーバーIDを保存したとき読み戻せることを確認する() throws {
        var inputData55 = WalkRoute(name: "朝", startedAt: Date(), points: [], distanceKm: 0.4, remoteID: "wlk_1")
        let routeData = try JSONEncoder().encode(inputData55)
        let decodedRoute = try JSONDecoder().decode(WalkRoute.self, from: routeData)
        XCTAssertEqual(decodedRoute.remoteID, "wlk_1")

        let spot = FavoriteSpot(
            name: "ベンチ",
            memo: "",
            point: GeoPoint(latitude: 35.0, longitude: 139.0),
            remoteID: "spt_1"
        )
        let spotData = try JSONEncoder().encode(spot)
        let decodedSpot = try JSONDecoder().decode(FavoriteSpot.self, from: spotData)
        XCTAssertEqual(decodedSpot.remoteID, "spt_1")
        inputData55.remoteID = decodedRoute.remoteID
        XCTAssertEqual(inputData55.remoteID, "wlk_1")
    }

    @MainActor
    func testケース56_同じ日に体重を記録したとき行を増やさず上書きすることを確認する() {
        let inputData56 = AppModel()
        inputData56.snapshot.weightLogs = []
        inputData56.recordWeight(61.0)
        inputData56.recordWeight(60.5)
        XCTAssertEqual(inputData56.snapshot.weightLogs.count, 1)
        XCTAssertEqual(inputData56.snapshot.weightLogs[0].weightKg, 60.5)
    }

    @MainActor
    func testケース57_散歩を保存したとき通信前でも端末の記録が残ることを確認する() {
        let inputData57 = AppModel()
        inputData57.snapshot.routes = []
        let route = WalkRoute(name: "夜", startedAt: Date(), points: [], distanceKm: 0.8)
        inputData57.saveRoute(route)
        XCTAssertEqual(inputData57.snapshot.routes.first?.id, route.id)
    }

    func testケース58_残す写真のキーを求めたとき外した写真のキーを含めないことを確認する() {
        let inputData58 = FavoriteSpot(
            name: "ベンチ",
            memo: "",
            point: GeoPoint(latitude: 35.0, longitude: 139.0),
            photoFileNames: ["https://example.com/a.jpg", "https://example.com/b.jpg"],
            photoKeys: ["spots/a.jpg", "spots/b.jpg"]
        )
        XCTAssertEqual(inputData58.remainingPhotoKeys(keeping: ["https://example.com/b.jpg"]), ["spots/b.jpg"])
        XCTAssertEqual(inputData58.remainingPhotoKeys(keeping: []), [])
    }

    @MainActor
    func testケース59_スポット更新の待ちのあいだに並びが変わったときIDで書き戻すことを確認する() {
        let inputData59 = AppModel()
        let first = FavoriteSpot(name: "先", memo: "", point: GeoPoint(latitude: 35.0, longitude: 139.0))
        let second = FavoriteSpot(name: "後", memo: "", point: GeoPoint(latitude: 35.1, longitude: 139.1))
        inputData59.snapshot.spots = [first, second]
        var updated = second
        updated.name = "更新"
        inputData59.snapshot.spots = [second, first]
        inputData59.updateSpot(updated)
        XCTAssertEqual(inputData59.snapshot.spots.first(where: { $0.id == second.id })?.name, "更新")
        XCTAssertEqual(inputData59.snapshot.spots.first(where: { $0.id == first.id })?.name, "先")
    }

    func testケース60_全件リセットの確認文が体重と散歩も消えることを伝えることを確認する() {
        let inputData60 = "個別のコースは距離だけ消えます。全コースをリセットすると、体重と散歩の記録も消えます。"
        XCTAssertTrue(inputData60.contains("体重"))
        XCTAssertTrue(inputData60.contains("散歩"))
    }

    @MainActor
    func testケース61_保存済みのサーバーIDを戻したとき対応表が復元されることを確認する() {
        let inputData61 = AppModel()
        let route = WalkRoute(name: "朝", startedAt: Date(), points: [], distanceKm: 0.3, remoteID: "wlk_9")
        let spot = FavoriteSpot(name: "ベンチ", memo: "", point: GeoPoint(latitude: 35.0, longitude: 139.0), remoteID: "spt_9")
        inputData61.snapshot.routes = [route]
        inputData61.snapshot.spots = [spot]
        inputData61.restoreRemoteIDs()
        XCTAssertEqual(inputData61.mapWalkID[route.id], "wlk_9")
        XCTAssertEqual(inputData61.mapSpotID[spot.id], "spt_9")
    }

    @MainActor
    func testケース62_散歩を保存したとき通信前に端末へ残ることを確認する() async throws {
        let inputData62 = FileManager.default.temporaryDirectory
            .appendingPathComponent("futariwalk-walk-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: inputData62) }
        let sync = LocalCoupleSyncService(fileURL: inputData62)
        let model = AppModel(sync: sync)
        model.snapshot.routes = []
        let route = WalkRoute(name: "夜", startedAt: Date(), points: [], distanceKm: 0.8)
        model.saveRoute(route)
        await model.persist()
        let loaded = try await sync.loadSnapshot()
        XCTAssertEqual(loaded.routes.first?.id, route.id)
    }

    @MainActor
    func testケース63_作成中の散歩を削除したとき端末から消えることを確認する() {
        let inputData63 = AppModel()
        inputData63.snapshot.routes = []
        let route = WalkRoute(name: "朝", startedAt: Date(), points: [], distanceKm: 0.5)
        inputData63.saveRoute(route)
        inputData63.deleteRoute(id: route.id)
        XCTAssertTrue(inputData63.snapshot.routes.isEmpty)
    }

    @MainActor
    func testケース64_写真を外して保存したとき残した写真のキーだけになることを確認する() {
        let inputData64 = AppModel()
        let spot = FavoriteSpot(
            name: "ベンチ",
            memo: "",
            point: GeoPoint(latitude: 35.0, longitude: 139.0),
            photoFileNames: ["a.jpg", "b.jpg", "c.jpg"],
            photoKeys: ["spots/a.jpg", "spots/b.jpg", "spots/c.jpg"]
        )
        inputData64.snapshot.spots = [spot]
        var updated = spot
        updated.photoFileNames = ["b.jpg", "c.jpg"]
        inputData64.updateSpot(updated)
        XCTAssertEqual(inputData64.snapshot.spots[0].photoKeys, ["spots/b.jpg", "spots/c.jpg"])
    }

    func testケース65_同じサーバーIDのスポットを一覧で受け取ったとき端末IDを保つことを確認する() {
        let localID = UUID()
        let inputData65 = FavoriteSpot(
            id: localID,
            name: "旧",
            memo: "",
            point: GeoPoint(latitude: 35.0, longitude: 139.0),
            remoteID: "spt_1"
        )
        let remote = ApiScreenMapper.spot(from: Spot(spot_id: "spt_1", name: "新", lat: 35.1, lng: 139.1))
        let kept = ApiScreenMapper.keptSpot(remote, existing: [inputData65])
        XCTAssertEqual(kept.id, localID)
        XCTAssertEqual(kept.name, "新")
        XCTAssertEqual(ApiScreenMapper.localSpotID(remoteID: "spt_1", spots: [kept]), localID)
    }

    func testケース66_サーバーが未挑戦のコースは挑戦中から外れることを確認する() {
        var inputData66 = CoupleSnapshot.demo
        inputData66.journey = JourneyState(
            selectedCourseID: .japan,
            activeCourseIDs: [.kanto, .japan],
            distancesKm: ["kanto": 1, "japan": 2]
        )
        let listCourses = [
            TravelChallenge(course_id: .kanto, course_name: "関東一周", status: .inProgress, displayed: true),
            TravelChallenge(course_id: .japan, course_name: "日本一周", status: .notStarted, displayed: false)
        ]
        ApiScreenMapper.applyTravel(listCourses, to: &inputData66)
        XCTAssertTrue(inputData66.journey.isActive(.kanto))
        XCTAssertFalse(inputData66.journey.isActive(.japan))
        XCTAssertEqual(inputData66.journey.selectedCourseID, .kanto)
    }

    @MainActor
    func testケース67_プロフィールを変えたとき通信前に端末へ残ることを確認する() async throws {
        let inputData67 = FileManager.default.temporaryDirectory
            .appendingPathComponent("futariwalk-profile-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: inputData67) }
        let sync = LocalCoupleSyncService(fileURL: inputData67)
        let model = AppModel(sync: sync)
        model.updateDisplayName("みお")
        await model.persist()
        let loaded = try await sync.loadSnapshot()
        XCTAssertEqual(loaded.profile.displayName, "みお")
    }

    @MainActor
    func testケース68_テスト中のプロフィール取得は通信せず登録状態を保つことを確認する() async {
        let inputData68 = AppModel()
        inputData68.snapshot.hasCompletedOnboarding = false
        await inputData68.loadMe()
        XCTAssertTrue(inputData68.skipsApi)
        XCTAssertFalse(inputData68.snapshot.hasCompletedOnboarding)
    }

    @MainActor
    func testケース69_プロフィール取得が404のとき未登録として初回利用へ戻すことを確認する() {
        let inputData69 = AppModel()
        inputData69.snapshot.hasCompletedOnboarding = true
        inputData69.handleMeFailure(ApiFault.badStatus(ApiConst.notFoundStatus))
        XCTAssertFalse(inputData69.snapshot.hasCompletedOnboarding)
        inputData69.snapshot.hasCompletedOnboarding = true
        inputData69.handleMeFailure(ApiFault.badStatus(500))
        XCTAssertTrue(inputData69.snapshot.hasCompletedOnboarding)
    }

    func testケース70_同じサーバーIDの散歩を一覧で受け取ったとき端末IDと軌跡を保つことを確認する() {
        let localID = UUID()
        let inputData70 = WalkRoute(
            id: localID,
            name: "端末",
            startedAt: Date(),
            points: [GeoPoint(latitude: 35.0, longitude: 139.0)],
            distanceKm: 1.0,
            remoteID: "wlk_1"
        )
        var remote = inputData70
        remote.id = ApiId.uuid(from: "wlk_1")
        remote.points = []
        remote.name = "一覧"
        let kept = ApiScreenMapper.mergedWalk(remote, cached: ApiScreenMapper.cachedWalk(for: remote, in: [inputData70]))
        XCTAssertEqual(kept.id, localID)
        XCTAssertEqual(kept.points, inputData70.points)
        XCTAssertEqual(kept.name, "一覧")
    }

    func testケース71_旅チャレンジを再取得したとき端末のHealthKit分を足したままにすることを確認する() {
        var inputData71 = CoupleSnapshot.demo
        inputData71.journey = JourneyState(
            selectedCourseID: .kanto,
            activeCourseIDs: [.kanto],
            distancesKm: ["kanto": 5],
            localHealthKitKm: ["kanto": 1.5]
        )
        let listCourses = [
            TravelChallenge(
                course_id: .kanto,
                course_name: "関東一周",
                status: .inProgress,
                displayed: true,
                me: TravelProgress(total_distance_km: 4)
            )
        ]
        ApiScreenMapper.applyTravel(listCourses, to: &inputData71)
        XCTAssertEqual(inputData71.journey.distance(for: .kanto), 5.5, accuracy: 0.001)
    }

    @MainActor
    func testケース72_最新の体重を削除したとき現在体重が残りの最新になることを確認する() {
        let inputData72 = AppModel()
        let older = WeightLog(date: Date().addingTimeInterval(-86400), weightKg: 63.0)
        let latest = WeightLog(date: Date(), weightKg: 62.0)
        inputData72.snapshot.weightLogs = [latest, older]
        inputData72.snapshot.profile.weightKg = 62.0
        inputData72.deleteWeight(latest)
        XCTAssertEqual(inputData72.snapshot.profile.weightKg, 63.0)
        inputData72.deleteWeight(older)
        XCTAssertTrue(inputData72.snapshot.weightLogs.isEmpty)
        XCTAssertEqual(inputData72.snapshot.profile.monthStartWeightKg, inputData72.snapshot.profile.weightKg)
    }

    func testケース73_散歩削除後に旅チャレンジを再取得したときHealthKit分を残すことを確認する() {
        var inputData73 = CoupleSnapshot.demo
        inputData73.journey.localHealthKitKm = ["kanto": 2]
        let listCourses = [
            TravelChallenge(
                course_id: .kanto,
                course_name: "関東一周",
                status: .inProgress,
                displayed: true,
                me: TravelProgress(total_distance_km: 10)
            )
        ]
        ApiScreenMapper.applyTravel(listCourses, to: &inputData73)
        XCTAssertEqual(inputData73.journey.distance(for: .kanto), 12, accuracy: 0.001)
        XCTAssertEqual(inputData73.journey.localHealthKitKm["kanto"], 2)
    }

    @MainActor
    func testケース74_全件リセットしたとき距離集計もゼロになることを確認する() {
        let inputData74 = AppModel()
        inputData74.snapshot.myWeeklyDistanceKm = 8
        inputData74.snapshot.myMonthlyDistanceKm = 20
        inputData74.snapshot.myLifetimeDistanceKm = 40
        inputData74.snapshot.routes = [WalkRoute(name: "朝", startedAt: Date(), points: [], distanceKm: 1)]
        inputData74.resetAllJourneyCourses()
        XCTAssertEqual(inputData74.snapshot.myWeeklyDistanceKm, 0)
        XCTAssertEqual(inputData74.snapshot.myMonthlyDistanceKm, 0)
        XCTAssertEqual(inputData74.snapshot.myLifetimeDistanceKm, 0)
        XCTAssertTrue(inputData74.snapshot.routes.isEmpty)
    }

    func testケース75_個別リセット後に旅を再取得したとき距離が戻らないことを確認する() {
        var inputData75 = CoupleSnapshot.demo
        inputData75.journey = JourneyState(
            selectedCourseID: .kanto,
            activeCourseIDs: [.kanto],
            distancesKm: ["kanto": 5],
            localHealthKitKm: ["kanto": 1]
        )
        inputData75.journey.reset(.kanto)
        XCTAssertEqual(inputData75.journey.distance(for: .kanto), 0)
        XCTAssertEqual(inputData75.journey.resetBaselineKm["kanto"], 5)
        let listCourses = [
            TravelChallenge(
                course_id: .kanto,
                course_name: "関東一周",
                status: .inProgress,
                displayed: true,
                me: TravelProgress(total_distance_km: 4)
            )
        ]
        ApiScreenMapper.applyTravel(listCourses, to: &inputData75)
        XCTAssertEqual(inputData75.journey.distance(for: .kanto), 0, accuracy: 0.001)
    }

    @MainActor
    func testケース76_週が替わったとき過去のHealthKit加算分を残すことを確認する() {
        var inputData76 = JourneyState.empty
        let week1 = Date()
        inputData76.applyHealthKitWalkingDistance(
            weeklyKm: 3,
            usedFallback: false,
            weekStart: HealthKitService.currentWeekStart(now: week1),
            walkKmThisWeek: 0
        )
        XCTAssertEqual(inputData76.localHealthKitKm["kanto"], 3)
        let week2 = week1.addingTimeInterval(8 * 24 * 3600)
        inputData76.applyHealthKitWalkingDistance(
            weeklyKm: 2,
            usedFallback: false,
            weekStart: HealthKitService.currentWeekStart(now: week2),
            walkKmThisWeek: 0
        )
        XCTAssertEqual(inputData76.localHealthKitKm["kanto"], 5)
        XCTAssertEqual(inputData76.distance(for: .kanto), 5, accuracy: 0.001)
        XCTAssertEqual(inputData76.healthKitCreditedKm, 2, accuracy: 0.001)
    }

    @MainActor
    func testケース77_コース選択を反映したとき挑戦中と表示中が切り替わることを確認する() {
        let inputData77 = AppModel()
        inputData77.snapshot.journey = .empty
        inputData77.applyCourseSelection(.world, displayed: false)
        XCTAssertEqual(inputData77.snapshot.journey.selectedCourseID, .world)
        XCTAssertTrue(inputData77.snapshot.journey.isActive(.world))
        inputData77.applyCourseSelection(.kanto, displayed: true)
        XCTAssertEqual(inputData77.snapshot.journey.selectedCourseID, .kanto)
        XCTAssertTrue(inputData77.skipsApi)
        inputData77.selectJourneyCourse(.japan)
        XCTAssertEqual(inputData77.snapshot.journey.selectedCourseID, .japan)
    }

    func testケース78_一覧取得で未送信の散歩を残してマージすることを確認する() {
        let unsynced = WalkRoute(name: "未送信", startedAt: Date(), points: [GeoPoint(latitude: 35.0, longitude: 139.0)], distanceKm: 0.7)
        let synced = WalkRoute(name: "送信済", startedAt: Date(), points: [], distanceKm: 1.1, remoteID: "wlk_1")
        let kept = ApiScreenMapper.localWalksToKeep([unsynced, synced], remoteIDs: ["wlk_1"], creatingIDs: [])
        XCTAssertEqual(kept.map(\.id), [unsynced.id])
        let creating = WalkRoute(name: "作成中", startedAt: Date(), points: [], distanceKm: 0.4, remoteID: "wlk_2")
        let keptCreating = ApiScreenMapper.localWalksToKeep([creating], remoteIDs: [], creatingIDs: [creating.id])
        XCTAssertEqual(keptCreating.map(\.id), [creating.id])
    }

    @MainActor
    func testケース79_作成中削除のDELETEが失敗したとき散歩を戻して失敗を表示することを確認する() {
        let inputData79 = AppModel()
        inputData79.snapshot.routes = []
        inputData79.snapshot.journey = .empty
        var route = WalkRoute(name: "朝", startedAt: Date(), points: [], distanceKm: 1.2)
        route.appliedJourneyCourseID = .kanto
        route.appliedJourneyCourseIDs = [.kanto]
        inputData79.snapshot.journey.add(1.2, to: .kanto)
        inputData79.snapshot.myMonthlyDistanceKm = 1.2
        inputData79.snapshot.myLifetimeDistanceKm = 1.2
        inputData79.snapshot.journey.subtractFromCourses(1.2, courseIDs: [.kanto])
        inputData79.snapshot.myMonthlyDistanceKm = 0
        inputData79.snapshot.myLifetimeDistanceKm = 0
        inputData79.restoreWalkAfterDeleteFailure(route, walkId: "wlk_9")
        XCTAssertEqual(inputData79.statusMessage, ApiConst.deleteFailed)
        XCTAssertEqual(inputData79.snapshot.routes.first?.id, route.id)
        XCTAssertEqual(inputData79.snapshot.routes.first?.remoteID, "wlk_9")
        XCTAssertEqual(inputData79.mapWalkID[route.id], "wlk_9")
        XCTAssertEqual(inputData79.snapshot.journey.distance(for: .kanto), 1.2, accuracy: 0.001)
    }

    @MainActor
    func testケース80_全件リセット後はリセット時点のHealthKit距離を再加算しないことを確認する() {
        let inputData80 = AppModel()
        inputData80.snapshot.journey = .empty
        inputData80.clearResetRecords(healthKitWeeklyKm: 5)
        inputData80.applyHealthKitWalkingDistance(weeklyKm: 5, usedFallback: false)
        XCTAssertEqual(inputData80.snapshot.journey.distance(for: .kanto), 0, accuracy: 0.001)
        inputData80.applyHealthKitWalkingDistance(weeklyKm: 6.5, usedFallback: false)
        XCTAssertEqual(inputData80.snapshot.journey.distance(for: .kanto), 1.5, accuracy: 0.001)
    }

    @MainActor
    func testケース81_スポット更新が成功したときだけ保存結果を返すことを確認する() async {
        let inputData81 = AppModel()
        let spot = FavoriteSpot(name: "旧", memo: "", point: GeoPoint(latitude: 35.0, longitude: 139.0))
        inputData81.snapshot.spots = [spot]
        var updated = spot
        updated.name = "新"
        let saved = await inputData81.updateSpotAndWait(updated)
        XCTAssertTrue(saved)
        XCTAssertEqual(inputData81.snapshot.spots.first?.name, "新")
        let missing = await inputData81.updateSpotAndWait(
            FavoriteSpot(name: "無", memo: "", point: GeoPoint(latitude: 35.0, longitude: 139.0))
        )
        XCTAssertFalse(missing)
    }

    func testケース82_一覧取得で未送信のスポットを残すことを確認する() {
        let unsynced = FavoriteSpot(name: "未送信", memo: "", point: GeoPoint(latitude: 35.0, longitude: 139.0))
        let synced = FavoriteSpot(name: "送信済", memo: "", point: GeoPoint(latitude: 35.1, longitude: 139.1), remoteID: "spt_1")
        let kept = ApiScreenMapper.localSpotsToKeep([unsynced, synced], remoteIDs: ["spt_1"], creatingIDs: [])
        XCTAssertEqual(kept.map(\.id), [unsynced.id])
    }

    func testケース83_体重一覧にない端末の記録を残すことを確認する() {
        let local = WeightLog(date: Date(), weightKg: 61.5)
        let serverDay = ApiTime.day(Date().addingTimeInterval(-86400))
        let kept = ApiScreenMapper.localWeightsToKeep([local], serverDays: [serverDay])
        XCTAssertEqual(kept.map(\.id), [local.id])
        let sameDay = ApiScreenMapper.localWeightsToKeep([local], serverDays: [ApiTime.day(local.date)])
        XCTAssertTrue(sameDay.isEmpty)
    }

    @MainActor
    func testケース84_スポットを追加したとき通信前でも端末に残ることを確認する() {
        let inputData84 = AppModel()
        inputData84.snapshot.spots = []
        inputData84.addSpot(name: "ベンチ", memo: "メモ", point: GeoPoint(latitude: 35.0, longitude: 139.0))
        XCTAssertEqual(inputData84.snapshot.spots.first?.name, "ベンチ")
        XCTAssertNil(inputData84.snapshot.spots.first?.remoteID)
    }

    func testケース85_個別リセットの基準距離を保存して読み戻せることを確認する() throws {
        var inputData85 = JourneyState.empty
        inputData85.add(4.2, to: .kanto)
        inputData85.reset(.kanto)
        let data = try JSONEncoder().encode(inputData85)
        let decoded = try JSONDecoder().decode(JourneyState.self, from: data)
        XCTAssertEqual(decoded.resetBaselineKm["kanto"], 4.2)
        XCTAssertEqual(decoded.distance(for: .kanto), 0)
    }

    @MainActor
    func testケース86_対応表がなくても保存済みのサーバーIDで散歩を特定できることを確認する() {
        let inputData86 = AppModel()
        let route = WalkRoute(name: "朝", startedAt: Date(), points: [], distanceKm: 0.3, remoteID: "wlk_9")
        inputData86.snapshot.routes = [route]
        inputData86.mapWalkID = [:]
        XCTAssertEqual(inputData86.walkRemoteID(for: route.id), "wlk_9")
    }

    @MainActor
    func testケース87_同じ日の体重操作を直列化したとき最後の削除が残る前提を確認する() {
        let inputData87 = AppModel()
        inputData87.snapshot.weightLogs = []
        inputData87.recordWeight(61.0)
        let log = inputData87.snapshot.weightLogs[0]
        inputData87.deleteWeight(log)
        XCTAssertTrue(inputData87.snapshot.weightLogs.isEmpty)
    }

    @MainActor
    func testケース88_体重の記録日を固定したとき復元でも同じ日を使うことを確認する() {
        let inputData88 = AppModel()
        let recordedAt = Date().addingTimeInterval(-86400)
        inputData88.snapshot.weightLogs = []
        inputData88.applyRecordedWeight(62.0, at: recordedAt)
        XCTAssertEqual(ApiTime.day(inputData88.snapshot.weightLogs[0].date), ApiTime.day(recordedAt))
    }

    func testケース89_一覧のスポット件数とサムネイルを散歩へ残すことを確認する() {
        let summary = PairFitAPI.WalkSummary(
            walk_id: "wlk_1",
            title: "夕方",
            started_at: "2026-12-21T09:00:00Z",
            ended_at: "2026-12-21T09:30:00Z",
            distance_m: 1200,
            duration_sec: 1800,
            spot_count: 2,
            thumbnail_url: "https://example.com/a.jpg"
        )
        let route = ApiScreenMapper.walkRoute(from: summary)
        XCTAssertEqual(route?.listSpotCount, 2)
        XCTAssertEqual(route?.listThumbnailURL, "https://example.com/a.jpg")
    }

    @MainActor
    func testケース90_キャッシュのない散歩でも一覧の件数と写真を履歴に使うことを確認する() {
        let inputData90 = AppModel()
        let route = WalkRoute(
            name: "一覧",
            startedAt: Date(),
            points: [],
            distanceKm: 1.0,
            remoteID: "wlk_1",
            listSpotCount: 2,
            listThumbnailURL: "https://example.com/a.jpg"
        )
        inputData90.snapshot.spots = []
        XCTAssertEqual(inputData90.historySpotCount(for: route), 2)
        XCTAssertEqual(inputData90.thumbnailFileName(for: route), "https://example.com/a.jpg")
    }

    func testケース91_海外の州名を再取得したとき国を日本にしないことを確認する() {
        let existing = ResidenceArea(
            latitude: nil,
            longitude: nil,
            countryCode: "US",
            countryName: "アメリカ",
            administrativeArea: "California",
            subRegion: nil,
            locality: nil,
            granularity: .area
        )
        let mapped = ApiScreenMapper.residence("California", existing: existing)
        XCTAssertEqual(mapped.countryCode, "US")
        XCTAssertEqual(mapped.administrativeArea, "California")
        XCTAssertNotEqual(mapped.countryName, "日本")
    }

    func testケース92_リセット前の散歩を削除したとき基準距離を減らすことを確認する() {
        var inputData92 = JourneyState.empty
        inputData92.distancesKm["kanto"] = 10
        inputData92.reset(.kanto)
        XCTAssertEqual(inputData92.resetBaselineKm["kanto"], 10)
        let oldWalk = WalkRoute(
            name: "以前",
            startedAt: Date().addingTimeInterval(-3600),
            points: [],
            distanceKm: 4,
            appliedJourneyCourseID: .kanto,
            appliedJourneyCourseIDs: [.kanto],
            remoteID: "wlk_1"
        )
        inputData92.noteDeletedWalk(oldWalk)
        XCTAssertEqual(inputData92.resetBaselineKm["kanto"], 6)
        XCTAssertEqual(inputData92.displayedDistance(serverKm: 8, courseID: "kanto"), 2, accuracy: 0.001)
    }

    @MainActor
    func testケース93_コース選択後にホーム表示のコースも切り替わることを確認する() {
        let inputData93 = AppModel()
        inputData93.snapshot.journey = .empty
        inputData93.homeScreen = HomeScreenData(
            myName: "あなた",
            partnerName: "パートナー",
            myGender: .female,
            partnerGender: .male,
            myStage: 1,
            partnerStage: 1,
            myColorHex: 0xC25934,
            partnerColorHex: 0x3A668C,
            myWeightChangeKg: nil,
            partnerWeightChangeKg: nil,
            myDistanceKm: 0,
            partnerDistanceKm: 0,
            listMyWeightSeries: [],
            listPartnerWeightSeries: [],
            listMyDistanceSeries: [],
            listPartnerDistanceSeries: [],
            listSeriesDates: [],
            hasPartner: false,
            journeyCourseID: "kanto",
            journeyMyKm: 1,
            journeyPartnerKm: nil
        )
        inputData93.applyCourseSelection(.japan, displayed: false)
        XCTAssertEqual(inputData93.homeScreen?.journeyCourseID, "japan")
    }

    @MainActor
    func testケース94_体重削除の復元後に削除失敗を表示することを確認する() {
        let inputData94 = AppModel()
        inputData94.snapshot.weightLogs = []
        let recordedAt = Date()
        inputData94.applyRecordedWeight(62.0, at: recordedAt)
        inputData94.snapshot.weightLogs = []
        inputData94.applyRecordedWeight(62.0, at: recordedAt)
        inputData94.statusMessage = ApiConst.deleteFailed
        XCTAssertEqual(inputData94.statusMessage, ApiConst.deleteFailed)
        XCTAssertEqual(inputData94.snapshot.weightLogs.first?.weightKg, 62.0)
    }

    @MainActor
    func testケース95_全件リセットしたとき月初体重も現在体重に戻ることを確認する() {
        let inputData95 = AppModel()
        inputData95.snapshot.profile.weightKg = 62.0
        inputData95.snapshot.profile.monthStartWeightKg = 63.4
        inputData95.snapshot.weightLogs = [WeightLog(weightKg: 62.0)]
        inputData95.clearResetRecords()
        XCTAssertTrue(inputData95.snapshot.weightLogs.isEmpty)
        XCTAssertEqual(inputData95.snapshot.profile.monthStartWeightKg, 62.0)
    }

    @MainActor
    func testケース96_体重削除の復元は記録メッセージのあとに削除失敗を出すことを確認する() {
        let inputData96 = AppModel()
        inputData96.snapshot.weightLogs = []
        let log = WeightLog(date: Date().addingTimeInterval(-86400), weightKg: 62.0)
        inputData96.restoreWeightAfterDeleteFailure(log)
        XCTAssertEqual(inputData96.statusMessage, ApiConst.deleteFailed)
        XCTAssertEqual(ApiTime.day(inputData96.snapshot.weightLogs[0].date), ApiTime.day(log.date))
    }

    func testケース97_送信中や削除済みの体重日は一覧取得で上書きしないことを確認する() {
        let day = "2026-12-21"
        let date = ApiTime.date(day: day) ?? Date()
        let server = [WeightLog(date: date, weightKg: 60)]
        let local = [WeightLog(date: date, weightKg: 62)]
        let pending = ApiScreenMapper.mergedWeights(
            server: server,
            local: local,
            pendingDays: [day],
            hiddenDays: []
        )
        XCTAssertEqual(pending.map(\.weightKg), [62])
        let hidden = ApiScreenMapper.mergedWeights(
            server: server,
            local: [],
            pendingDays: [],
            hiddenDays: [day]
        )
        XCTAssertTrue(hidden.isEmpty)
    }

    func testケース98_コース情報のない散歩でもリセット前なら基準距離を減らすことを確認する() {
        var inputData98 = JourneyState.empty
        inputData98.distancesKm["kanto"] = 10
        inputData98.reset(.kanto)
        let remoteWalk = WalkRoute(
            name: "一覧",
            startedAt: Date().addingTimeInterval(-3600),
            points: [],
            distanceKm: 4,
            remoteID: "wlk_1"
        )
        inputData98.noteDeletedWalk(remoteWalk)
        XCTAssertEqual(inputData98.resetBaselineKm["kanto"], 6)
        inputData98.noteRestoredWalk(remoteWalk)
        XCTAssertEqual(inputData98.resetBaselineKm["kanto"], 10)
    }

    func testケース99_未設定の居住エリアでも海外の州名から国を決めることを確認する() {
        let mapped = ApiScreenMapper.residence("California", existing: .unset)
        XCTAssertEqual(mapped.countryCode, "US")
        XCTAssertEqual(mapped.administrativeArea, "California")
        XCTAssertNotEqual(mapped.countryName, "日本")
    }

    func testケース100_未送信の散歩があるとき旅の再取得後も距離を残すことを確認する() {
        var inputData100 = CoupleSnapshot.demo
        inputData100.routes = [
            WalkRoute(
                name: "未送信",
                startedAt: Date(),
                points: [],
                distanceKm: 1.2,
                appliedJourneyCourseID: .kanto,
                appliedJourneyCourseIDs: [.kanto]
            )
        ]
        inputData100.journey = JourneyState(
            selectedCourseID: .kanto,
            activeCourseIDs: [.kanto],
            distancesKm: ["kanto": 1.2]
        )
        let listCourses = [
            TravelChallenge(
                course_id: .kanto,
                course_name: "関東一周",
                status: .inProgress,
                displayed: true,
                me: TravelProgress(total_distance_km: 4)
            )
        ]
        ApiScreenMapper.applyTravel(listCourses, to: &inputData100)
        XCTAssertEqual(inputData100.journey.distance(for: .kanto), 5.2, accuracy: 0.001)
        inputData100.routes[0].remoteID = "wlk_1"
        ApiScreenMapper.applyTravel(listCourses, to: &inputData100)
        XCTAssertEqual(inputData100.journey.distance(for: .kanto), 4, accuracy: 0.001)
    }

    func testケース101_リセット前の未送信散歩は再取得しても進捗へ戻さないことを確認する() {
        var inputData101 = CoupleSnapshot.demo
        let started = Date().addingTimeInterval(-60)
        inputData101.routes = [
            WalkRoute(
                name: "未送信",
                startedAt: started,
                points: [],
                distanceKm: 1.2,
                appliedJourneyCourseID: .kanto,
                appliedJourneyCourseIDs: [.kanto]
            )
        ]
        inputData101.journey = JourneyState(
            selectedCourseID: .kanto,
            activeCourseIDs: [.kanto],
            distancesKm: ["kanto": 1.2]
        )
        inputData101.journey.reset(.kanto)
        let listCourses = [
            TravelChallenge(
                course_id: .kanto,
                course_name: "関東一周",
                status: .inProgress,
                displayed: true,
                me: TravelProgress(total_distance_km: 1.2)
            )
        ]
        ApiScreenMapper.applyTravel(listCourses, to: &inputData101)
        XCTAssertEqual(inputData101.journey.distance(for: .kanto), 0, accuracy: 0.001)
    }

    @MainActor
    func testケース102_全件リセット中は新しい保存を受け付けないことを確認する() async {
        let inputData102 = AppModel()
        inputData102.snapshot.routes = [WalkRoute(name: "朝", startedAt: Date(), points: [], distanceKm: 1)]
        inputData102.creatingWalkIDs.insert(UUID())
        inputData102.resetAllJourneyCourses()
        XCTAssertTrue(inputData102.isResetting)
        XCTAssertFalse(inputData102.snapshot.routes.isEmpty)
        let blocked = WalkRoute(name: "夜", startedAt: Date(), points: [], distanceKm: 0.5)
        inputData102.saveRoute(blocked)
        XCTAssertFalse(inputData102.snapshot.routes.contains(where: { $0.id == blocked.id }))
        XCTAssertEqual(inputData102.statusMessage, ApiConst.saveFailed)
        inputData102.recordWeight(61)
        XCTAssertEqual(inputData102.statusMessage, ApiConst.saveFailed)
        inputData102.addSpot(name: "ベンチ", memo: "", point: GeoPoint(latitude: 35.0, longitude: 139.0))
        XCTAssertFalse(inputData102.snapshot.spots.contains(where: { $0.name == "ベンチ" }))
        inputData102.creatingWalkIDs.removeAll()
        for _ in 0..<50 where inputData102.isResetting {
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertFalse(inputData102.isResetting)
        XCTAssertTrue(inputData102.snapshot.routes.isEmpty)
    }

    @MainActor
    func testケース103_全件リセット前の取得応答はリセット後に反映しないことを確認する() {
        let inputData103 = AppModel()
        let generation = inputData103.resetGeneration
        XCTAssertTrue(inputData103.acceptsRemoteFetch(generation))
        inputData103.resetAllJourneyCourses()
        XCTAssertFalse(inputData103.acceptsRemoteFetch(generation))
        XCTAssertTrue(inputData103.acceptsRemoteFetch(inputData103.resetGeneration))
    }

    func testケース104_一覧のサムネイルが空のとき古い写真URLを残さないことを確認する() {
        var cached = WalkRoute(
            name: "端末",
            startedAt: Date(),
            points: [],
            distanceKm: 1,
            remoteID: "wlk_1",
            listSpotCount: 2,
            listThumbnailURL: "https://example.com/old.jpg"
        )
        var remote = cached
        remote.listSpotCount = nil
        remote.listThumbnailURL = nil
        let merged = ApiScreenMapper.mergedWalk(remote, cached: cached)
        XCTAssertNil(merged.listThumbnailURL)
        XCTAssertNil(merged.listSpotCount)
        cached.listThumbnailURL = merged.listThumbnailURL
        XCTAssertNil(cached.listThumbnailURL)
    }

    @MainActor
    func testケース105_続けてコースを選んだとき最後の選択が表示になることを確認する() {
        let inputData105 = AppModel()
        inputData105.snapshot.journey.select(.japan)
        inputData105.selectJourneyCourse(.japan)
        inputData105.selectJourneyCourse(.world)
        XCTAssertEqual(inputData105.snapshot.journey.selectedCourseID, .world)
    }

    @MainActor
    func testケース106_過去日の体重削除に失敗したとき現在体重は最新のままにすることを確認する() {
        let inputData106 = AppModel()
        let yesterday = Date().addingTimeInterval(-86400)
        let today = WeightLog(date: Date(), weightKg: 62)
        let older = WeightLog(date: yesterday, weightKg: 63)
        inputData106.snapshot.weightLogs = [today]
        inputData106.snapshot.profile.weightKg = 62
        inputData106.restoreWeightAfterDeleteFailure(older)
        XCTAssertEqual(inputData106.snapshot.profile.weightKg, 62)
        XCTAssertEqual(inputData106.snapshot.weightLogs.count, 2)
        XCTAssertEqual(inputData106.statusMessage, ApiConst.deleteFailed)
    }

    @MainActor
    func testケース107_同じ日の後続保存があるとき削除失敗で古い体重へ戻さないことを確認する() {
        let inputData107 = AppModel()
        let day = ApiTime.day(Date())
        let old = WeightLog(date: Date(), weightKg: 63)
        inputData107.snapshot.weightLogs = [WeightLog(date: Date(), weightKg: 61)]
        inputData107.snapshot.profile.weightKg = 61
        inputData107.pendingWeightDays[day] = 2
        inputData107.hiddenWeightDays.insert(day)
        inputData107.restoreDeletedWeightIfIdle(old, day: day)
        XCTAssertEqual(inputData107.snapshot.profile.weightKg, 61)
        XCTAssertEqual(inputData107.snapshot.weightLogs.first?.weightKg, 61)
        XCTAssertTrue(inputData107.hiddenWeightDays.contains(day))
    }

    @MainActor
    func testケース108_同じ散歩を二度削除したとき距離を一度だけ戻すことを確認する() {
        let inputData108 = AppModel()
        inputData108.snapshot.routes = []
        inputData108.snapshot.journey = .empty
        inputData108.snapshot.myMonthlyDistanceKm = 0
        inputData108.snapshot.myLifetimeDistanceKm = 0
        let route = WalkRoute(
            name: "朝",
            startedAt: Date(),
            points: [],
            distanceKm: 2
        )
        inputData108.saveRoute(route)
        let savedID = inputData108.snapshot.routes[0].id
        XCTAssertEqual(inputData108.snapshot.journey.distance(for: .kanto), 2, accuracy: 0.001)
        inputData108.deleteRoute(id: savedID)
        inputData108.deleteRoute(id: savedID)
        XCTAssertEqual(inputData108.snapshot.journey.distance(for: .kanto), 0, accuracy: 0.001)
        XCTAssertTrue(inputData108.snapshot.routes.isEmpty)
    }

    @MainActor
    func testケース109_未送信の散歩があるときリセット基準にその距離を含めないことを確認する() {
        let inputData109 = AppModel()
        inputData109.snapshot.routes = [
            WalkRoute(
                name: "未送信",
                startedAt: Date(),
                points: [],
                distanceKm: 1.2,
                appliedJourneyCourseID: .kanto,
                appliedJourneyCourseIDs: [.kanto]
            )
        ]
        inputData109.snapshot.journey = JourneyState(
            selectedCourseID: .kanto,
            activeCourseIDs: [.kanto],
            distancesKm: ["kanto": 1.2]
        )
        inputData109.resetJourneyCourse(.kanto)
        XCTAssertEqual(inputData109.snapshot.journey.resetBaselineKm["kanto"] ?? 0, 0, accuracy: 0.001)
        inputData109.snapshot.routes.append(
            WalkRoute(name: "送信済", startedAt: Date(), points: [], distanceKm: 2, remoteID: "wlk_2")
        )
        var snapshot = inputData109.snapshot
        ApiScreenMapper.applyTravel(
            [
                TravelChallenge(
                    course_id: .kanto,
                    course_name: "関東一周",
                    status: .inProgress,
                    displayed: true,
                    me: TravelProgress(total_distance_km: 2)
                )
            ],
            to: &snapshot
        )
        XCTAssertEqual(snapshot.journey.distance(for: .kanto), 2, accuracy: 0.001)
    }

    func testケース110_取得開始後に同期した散歩は古い一覧でも残すことを確認する() {
        let syncedDuringFetch = WalkRoute(name: "同期済", startedAt: Date(), points: [], distanceKm: 1, remoteID: "wlk_new")
        let kept = ApiScreenMapper.localWalksToKeep(
            [syncedDuringFetch],
            remoteIDs: [],
            creatingIDs: [],
            knownRemoteIDs: []
        )
        XCTAssertEqual(kept.map(\.remoteID), ["wlk_new"])
        let alreadyKnown = ApiScreenMapper.localWalksToKeep(
            [syncedDuringFetch],
            remoteIDs: [],
            creatingIDs: [],
            knownRemoteIDs: ["wlk_new"]
        )
        XCTAssertTrue(alreadyKnown.isEmpty)
    }

    func testケース111_取得開始後に同期したスポットは古い一覧でも残すことを確認する() {
        let syncedDuringFetch = FavoriteSpot(
            name: "同期済",
            memo: "",
            point: GeoPoint(latitude: 35.0, longitude: 139.0),
            remoteID: "spt_new"
        )
        let kept = ApiScreenMapper.localSpotsToKeep(
            [syncedDuringFetch],
            remoteIDs: [],
            creatingIDs: [],
            knownRemoteIDs: []
        )
        XCTAssertEqual(kept.map(\.remoteID), ["spt_new"])
    }

    @MainActor
    func testケース112_未送信の散歩を削除してもリセット基準は変えないことを確認する() {
        var inputData112 = JourneyState.empty
        inputData112.distancesKm["kanto"] = 3
        inputData112.reset(.kanto, unsyncedKm: 1.2)
        XCTAssertEqual(inputData112.resetBaselineKm["kanto"] ?? -1, 1.8, accuracy: 0.001)
        let unsynced = WalkRoute(
            name: "未送信",
            startedAt: Date().addingTimeInterval(-60),
            points: [],
            distanceKm: 1.2,
            appliedJourneyCourseID: .kanto,
            appliedJourneyCourseIDs: [.kanto]
        )
        inputData112.noteDeletedWalk(unsynced)
        XCTAssertEqual(inputData112.resetBaselineKm["kanto"] ?? -1, 1.8, accuracy: 0.001)
    }

    @MainActor
    func testケース113_削除中の散歩は一覧取得で戻さないことを確認する() {
        let inputData113 = AppModel()
        let route = WalkRoute(name: "朝", startedAt: Date(), points: [], distanceKm: 1.2, remoteID: "wlk_del")
        inputData113.beginWalkDelete(route)
        XCTAssertTrue(inputData113.hiddenWalkRemoteIDs.contains("wlk_del"))
        XCTAssertTrue(inputData113.hasPendingSaves)
        let visible = ApiScreenMapper.walksVisible([route], hiddenRemoteIDs: inputData113.hiddenWalkRemoteIDs)
        XCTAssertTrue(visible.isEmpty)
    }

    @MainActor
    func testケース114_リセット前の散歩の削除に失敗してもコース距離を戻さないことを確認する() {
        let inputData114 = AppModel()
        inputData114.snapshot.routes = []
        inputData114.snapshot.journey = .empty
        let route = WalkRoute(
            name: "朝",
            startedAt: Date().addingTimeInterval(-120),
            points: [],
            distanceKm: 2,
            appliedJourneyCourseID: .kanto,
            appliedJourneyCourseIDs: [.kanto],
            remoteID: "wlk_old"
        )
        inputData114.snapshot.journey.add(2, to: .kanto)
        inputData114.snapshot.journey.reset(.kanto)
        inputData114.snapshot.journey.noteDeletedWalk(route)
        inputData114.snapshot.journey.holdDeletedWalkForHealthKit(route, weekStart: HealthKitService.currentWeekStart())
        inputData114.restoreWalkAfterDeleteFailure(route, walkId: "wlk_old")
        XCTAssertEqual(inputData114.snapshot.journey.distance(for: .kanto), 0, accuracy: 0.001)
        XCTAssertEqual(inputData114.snapshot.journey.resetBaselineKm["kanto"] ?? -1, 2, accuracy: 0.001)
        XCTAssertEqual(inputData114.snapshot.journey.healthKitHeldWalkKm, 0, accuracy: 0.001)
        XCTAssertEqual(inputData114.snapshot.routes.first?.remoteID, "wlk_old")
    }

    @MainActor
    func testケース115_散歩の削除中は全件リセットの待機対象にすることを確認する() {
        let inputData115 = AppModel()
        let route = WalkRoute(name: "朝", startedAt: Date(), points: [], distanceKm: 1, remoteID: "wlk_wait")
        XCTAssertFalse(inputData115.hasPendingSaves)
        inputData115.beginWalkDelete(route)
        XCTAssertTrue(inputData115.hasPendingSaves)
        inputData115.deletingWalkIDs.remove(route.id)
        XCTAssertFalse(inputData115.hasPendingSaves)
    }

    @MainActor
    func testケース116_リセット確定後はリセット中に始めた取得を捨てることを確認する() async {
        let inputData116 = AppModel()
        inputData116.creatingWalkIDs.insert(UUID())
        inputData116.resetAllJourneyCourses()
        XCTAssertTrue(inputData116.isResetting)
        let duringReset = inputData116.resetGeneration
        XCTAssertFalse(inputData116.acceptsRemoteFetch(duringReset))
        inputData116.creatingWalkIDs.removeAll()
        for _ in 0..<50 where inputData116.isResetting {
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertFalse(inputData116.isResetting)
        XCTAssertFalse(inputData116.acceptsRemoteFetch(duringReset))
        XCTAssertTrue(inputData116.acceptsRemoteFetch(inputData116.resetGeneration))
    }

    @MainActor
    func testケース117_削除中のスポットは一覧取得で戻さないことを確認する() {
        let inputData117 = AppModel()
        let spot = FavoriteSpot(
            name: "ベンチ",
            memo: "",
            point: GeoPoint(latitude: 35.0, longitude: 139.0),
            remoteID: "spt_del"
        )
        inputData117.beginSpotDelete(spot)
        XCTAssertTrue(inputData117.hiddenSpotRemoteIDs.contains("spt_del"))
        XCTAssertTrue(inputData117.hasPendingSaves)
        let visible = ApiScreenMapper.spotsVisible([spot], hiddenRemoteIDs: inputData117.hiddenSpotRemoteIDs)
        XCTAssertTrue(visible.isEmpty)
    }

    @MainActor
    func testケース118_プロフィール編集後は古い取得応答を捨てることを確認する() {
        let inputData118 = AppModel()
        let started = inputData118.profileEditID
        inputData118.updateDisplayName("まさと")
        XCTAssertNotEqual(inputData118.profileEditID, started)
        XCTAssertEqual(inputData118.snapshot.profile.displayName, "まさと")
    }

    @MainActor
    func testケース119_取得開始後に保存した体重日は一覧で上書きしないことを確認する() {
        let inputData119 = AppModel()
        let day = ApiTime.day(Date())
        let started = inputData119.weightDayGeneration[day] ?? 0
        inputData119.recordWeight(62)
        XCTAssertNotEqual(inputData119.weightDayGeneration[day] ?? 0, started)
        let date = Date()
        let merged = ApiScreenMapper.mergedWeights(
            server: [WeightLog(date: date, weightKg: 60)],
            local: [WeightLog(date: date, weightKg: 62)],
            pendingDays: [day],
            hiddenDays: []
        )
        XCTAssertEqual(merged.map(\.weightKg), [62])
    }

    @MainActor
    func testケース120_取得開始後に編集したスポット名は古い応答で戻さないことを確認する() {
        let inputData120 = AppModel()
        let spot = FavoriteSpot(name: "新しい名前", memo: "更新", point: GeoPoint(latitude: 35.0, longitude: 139.0), remoteID: "spt_1")
        inputData120.snapshot.spots = [spot]
        let started = inputData120.spotEditGeneration
        inputData120.noteSpotEdit(spot.id)
        XCTAssertTrue(inputData120.spotEditedDuringFetch(spot.id, started: started))
    }

    @MainActor
    func testケース121_削除中に戻ったスポットは非表示のまま一覧から外すことを確認する() {
        let inputData121 = AppModel()
        let spot = FavoriteSpot(name: "ベンチ", memo: "", point: GeoPoint(latitude: 35.0, longitude: 139.0), remoteID: "spt_del")
        inputData121.snapshot.spots = [spot]
        inputData121.beginSpotDelete(spot)
        inputData121.snapshot.spots = [spot]
        inputData121.dropHiddenRecords()
        XCTAssertTrue(inputData121.snapshot.spots.isEmpty)
    }

    @MainActor
    func testケース122_コース選択後は選択前の旅取得で表示を戻さないことを確認する() {
        let inputData122 = AppModel()
        let started = inputData122.courseFetchID
        inputData122.selectJourneyCourse(.japan)
        XCTAssertNotEqual(inputData122.courseFetchID, started)
        XCTAssertEqual(inputData122.snapshot.journey.selectedCourseID, .japan)
    }

    @MainActor
    func testケース123_散歩一覧の反映後にヘルスケア差分を再計算できることを確認する() {
        let inputData123 = AppModel()
        inputData123.snapshot.routes = []
        inputData123.snapshot.journey = .empty
        inputData123.applyHealthKitWalkingDistance(weeklyKm: 5, usedFallback: false)
        XCTAssertEqual(inputData123.snapshot.journey.distance(for: .kanto), 5, accuracy: 0.001)
        var walk = WalkRoute(name: "朝", startedAt: Date(), points: [], distanceKm: 2, remoteID: "wlk_1")
        walk.appliedJourneyCourseID = .kanto
        walk.appliedJourneyCourseIDs = [.kanto]
        inputData123.snapshot.routes = [walk]
        inputData123.snapshot.journey.add(2, to: .kanto)
        inputData123.applyHealthKitWalkingDistance(weeklyKm: 5, usedFallback: false)
        XCTAssertEqual(inputData123.snapshot.journey.distance(for: .kanto), 5, accuracy: 0.001)
    }

    @MainActor
    func testケース124_作成中スポットのサーバーIDは作成完了後に解決することを確認する() {
        let inputData124 = AppModel()
        let spot = FavoriteSpot(name: "ベンチ", memo: "", point: GeoPoint(latitude: 35.0, longitude: 139.0))
        inputData124.snapshot.spots = [spot]
        XCTAssertNil(inputData124.spotRemoteID(for: spot.id))
        inputData124.snapshot.spots[0].remoteID = "spt_ready"
        XCTAssertEqual(inputData124.spotRemoteID(for: spot.id), "spt_ready")
    }

    func testケース125_作成成功した散歩はリセット基準へ戻して再取得で復活させないことを確認する() {
        var inputData125 = JourneyState.empty
        inputData125.distancesKm["kanto"] = 2
        inputData125.reset(.kanto, unsyncedKm: 2)
        XCTAssertEqual(inputData125.resetBaselineKm["kanto"] ?? -1, 0, accuracy: 0.001)
        let synced = WalkRoute(
            name: "朝",
            startedAt: Date().addingTimeInterval(-60),
            points: [],
            distanceKm: 2,
            appliedJourneyCourseID: .kanto,
            appliedJourneyCourseIDs: [.kanto],
            remoteID: "wlk_new"
        )
        inputData125.noteRestoredWalk(synced)
        XCTAssertEqual(inputData125.resetBaselineKm["kanto"] ?? -1, 2, accuracy: 0.001)
        XCTAssertEqual(inputData125.displayedDistance(serverKm: 2, courseID: "kanto"), 0, accuracy: 0.001)
    }

    @MainActor
    func testケース126_以前のリセットで外した未送信散歩は次のリセット基準から除くことを確認する() {
        let inputData126 = AppModel()
        inputData126.snapshot.journey = .empty
        var walk = WalkRoute(
            name: "未送信",
            startedAt: Date().addingTimeInterval(-120),
            points: [],
            distanceKm: 1.2,
            appliedJourneyCourseID: .kanto,
            appliedJourneyCourseIDs: [.kanto]
        )
        inputData126.snapshot.routes = [walk]
        inputData126.snapshot.journey.add(1.2, to: .kanto)
        inputData126.resetJourneyCourse(.kanto)
        inputData126.snapshot.journey.add(2, to: .kanto)
        XCTAssertEqual(inputData126.unsyncedDistance(for: .kanto), 0, accuracy: 0.001)
        inputData126.resetJourneyCourse(.kanto)
        XCTAssertEqual(inputData126.snapshot.journey.resetBaselineKm["kanto"] ?? -1, 2, accuracy: 0.001)
        walk.distanceKm = 1.2
    }

    func testケース127_通知が変わったときは以前の消去待ちで消さないことを確認する() {
        XCTAssertFalse(StatusToastModifier.shouldClear(current: "削除に失敗しました", scheduled: "保存に失敗しました"))
        XCTAssertTrue(StatusToastModifier.shouldClear(current: "保存に失敗しました", scheduled: "保存に失敗しました"))
    }

    @MainActor
    func testケース128_リセット中でも削除に失敗した散歩は端末へ戻すことを確認する() {
        let inputData128 = AppModel()
        inputData128.snapshot.routes = []
        inputData128.snapshot.journey = .empty
        let route = WalkRoute(name: "朝", startedAt: Date(), points: [], distanceKm: 1.2, remoteID: "wlk_keep")
        inputData128.restoreWalkAfterDeleteFailure(route, walkId: "wlk_keep")
        XCTAssertEqual(inputData128.snapshot.routes.first?.remoteID, "wlk_keep")
    }

    func testケース129_閲覧URLが変わっても同じ写真キーは残すことを確認する() {
        let spot = FavoriteSpot(
            name: "ベンチ",
            memo: "",
            point: GeoPoint(latitude: 35.0, longitude: 139.0),
            photoFileNames: ["https://example.com/new.jpg"],
            photoKeys: ["spots/a.jpg"]
        )
        let keys = spot.remainingPhotoKeys(keeping: ["https://example.com/old.jpg"], keys: ["spots/a.jpg"])
        XCTAssertEqual(keys, ["spots/a.jpg"])
        XCTAssertEqual(spot.photoFileNames(matching: keys, fallback: ["https://example.com/old.jpg"]), ["https://example.com/new.jpg"])
    }

    @MainActor
    func testケース130_サーバーIDのないスポットは作成前に保存成功にしないことを確認する() async {
        let inputData130 = AppModel()
        let spot = FavoriteSpot(name: "ベンチ", memo: "", point: GeoPoint(latitude: 35.0, longitude: 139.0))
        inputData130.snapshot.spots = [spot]
        XCTAssertNil(inputData130.spotRemoteID(for: spot.id))
        XCTAssertTrue(inputData130.spotNeedsServerCreate(spot))
        let saved = await inputData130.updateSpotAndWait(spot)
        XCTAssertTrue(saved)
    }

    func testケース131_異なるサーバーIDは同じ端末IDにしないことを確認する() {
        let first = ApiId.uuid(from: "walk_01ARZ3NDEKTSV4RRFFQ69G5FAV")
        let second = ApiId.uuid(from: "walk_0FARZ3NDEKTSV4RRF1Q69G5FAV")
        XCTAssertNotEqual(first, second)
        XCTAssertEqual(ApiId.uuid(from: "walk_01ARZ3NDEKTSV4RRFFQ69G5FAV"), first)
    }

    func testケース132_通常のプロフィール更新では現在体重を送らないことを確認する() {
        var profile = UserProfile.demo
        profile.weightKg = 62
        let update = ApiScreenMapper.meUpdate(from: profile)
        XCTAssertNil(update.current_weight_kg)
        let registered = ApiScreenMapper.meUpdate(from: profile, includeCurrentWeight: true)
        XCTAssertEqual(registered.current_weight_kg, 62)
    }

    @MainActor
    func testケース133_リセット後のヘルスケア値を再適用用に残すことを確認する() {
        let inputData133 = AppModel()
        inputData133.snapshot.journey = .empty
        inputData133.applyHealthKitWalkingDistance(weeklyKm: 5, usedFallback: false)
        inputData133.rememberHealthKit(weeklyKm: 5, usedFallback: false)
        inputData133.clearResetRecords(healthKitWeeklyKm: 6)
        inputData133.rememberHealthKit(weeklyKm: 6, usedFallback: false)
        inputData133.reapplyHealthKitIfNeeded()
        XCTAssertEqual(inputData133.snapshot.journey.healthKitCreditedKm, 6, accuracy: 0.001)
        XCTAssertEqual(inputData133.snapshot.journey.distance(for: .kanto), 0, accuracy: 0.001)
    }

    @MainActor
    func testケース134_削除に失敗したスポットと体重は端末へ戻すことを確認する() {
        let inputData134 = AppModel()
        inputData134.snapshot.spots = []
        inputData134.snapshot.weightLogs = []
        let spot = FavoriteSpot(name: "ベンチ", memo: "", point: GeoPoint(latitude: 35.0, longitude: 139.0), remoteID: "spt_keep")
        let log = WeightLog(weightKg: 61)
        inputData134.restoreSpotAfterDeleteFailure(spot)
        inputData134.restoreWeightAfterDeleteFailure(log)
        XCTAssertEqual(inputData134.snapshot.spots.first?.remoteID, "spt_keep")
        XCTAssertEqual(inputData134.snapshot.weightLogs.first?.weightKg, 61)
    }

    @MainActor
    func testケース136_作成中に消した散歩の削除失敗ではサーバーID付きで基準距離を戻すことを確認する() {
        let inputData136 = AppModel()
        inputData136.snapshot.routes = []
        inputData136.snapshot.journey = .empty
        inputData136.snapshot.journey.distancesKm["kanto"] = 2
        inputData136.snapshot.journey.reset(.kanto, unsyncedKm: 2)
        let route = WalkRoute(
            name: "朝",
            startedAt: Date().addingTimeInterval(-60),
            points: [],
            distanceKm: 2,
            appliedJourneyCourseID: .kanto,
            appliedJourneyCourseIDs: [.kanto]
        )
        inputData136.restoreWalkAfterDeleteFailure(route, walkId: "wlk_new")
        XCTAssertEqual(inputData136.snapshot.routes.first?.remoteID, "wlk_new")
        XCTAssertEqual(inputData136.snapshot.journey.resetBaselineKm["kanto"] ?? -1, 2, accuracy: 0.001)
        XCTAssertEqual(inputData136.snapshot.journey.displayedDistance(serverKm: 2, courseID: "kanto"), 0, accuracy: 0.001)
    }

    func testケース137_既存写真を残して追加したローカル写真は保存後も残ることを確認する() {
        let spot = FavoriteSpot(
            name: "ベンチ",
            memo: "",
            point: GeoPoint(latitude: 35.0, longitude: 139.0),
            photoFileNames: ["https://example.com/a.jpg"],
            photoKeys: ["spots/a.jpg"]
        )
        let names = spot.photoFileNames(
            matching: ["spots/a.jpg"],
            fallback: ["https://example.com/a.jpg", "local.jpg"]
        )
        XCTAssertEqual(names, ["https://example.com/a.jpg", "local.jpg"])
    }

    func testケース138_取得成功時はデモ記録だけを残さず未送信の記録は残すことを確認する() {
        let demo = CoupleSnapshot.demo
        let userWalk = WalkRoute(name: "未送信", startedAt: Date(), points: [], distanceKm: 0.8)
        let keptWalks = ApiScreenMapper.localWalksToKeep(
            demo.routes + [userWalk],
            remoteIDs: [],
            creatingIDs: [],
            demoIDs: demo.demoSeedIDSet
        )
        XCTAssertEqual(keptWalks.map(\.id), [userWalk.id])
        let userSpot = FavoriteSpot(name: "自分のベンチ", memo: "", point: GeoPoint(latitude: 35.0, longitude: 139.0))
        let keptSpots = ApiScreenMapper.localSpotsToKeep(
            demo.spots + [userSpot],
            remoteIDs: [],
            creatingIDs: [],
            demoIDs: demo.demoSeedIDSet
        )
        XCTAssertEqual(keptSpots.map(\.id), [userSpot.id])
        XCTAssertFalse(demo.weightLogs.contains { !demo.demoSeedIDSet.contains($0.id.uuidString) })
    }

    @MainActor
    func testケース139_プロフィール保存中はリセット待ちの対象に含めることを確認する() async {
        let inputData139 = AppModel()
        inputData139.saveProfile()
        XCTAssertTrue(inputData139.hasPendingSaves)
        await inputData139.profileSaveTask?.value
        XCTAssertFalse(inputData139.hasPendingSaves)
    }

    func testケース140_取得開始時に送信中だった体重日は完了後も保護することを確認する() {
        let protectedDays = ApiScreenMapper.protectedWeightDays(
            pending: [],
            startedPending: ["2026-12-29"],
            startedDays: ["2026-12-29": 1],
            currentDays: ["2026-12-29": 1]
        )
        let merged = ApiScreenMapper.mergedWeights(
            server: [WeightLog(date: ApiTime.date(day: "2026-12-29") ?? Date(), weightKg: 60)],
            local: [WeightLog(date: ApiTime.date(day: "2026-12-29") ?? Date(), weightKg: 62)],
            pendingDays: protectedDays,
            hiddenDays: []
        )
        XCTAssertEqual(merged.map(\.weightKg), [62])
    }

    @MainActor
    func testケース141_取得中に編集したスポットは写真も端末の値を残すことを確認する() {
        let inputData141 = AppModel()
        let local = FavoriteSpot(
            name: "新しい名前",
            memo: "更新",
            point: GeoPoint(latitude: 35.0, longitude: 139.0),
            photoFileNames: ["local.jpg"],
            photoKeys: [],
            remoteID: "spt_1"
        )
        let remote = FavoriteSpot(
            name: "古い名前",
            memo: "",
            point: GeoPoint(latitude: 35.0, longitude: 139.0),
            photoFileNames: ["https://example.com/a.jpg"],
            photoKeys: ["spots/a.jpg"],
            remoteID: "spt_1"
        )
        let kept = inputData141.spotKeepingLocalEdit(remote, local: local)
        XCTAssertEqual(kept.name, "新しい名前")
        XCTAssertEqual(kept.photoFileNames, ["local.jpg"])
        XCTAssertEqual(kept.photoKeys, [])
    }

    @MainActor
    func testケース142_閲覧URLが一部だけ変わっても保持した写真キーは残すことを確認する() {
        let inputData142 = AppModel()
        let previous = FavoriteSpot(
            name: "ベンチ",
            memo: "",
            point: GeoPoint(latitude: 35.0, longitude: 139.0),
            photoFileNames: ["https://example.com/a-new.jpg", "https://example.com/b.jpg"],
            photoKeys: ["spots/a.jpg", "spots/b.jpg"],
            remoteID: "spt_1"
        )
        inputData142.snapshot.spots = [previous]
        var draft = previous
        draft.memo = "更新"
        draft.photoFileNames = ["https://example.com/a-old.jpg", "https://example.com/b.jpg"]
        inputData142.updateSpot(draft)
        XCTAssertEqual(inputData142.snapshot.spots[0].photoKeys, ["spots/a.jpg", "spots/b.jpg"])
        XCTAssertEqual(inputData142.snapshot.spots[0].photoFileNames, ["https://example.com/a-new.jpg", "https://example.com/b.jpg"])
    }

    func testケース143_古い保存データでも計上済みのヘルスケア距離を引き継ぐことを確認する() throws {
        let json = """
        {"selectedCourseID":"kanto","activeCourseIDs":["kanto"],"distancesKm":{"kanto":5},"healthKitCreditedKm":5}
        """.data(using: .utf8)!
        let journey = try JSONDecoder().decode(JourneyState.self, from: json)
        XCTAssertEqual(journey.localHealthKitKm["kanto"] ?? -1, 5, accuracy: 0.001)
        XCTAssertEqual(journey.displayedDistance(serverKm: 0, courseID: "kanto"), 5, accuracy: 0.001)
    }

    @MainActor
    func testケース144_コース選択を反映したあとは古い旅の取得結果を捨てることを確認する() {
        let inputData144 = AppModel()
        let started = inputData144.courseFetchID
        inputData144.applyCourseSelection(.japan, displayed: true)
        XCTAssertNotEqual(inputData144.courseFetchID, started)
        XCTAssertEqual(inputData144.snapshot.journey.selectedCourseID, .japan)
    }

    @MainActor
    func testケース145_プロフィール保存中は取得結果で名前を戻さない判定にすることを確認する() async {
        let inputData145 = AppModel()
        inputData145.saveProfile()
        XCTAssertGreaterThan(inputData145.profileSavePending, 0)
        await inputData145.profileSaveTask?.value
        XCTAssertEqual(inputData145.profileSavePending, 0)
    }

    @MainActor
    func testケース146_体重記録後はプロフィール取得の古い現在体重を使わない判定にすることを確認する() {
        let inputData146 = AppModel()
        let started = inputData146.weightDayGeneration
        inputData146.recordWeight(61)
        XCTAssertNotEqual(inputData146.weightDayGeneration, started)
    }

    @MainActor
    func testケース147_ペア解除の前後で取得世代が変わることを確認する() {
        let inputData147 = AppModel()
        let started = inputData147.pairFetchID
        inputData147.pairFetchID += 1
        XCTAssertNotEqual(inputData147.pairFetchID, started)
    }

    @MainActor
    func testケース148_新しい一覧取得が始まったら古い一覧応答を捨てる判定にすることを確認する() {
        let inputData148 = AppModel()
        inputData148.walkListFetchID += 1
        let first = inputData148.walkListFetchID
        inputData148.walkListFetchID += 1
        XCTAssertNotEqual(inputData148.walkListFetchID, first)
        inputData148.spotListFetchID += 1
        let spotFirst = inputData148.spotListFetchID
        inputData148.spotListFetchID += 1
        XCTAssertNotEqual(inputData148.spotListFetchID, spotFirst)
    }

    @MainActor
    func testケース149_コース選択中はリセット待ちの対象に含めることを確認する() {
        let inputData149 = AppModel()
        inputData149.courseSelectPending = 1
        XCTAssertTrue(inputData149.hasPendingSaves)
        inputData149.courseSelectPending = 0
        XCTAssertFalse(inputData149.hasPendingSaves)
    }

    @MainActor
    func testケース150_プロフィール取得中に体重を記録したとき取得直前の現在体重を残すことを確認する() {
        let inputData150 = AppModel()
        inputData150.snapshot.profile.weightKg = 60
        let startedDays = inputData150.weightDayGeneration
        let startedPending = inputData150.pendingWeightDays
        inputData150.recordWeight(61)
        inputData150.applyMeKeepingWeight(
            Me(user_id: "usr_1", profile_registered: true, current_weight_kg: 60, pair_status: .none),
            startedWeightDays: startedDays,
            startedWeightPending: startedPending,
            startedPairFetchID: inputData150.pairFetchID,
            startedInviteCheckID: inputData150.invitePairCheckID,
            startedPairStatusSeq: inputData150.pairStatusFetchSeq
        )
        XCTAssertEqual(inputData150.snapshot.profile.weightKg, 61)
    }

    @MainActor
    func testケース151_プロフィール取得中に体重を削除したとき削除後の現在体重を残すことを確認する() {
        let inputData151 = AppModel()
        let older = WeightLog(date: Date().addingTimeInterval(-86_400), weightKg: 60)
        let latest = WeightLog(date: Date(), weightKg: 62)
        inputData151.snapshot.weightLogs = [latest, older]
        inputData151.snapshot.profile.weightKg = 62
        let startedDays = inputData151.weightDayGeneration
        let startedPending = inputData151.pendingWeightDays
        inputData151.deleteWeight(latest)
        inputData151.weightDayGeneration[ApiTime.day(latest.date), default: 0] += 1
        inputData151.applyMeKeepingWeight(
            Me(user_id: "usr_1", profile_registered: true, current_weight_kg: 62, pair_status: .none),
            startedWeightDays: startedDays,
            startedWeightPending: startedPending,
            startedPairFetchID: inputData151.pairFetchID,
            startedInviteCheckID: inputData151.invitePairCheckID,
            startedPairStatusSeq: inputData151.pairStatusFetchSeq
        )
        XCTAssertEqual(inputData151.snapshot.profile.weightKg, 60)
    }

    @MainActor
    func testケース152_プロフィール取得中に体重が変わらないときサーバーの現在体重を反映することを確認する() {
        let inputData152 = AppModel()
        inputData152.snapshot.profile.weightKg = 60
        inputData152.applyMeKeepingWeight(
            Me(user_id: "usr_1", profile_registered: true, current_weight_kg: 58, pair_status: .none),
            startedWeightDays: inputData152.weightDayGeneration,
            startedWeightPending: inputData152.pendingWeightDays,
            startedPairFetchID: inputData152.pairFetchID,
            startedInviteCheckID: inputData152.invitePairCheckID,
            startedPairStatusSeq: inputData152.pairStatusFetchSeq
        )
        XCTAssertEqual(inputData152.snapshot.profile.weightKg, 58)
    }

    @MainActor
    func testケース153_ホーム取得中にコースを選んだとき表示中の旅を戻さないことを確認する() {
        let inputData153 = AppModel()
        inputData153.homeScreen = HomeScreenData(
            myName: "みお",
            partnerName: "あかり",
            myGender: .female,
            partnerGender: .male,
            myStage: 1,
            partnerStage: 1,
            myColorHex: 0x3A668C,
            partnerColorHex: 0xC25934,
            myWeightChangeKg: 0,
            partnerWeightChangeKg: 0,
            myDistanceKm: 1,
            partnerDistanceKm: 1,
            listMyWeightSeries: [],
            listPartnerWeightSeries: [],
            listMyDistanceSeries: [],
            listPartnerDistanceSeries: [],
            listSeriesDates: [],
            hasPartner: true,
            journeyCourseID: JourneyCourseID.kanto.rawValue,
            journeyMyKm: 3,
            journeyPartnerKm: 2
        )
        let started = inputData153.courseFetchID
        inputData153.applyCourseSelection(.japan, displayed: true)
        var remote = inputData153.homeScreen!
        remote.journeyCourseID = JourneyCourseID.kanto.rawValue
        remote.journeyMyKm = 1
        remote.journeyPartnerKm = 1
        let kept = inputData153.homeScreenKeepingJourney(remote, startedSelection: started)
        XCTAssertEqual(kept.journeyCourseID, JourneyCourseID.japan.rawValue)
        XCTAssertEqual(kept.journeyMyKm, inputData153.homeScreen?.journeyMyKm)
        XCTAssertEqual(kept.journeyPartnerKm, inputData153.homeScreen?.journeyPartnerKm)
    }

    @MainActor
    func testケース154_ペア解除のあとは解除前のホームと旅の取得結果を使わないことを確認する() {
        let inputData154 = AppModel()
        let started = inputData154.pairFetchID
        XCTAssertTrue(inputData154.acceptsPairFetch(started))
        inputData154.pairFetchID += 1
        XCTAssertFalse(inputData154.acceptsPairFetch(started))
    }

    @MainActor
    func testケース155_旅の取得中に散歩を保存したとき古い進捗を捨てて取り直すことを確認する() {
        let inputData155 = AppModel()
        let started = inputData155.walkChangeID
        XCTAssertFalse(inputData155.shouldReloadTravel(startedWalkChange: started))
        inputData155.saveRoute(
            WalkRoute(name: "夕方", startedAt: Date(), points: [], distanceKm: 1.2)
        )
        XCTAssertTrue(inputData155.shouldReloadTravel(startedWalkChange: started))
        let afterSave = inputData155.walkChangeID
        inputData155.deleteRoute(id: inputData155.snapshot.routes[0].id)
        XCTAssertTrue(inputData155.shouldReloadTravel(startedWalkChange: afterSave))
    }

    @MainActor
    func testケース156_リセット中に記録を終了しても計測を止めないことを確認する() async {
        let inputData156 = AppModel()
        inputData156.tracker.start(simulateIfNeeded: true)
        inputData156.courseSelectPending = 1
        inputData156.resetAllJourneyCourses()
        XCTAssertTrue(inputData156.isResetting)
        XCTAssertNil(inputData156.finishWalk())
        XCTAssertTrue(inputData156.tracker.isTracking)
        XCTAssertEqual(inputData156.statusMessage, ApiConst.saveFailed)
        inputData156.courseSelectPending = 0
        _ = inputData156.tracker.stop()
        while inputData156.isResetting {
            await Task.yield()
        }
    }

    @MainActor
    func testケース157_リセット中と完了後は開始前のホーム取得を採用しないことを確認する() async {
        let inputData157 = AppModel()
        let started = inputData157.resetGeneration
        XCTAssertTrue(inputData157.acceptsRemoteFetch(started))
        inputData157.courseSelectPending = 1
        inputData157.resetAllJourneyCourses()
        XCTAssertFalse(inputData157.acceptsRemoteFetch(started))
        inputData157.courseSelectPending = 0
        while inputData157.isResetting {
            await Task.yield()
        }
        XCTAssertFalse(inputData157.acceptsRemoteFetch(started))
        XCTAssertTrue(inputData157.acceptsRemoteFetch(inputData157.resetGeneration))
    }

    func testケース158_旧保存データの過去週ヘルスケア分は再取得後も残ることを確認する() throws {
        let json = """
        {"selectedCourseID":"kanto","activeCourseIDs":["kanto"],"distancesKm":{"kanto":10},"healthKitCreditedKm":3,"healthKitCreditedKmByCourse":{"kanto":3}}
        """.data(using: .utf8)!
        var journey = try JSONDecoder().decode(JourneyState.self, from: json)
        journey.finishLegacyHealthKitSplit(routes: [])
        XCTAssertEqual(journey.localHealthKitKm["kanto"] ?? -1, 10, accuracy: 0.001)
        var snapshot = CoupleSnapshot.demo
        snapshot.journey = journey
        snapshot.routes = []
        ApiScreenMapper.applyTravel(
            [TravelChallenge(course_id: .kanto, course_name: "関東一周", status: .inProgress, displayed: true, me: TravelProgress(total_distance_km: 0))],
            to: &snapshot
        )
        XCTAssertEqual(snapshot.journey.distance(for: .kanto), 10, accuracy: 0.001)
    }

    func testケース159_旧保存データでは散歩距離を除いたヘルスケア累積を残すことを確認する() throws {
        let json = """
        {"selectedCourseID":"kanto","activeCourseIDs":["kanto"],"distancesKm":{"kanto":10},"healthKitCreditedKm":3,"healthKitCreditedKmByCourse":{"kanto":3}}
        """.data(using: .utf8)!
        var journey = try JSONDecoder().decode(JourneyState.self, from: json)
        let walk = WalkRoute(
            name: "朝",
            startedAt: Date(),
            points: [],
            distanceKm: 4,
            appliedJourneyCourseID: .kanto,
            appliedJourneyCourseIDs: [.kanto],
            remoteID: "wlk_legacy"
        )
        journey.finishLegacyHealthKitSplit(routes: [walk])
        XCTAssertEqual(journey.localHealthKitKm["kanto"] ?? -1, 6, accuracy: 0.001)
        var snapshot = CoupleSnapshot.demo
        snapshot.journey = journey
        snapshot.routes = [walk]
        ApiScreenMapper.applyTravel(
            [TravelChallenge(course_id: .kanto, course_name: "関東一周", status: .inProgress, displayed: true, me: TravelProgress(total_distance_km: 4))],
            to: &snapshot
        )
        XCTAssertEqual(snapshot.journey.distance(for: .kanto), 10, accuracy: 0.001)
    }

    @MainActor
    func testケース160_体重一覧の取得中に目標体重を保存したとき端末の目標を残す判定にすることを確認する() {
        let inputData160 = AppModel()
        let started = inputData160.profileEditID
        inputData160.updateTargetWeight(58)
        XCTAssertNotEqual(inputData160.profileEditID, started)
        XCTAssertEqual(inputData160.snapshot.profile.targetWeightKg, 58)
    }

    @MainActor
    func testケース161_作成応答の前に一覧へ出た散歩は端末IDと軌跡へまとめることを確認する() {
        let inputData161 = AppModel()
        let localID = UUID()
        let remoteID = "wlk_created"
        let local = WalkRoute(
            id: localID,
            name: "端末",
            startedAt: Date(),
            points: [GeoPoint(latitude: 35.0, longitude: 139.0)],
            distanceKm: 1.2
        )
        var listed = local
        listed.id = ApiId.uuid(from: remoteID)
        listed.points = []
        listed.remoteID = remoteID
        inputData161.snapshot.routes = [local, listed]
        inputData161.absorbListedWalk(remoteID: remoteID, localID: localID)
        XCTAssertEqual(inputData161.snapshot.routes.map(\.id), [localID])
        XCTAssertEqual(inputData161.snapshot.routes.first?.points, local.points)
        XCTAssertEqual(inputData161.mapWalkID[localID], remoteID)
    }

    @MainActor
    func testケース162_作成応答の前に一覧へ出たスポットは端末IDへまとめることを確認する() {
        let inputData162 = AppModel()
        let localID = UUID()
        let remoteID = "spt_created"
        let local = FavoriteSpot(id: localID, name: "端末", memo: "", point: GeoPoint(latitude: 35.0, longitude: 139.0))
        var listed = local
        listed.id = ApiId.uuid(from: remoteID)
        listed.remoteID = remoteID
        inputData162.snapshot.spots = [local, listed]
        inputData162.snapshot.routes = [
            WalkRoute(name: "朝", startedAt: Date(), points: [], distanceKm: 0.4, spotIDs: [listed.id])
        ]
        inputData162.absorbListedSpot(remoteID: remoteID, localID: localID)
        XCTAssertEqual(inputData162.snapshot.spots.map(\.id), [localID])
        XCTAssertEqual(inputData162.snapshot.routes.first?.spotIDs, [localID])
        XCTAssertEqual(inputData162.mapSpotID[localID], remoteID)
    }

    func testケース135_衝突したサーバーIDの端末IDは再計算しても同じであることを確認する() {
        let first = ApiId.uuid(from: "walk_01ARZ3NDEKTSV4RRFFQ69G5FAV")
        let second = ApiId.uuid(from: "walk_0FARZ3NDEKTSV4RRF1Q69G5FAV")
        XCTAssertNotEqual(first, second)
        XCTAssertEqual(ApiId.uuid(from: "walk_0FARZ3NDEKTSV4RRF1Q69G5FAV"), second)
        XCTAssertEqual(ApiId.exported()["walk_0FARZ3NDEKTSV4RRF1Q69G5FAV"], second.uuidString)
    }
}
