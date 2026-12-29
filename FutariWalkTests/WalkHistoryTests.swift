import XCTest
@testable import FutariWalk

final class WalkHistoryTests: XCTestCase {
    func testDemoSeedIncludesThreePastWalksAndPhotoSpot() {
        let demo = CoupleSnapshot.demo
        XCTAssertEqual(demo.routes.count, 3)
        XCTAssertEqual(demo.routes.map(\.name), [
            "皇居外苑〜丸の内",
            "隅田川テラス夕暮れ散歩",
            "代々木公園おさんぽ"
        ])
        XCTAssertEqual(demo.routes[0].spotIDs, [demo.spots[0].id])
        XCTAssertFalse(demo.spots[0].photoFileNames.isEmpty)
        XCTAssertGreaterThan(demo.routes[0].durationSeconds, 0)
    }

    func testLegacyWalkRouteWithoutSpotIDsStillLoads() throws {
        let route = WalkRoute(
            name: "旧散歩",
            startedAt: Date(timeIntervalSince1970: 1_700_000_000),
            endedAt: Date(timeIntervalSince1970: 1_700_001_800),
            points: [
                GeoPoint(latitude: 35.681236, longitude: 139.767125),
                GeoPoint(latitude: 35.682000, longitude: 139.768000)
            ],
            distanceKm: 1.24
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(route)
        var object = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        object.removeValue(forKey: "spotIDs")
        let legacy = try JSONSerialization.data(withJSONObject: object)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(WalkRoute.self, from: legacy)
        XCTAssertEqual(decoded.spotIDs, [])
        XCTAssertEqual(decoded.distanceKm, 1.24, accuracy: 0.001)
        XCTAssertEqual(decoded.durationSeconds, 1800, accuracy: 0.001)
    }

    @MainActor
    func testFinishingWalkSavesHistoryAndSurvivesReload() async throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("futariwalk-walk-history-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }

        let sync = LocalCoupleSyncService(fileURL: url)
        let model = AppModel(sync: sync)
        model.snapshot.routes = []
        model.snapshot.spots = []

        model.tracker.start(simulateIfNeeded: true)
        XCTAssertTrue(model.tracker.isTracking)
        try await Task.sleep(nanoseconds: 1_400_000_000)
        model.pinSpot(at: model.tracker.livePoints.last ?? GeoPoint(latitude: 35.681236, longitude: 139.767125))

        let route = try XCTUnwrap(model.tracker.stop())
        XCTAssertFalse(model.tracker.isTracking)
        XCTAssertGreaterThanOrEqual(route.points.count, 2)
        model.saveRoute(route)

        XCTAssertEqual(model.snapshot.routes.count, 1)
        XCTAssertEqual(model.snapshot.routes[0].spotIDs.count, 1)
        XCTAssertGreaterThan(model.snapshot.routes[0].durationSeconds, 0)

        await model.persist()
        let reloaded = try await sync.loadSnapshot()
        XCTAssertEqual(reloaded.routes.count, 1)
        XCTAssertEqual(reloaded.routes[0].id, route.id)
        XCTAssertEqual(reloaded.routes[0].spotIDs, model.snapshot.routes[0].spotIDs)
        XCTAssertEqual(reloaded.routes[0].points.count, route.points.count)

        model.deleteRoute(id: route.id)
        XCTAssertTrue(model.snapshot.routes.isEmpty)
        await model.persist()
        let afterDelete = try await sync.loadSnapshot()
        XCTAssertTrue(afterDelete.routes.isEmpty)
    }
}
