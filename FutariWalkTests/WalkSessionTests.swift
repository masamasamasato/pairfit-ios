import XCTest
@testable import FutariWalk

final class WalkSessionTests: XCTestCase {
    func testCountdownAdvancesFromThreeAndCompletesAfterOne() {
        var countdown = WalkStartCountdown()
        countdown.begin()
        XCTAssertEqual(countdown.remaining, 3)
        XCTAssertFalse(countdown.advance())
        XCTAssertEqual(countdown.remaining, 2)
        XCTAssertFalse(countdown.advance())
        XCTAssertEqual(countdown.remaining, 1)
        XCTAssertTrue(countdown.advance())
        XCTAssertNil(countdown.remaining)
        XCTAssertFalse(countdown.isActive)
    }

    func testCountdownCancelLeavesRecordingUnstarted() {
        var countdown = WalkStartCountdown()
        countdown.begin()
        XCTAssertFalse(countdown.advance())
        countdown.cancel()
        XCTAssertNil(countdown.remaining)
        XCTAssertFalse(countdown.advance())
    }

    func testPaceTextUsesMinutesPerKilometer() {
        XCTAssertEqual(
            WalkRouteFormatting.paceText(distanceKm: 2.0, durationSeconds: 24 * 60),
            "12分00秒/km"
        )
        XCTAssertEqual(
            WalkRouteFormatting.paceText(distanceKm: 0, durationSeconds: 120),
            "—"
        )
    }

    @MainActor
    func testFinishWalkBuildsAndPersistsSummary() async throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("futariwalk-walk-summary-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }

        let sync = LocalCoupleSyncService(fileURL: url)
        let model = AppModel(sync: sync)
        model.snapshot.routes = []
        model.snapshot.spots = []

        var countdown = WalkStartCountdown()
        countdown.begin()
        XCTAssertFalse(model.tracker.isTracking)
        _ = countdown.advance()
        _ = countdown.advance()
        XCTAssertTrue(countdown.advance())
        model.tracker.start(simulateIfNeeded: true)

        try await Task.sleep(nanoseconds: 1_400_000_000)
        model.pinSpot(at: model.tracker.displayedLocation)

        let summary = try XCTUnwrap(model.finishWalk())
        XCTAssertFalse(model.tracker.isTracking)
        XCTAssertGreaterThanOrEqual(summary.route.points.count, 2)
        XCTAssertGreaterThan(summary.route.distanceKm, 0)
        XCTAssertGreaterThan(summary.route.durationSeconds, 0)
        XCTAssertEqual(summary.spots.count, 1)
        XCTAssertNotEqual(summary.paceText, "—")
        XCTAssertEqual(model.snapshot.routes.first?.id, summary.route.id)

        await model.persist()
        let reloaded = try await sync.loadSnapshot()
        XCTAssertEqual(reloaded.routes.first?.id, summary.route.id)
        XCTAssertEqual(reloaded.routes.first?.points.count, summary.route.points.count)
        XCTAssertEqual(reloaded.routes.first?.spotIDs, summary.route.spotIDs)
    }

    @MainActor
    func testCancelledCountdownDoesNotStartTracking() {
        let model = AppModel()
        var countdown = WalkStartCountdown()
        countdown.begin()
        _ = countdown.advance()
        countdown.cancel()
        XCTAssertFalse(countdown.isActive)
        XCTAssertFalse(model.tracker.isTracking)
        XCTAssertTrue(model.tracker.livePoints.isEmpty)
    }
}
