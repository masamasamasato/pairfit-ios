import XCTest
@testable import FutariWalk

final class JourneyTests: XCTestCase {
    func testCatalogHasThreeIndependentCourses() {
        XCTAssertEqual(JourneyCatalog.all.map(\.id), [.kanto, .japan, .world])
        XCTAssertEqual(JourneyCatalog.kanto.checkpoints.map(\.name), ["東京", "横浜", "鎌倉", "箱根", "日光", "水戸", "銚子", "東京"])
        XCTAssertEqual(JourneyCatalog.japan.checkpoints.map(\.name), ["東京", "名古屋", "京都", "大阪", "広島", "福岡", "金沢", "札幌", "仙台", "東京"])
        XCTAssertEqual(JourneyCatalog.world.checkpoints.map(\.name), ["東京", "ソウル", "シンガポール", "ドバイ", "パリ", "ロンドン", "ニューヨーク", "ホノルル", "東京"])
        XCTAssertEqual(JourneyCatalog.kanto.checkpoints.last?.distanceKm ?? 0, JourneyCatalog.kanto.totalKm, accuracy: 0.05)
        XCTAssertEqual(JourneyCatalog.japan.checkpoints.last?.distanceKm ?? 0, JourneyCatalog.japan.totalKm, accuracy: 0.05)
        XCTAssertEqual(JourneyCatalog.world.checkpoints.last?.distanceKm ?? 0, JourneyCatalog.world.totalKm, accuracy: 0.05)
    }

    func testBundledRoadPolylinesLoadWithMorePointsThanCheckpoints() {
        for course in [JourneyCatalog.kanto, JourneyCatalog.japan, JourneyCatalog.world] {
            XCTAssertGreaterThan(course.routePoints.count, course.checkpoints.count * 4, "\(course.id) のポリラインが不足しています")
            XCTAssertGreaterThan(course.totalKm, 0)
            XCTAssertEqual(course.checkpoints.first?.distanceKm ?? -1, 0, accuracy: 0.001)
        }
        XCTAssertGreaterThan(JourneyCatalog.kanto.routePoints.count, 400)
        XCTAssertGreaterThan(JourneyCatalog.japan.routePoints.count, 2000)
    }

    func testCheckpointDistancesFollowRouteLength() {
        let course = JourneyCatalog.kanto
        var previous = -0.001
        for checkpoint in course.checkpoints {
            XCTAssertGreaterThanOrEqual(checkpoint.distanceKm, previous)
            previous = checkpoint.distanceKm
        }
        XCTAssertGreaterThan(course.checkpoints[1].distanceKm, 20)
        XCTAssertLessThan(course.checkpoints[1].distanceKm, 50)

        let japan = JourneyCatalog.japan
        XCTAssertGreaterThan(japan.checkpoints[1].distanceKm, 300)
        XCTAssertGreaterThan(japan.totalKm, 3500)
    }

    func testCourseDistancesAreIndependent() {
        var state = JourneyState.empty
        state.add(80, to: .kanto)
        state.add(500, to: .japan)
        state.add(2000, to: .world)

        XCTAssertEqual(state.distance(for: .kanto), 80)
        XCTAssertEqual(state.distance(for: .japan), 500)
        XCTAssertEqual(state.distance(for: .world), 2000)

        state.select(.japan)
        state.add(50)
        XCTAssertEqual(state.distance(for: .japan), 550)
        XCTAssertEqual(state.distance(for: .kanto), 80)
        XCTAssertEqual(state.distance(for: .world), 2000)

        state.reset(.japan)
        XCTAssertEqual(state.distance(for: .japan), 0)
        XCTAssertEqual(state.distance(for: .kanto), 80)
        XCTAssertEqual(state.distance(for: .world), 2000)

        state.resetAll()
        XCTAssertEqual(state.distance(for: .kanto), 0)
        XCTAssertEqual(state.distance(for: .japan), 0)
        XCTAssertEqual(state.distance(for: .world), 0)
    }

    func testCheckpointReachAndRemainingDistance() {
        let course = JourneyCatalog.kanto
        let yokohamaKm = course.checkpoints[1].distanceKm
        let kamakuraKm = course.checkpoints[2].distanceKm

        XCTAssertEqual(course.reachedCheckpoints(distanceKm: 0).map(\.name), ["東京"])
        XCTAssertEqual(course.nextCheckpoint(distanceKm: 0)?.name, "横浜")
        XCTAssertEqual(course.remainingToNextKm(distanceKm: 0), yokohamaKm, accuracy: 0.001)

        XCTAssertEqual(course.reachedCheckpoints(distanceKm: yokohamaKm).map(\.name), ["東京", "横浜"])
        XCTAssertEqual(course.nextCheckpoint(distanceKm: yokohamaKm)?.name, "鎌倉")
        XCTAssertEqual(course.remainingToNextKm(distanceKm: yokohamaKm + 5), kamakuraKm - yokohamaKm - 5, accuracy: 0.001)

        XCTAssertEqual(course.reachedCheckpoints(distanceKm: course.totalKm).count, course.checkpoints.count)
        XCTAssertNil(course.nextCheckpoint(distanceKm: course.totalKm))
        XCTAssertEqual(course.remainingToNextKm(distanceKm: course.totalKm), 0)
        XCTAssertEqual(course.progressRatio(distanceKm: course.totalKm / 2), 0.5, accuracy: 0.0001)
    }

    func testCurrentPositionFollowsRoadPolyline() {
        let course = JourneyCatalog.kanto
        let start = course.position(at: 0)
        XCTAssertEqual(start.latitude, course.routePoints.first?.latitude ?? 0, accuracy: 0.000001)
        XCTAssertEqual(start.longitude, course.routePoints.first?.longitude ?? 0, accuracy: 0.000001)

        let yokohama = course.checkpoints[1]
        let atYokohama = course.position(at: yokohama.distanceKm)
        let yokohamaRoutePoint = course.routePoints.min {
            JourneyCourse.haversineKm(from: $0, to: yokohama.point) < JourneyCourse.haversineKm(from: $1, to: yokohama.point)
        }!
        XCTAssertEqual(atYokohama.latitude, yokohamaRoutePoint.latitude, accuracy: 0.02)
        XCTAssertEqual(atYokohama.longitude, yokohamaRoutePoint.longitude, accuracy: 0.02)

        let midKm = yokohama.distanceKm / 2
        let mid = course.position(at: midKm)
        let linearMid = JourneyCourse.interpolate(from: course.checkpoints[0].point, to: yokohama.point, t: 0.5)
        let roadDistance = JourneyCourse.haversineKm(from: mid, to: linearMid)
        XCTAssertGreaterThan(roadDistance, 0.3, "東京〜横浜の現在地が直線補間のままです")
        XCTAssertLessThan(distanceToRouteKm(mid, on: course), 0.15)

        let goal = course.position(at: course.totalKm)
        XCTAssertEqual(goal.latitude, course.routePoints.last?.latitude ?? 0, accuracy: 0.000001)
        XCTAssertEqual(goal.longitude, course.routePoints.last?.longitude ?? 0, accuracy: 0.000001)
    }

    func testSplitRouteSeparatesReachedAndRemainingSegments() {
        let split = JourneyCatalog.kanto.splitRoute(at: 100)
        XCTAssertGreaterThan(split.reached.count, 10)
        XCTAssertGreaterThan(split.remaining.count, 10)
        let current = JourneyCatalog.kanto.position(at: 100)
        XCTAssertEqual(split.reached.last?.latitude ?? 0, current.latitude, accuracy: 0.000001)
        XCTAssertEqual(split.remaining.first?.longitude ?? 0, current.longitude, accuracy: 0.000001)
        XCTAssertLessThan(distanceToRouteKm(current, on: JourneyCatalog.kanto), 0.15)
    }

    func testWorldRouteUsesGreatCircleAcrossDateLine() {
        let honolulu = JourneyCatalog.world.checkpoints.first { $0.name == "ホノルル" }!
        let tokyo = JourneyCatalog.world.checkpoints.last!
        let midKm = (honolulu.distanceKm + tokyo.distanceKm) / 2
        let mid = JourneyCatalog.world.position(at: midKm)
        XCTAssertGreaterThan(abs(mid.longitude), 150)
        XCTAssertLessThan(distanceToRouteKm(mid, on: JourneyCatalog.world), 1.0)

        let split = JourneyCatalog.world.splitRoute(at: midKm)
        let remainingSegments = JourneyCourse.polylineSegments(split.remaining)
        XCTAssertFalse(remainingSegments.isEmpty)
        for segment in remainingSegments {
            for index in 1..<segment.count {
                XCTAssertLessThanOrEqual(abs(segment[index].longitude - segment[index - 1].longitude), 180)
            }
        }
    }

    func testJourneyPersistsIndependentlyPerCourse() async throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("futariwalk-journey-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }

        let sync = LocalCoupleSyncService(fileURL: url)
        var snapshot = CoupleSnapshot.demo
        snapshot.journey.select(.japan)
        let demoKanto = CoupleSnapshot.demo.journey.distance(for: .kanto)
        let demoJapan = CoupleSnapshot.demo.journey.distance(for: .japan)
        snapshot.journey.add(120, to: .kanto)
        snapshot.journey.add(640, to: .japan)
        snapshot.journey.add(3500, to: .world)
        try await sync.saveSnapshot(snapshot)

        let loaded = try await sync.loadSnapshot()
        XCTAssertEqual(loaded.journey.selectedCourseID, .japan)
        XCTAssertEqual(loaded.journey.activeCourses, [.kanto, .japan])
        XCTAssertEqual(loaded.journey.distance(for: .kanto), demoKanto + 120, accuracy: 0.001)
        XCTAssertEqual(loaded.journey.distance(for: .japan), demoJapan + 640, accuracy: 0.001)
        XCTAssertEqual(loaded.journey.distance(for: .world), 3500)
    }

    func testLegacyJourneyWithoutActiveCoursesUsesSelectedCourse() throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(JourneyState(
            selectedCourseID: .japan,
            activeCourseIDs: [.japan],
            distancesKm: ["japan": 12]
        ))
        var object = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        object.removeValue(forKey: "activeCourseIDs")
        let legacy = try JSONSerialization.data(withJSONObject: object)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(JourneyState.self, from: legacy)
        XCTAssertEqual(decoded.selectedCourseID, .japan)
        XCTAssertEqual(decoded.activeCourses, [.japan])
        XCTAssertFalse(decoded.isActive(.kanto))
    }

    func testDemoStartsKantoAndJapanAsActiveChallenges() {
        let journey = CoupleSnapshot.demo.journey
        XCTAssertEqual(journey.selectedCourseID, .kanto)
        XCTAssertEqual(journey.activeCourses, [.kanto, .japan])
        XCTAssertTrue(journey.isActive(.kanto))
        XCTAssertTrue(journey.isActive(.japan))
        XCTAssertFalse(journey.isActive(.world))
        XCTAssertEqual(journey.distance(for: .japan), 142.6, accuracy: 0.001)
        XCTAssertEqual(CoupleSnapshot.demo.partner.journeyDistance(for: .japan), 168.0, accuracy: 0.001)
    }

    func testSelectingDisplayedCourseDoesNotStartInactiveCourse() {
        var journey = CoupleSnapshot.demo.journey
        journey.selectDisplayedCourse(.japan)
        XCTAssertEqual(journey.selectedCourseID, .japan)
        XCTAssertEqual(journey.activeCourses, [.kanto, .japan])

        journey.selectDisplayedCourse(.world)
        XCTAssertEqual(journey.selectedCourseID, .japan)
        XCTAssertFalse(journey.isActive(.world))

        journey.select(.world)
        XCTAssertEqual(journey.selectedCourseID, .world)
        XCTAssertEqual(journey.activeCourses, [.kanto, .japan, .world])
    }

    func testLegacySnapshotWithoutJourneyStillLoads() throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(CoupleSnapshot.demo)
        var object = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        object.removeValue(forKey: "journey")
        let legacy = try JSONSerialization.data(withJSONObject: object)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(CoupleSnapshot.self, from: legacy)
        XCTAssertEqual(decoded.journey, .empty)
        XCTAssertEqual(decoded.profile.displayName, CoupleSnapshot.demo.profile.displayName)
    }

    @MainActor
    func testSavingWalkRouteAddsDistanceToSelectedCourse() async {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("futariwalk-journey-route-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }

        let model = AppModel(sync: LocalCoupleSyncService(fileURL: url))
        await model.bootstrap()
        model.selectJourneyCourse(.world)
        let route = WalkRoute(
            name: "テスト散歩",
            startedAt: Date(),
            points: [
                GeoPoint(latitude: 35.681236, longitude: 139.767125),
                GeoPoint(latitude: 35.682000, longitude: 139.768000)
            ],
            distanceKm: 1.25
        )
        model.saveRoute(route)

        XCTAssertEqual(model.snapshot.journey.selectedCourseID, .world)
        XCTAssertTrue(model.snapshot.journey.isActive(.world))
        XCTAssertEqual(model.snapshot.journey.distance(for: .world), 1.25, accuracy: 0.001)
        XCTAssertEqual(
            model.snapshot.journey.distance(for: .kanto),
            CoupleSnapshot.demo.journey.distance(for: .kanto) + 1.25,
            accuracy: 0.001
        )
        XCTAssertEqual(
            model.snapshot.journey.distance(for: .japan),
            CoupleSnapshot.demo.journey.distance(for: .japan) + 1.25,
            accuracy: 0.001
        )
        XCTAssertEqual(model.snapshot.routes.count, CoupleSnapshot.demo.routes.count + 1)
        XCTAssertEqual(model.snapshot.routes.first?.appliedJourneyCourseID, .world)
    }

    @MainActor
    func testSavingSameWalkRouteDoesNotDoubleCount() async {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("futariwalk-journey-dedupe-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }

        let model = AppModel(sync: LocalCoupleSyncService(fileURL: url))
        await model.bootstrap()
        let route = WalkRoute(
            name: "重複防止の散歩",
            startedAt: Date(),
            points: [
                GeoPoint(latitude: 35.681236, longitude: 139.767125),
                GeoPoint(latitude: 35.682000, longitude: 139.768000)
            ],
            distanceKm: 2.4
        )
        model.saveRoute(route)
        model.saveRoute(route)

        XCTAssertEqual(model.snapshot.routes.count, CoupleSnapshot.demo.routes.count + 1)
        XCTAssertEqual(
            model.snapshot.journey.distance(for: .kanto),
            CoupleSnapshot.demo.journey.distance(for: .kanto) + 2.4,
            accuracy: 0.001
        )
        XCTAssertEqual(
            model.snapshot.journey.distance(for: .japan),
            CoupleSnapshot.demo.journey.distance(for: .japan) + 2.4,
            accuracy: 0.001
        )
        XCTAssertEqual(model.snapshot.journey.distance(for: .world), 0)
        XCTAssertEqual(model.snapshot.routes.first?.appliedJourneyCourseID, .kanto)
    }

    @MainActor
    func testSwitchingCourseCreditsLaterWalksIndependently() async {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("futariwalk-journey-switch-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }

        let model = AppModel(sync: LocalCoupleSyncService(fileURL: url))
        await model.bootstrap()
        model.saveRoute(
            WalkRoute(
                name: "関東の散歩",
                startedAt: Date(),
                points: [
                    GeoPoint(latitude: 35.681236, longitude: 139.767125),
                    GeoPoint(latitude: 35.682000, longitude: 139.768000)
                ],
                distanceKm: 3.2
            )
        )
        model.selectJourneyCourse(.japan)
        model.saveRoute(
            WalkRoute(
                name: "日本の散歩",
                startedAt: Date(),
                points: [
                    GeoPoint(latitude: 35.681236, longitude: 139.767125),
                    GeoPoint(latitude: 35.683000, longitude: 139.769000)
                ],
                distanceKm: 4.5
            )
        )

        XCTAssertEqual(
            model.snapshot.journey.distance(for: .kanto),
            CoupleSnapshot.demo.journey.distance(for: .kanto) + 3.2 + 4.5,
            accuracy: 0.001
        )
        XCTAssertEqual(
            model.snapshot.journey.distance(for: .japan),
            CoupleSnapshot.demo.journey.distance(for: .japan) + 3.2 + 4.5,
            accuracy: 0.001
        )
        XCTAssertEqual(model.snapshot.journey.distance(for: .world), 0)
        XCTAssertEqual(Array(model.snapshot.routes.prefix(2).map(\.appliedJourneyCourseID)), [.japan, .kanto])
    }

    @MainActor
    func testHealthKitFallbackDoesNotAdvanceJourney() async {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("futariwalk-journey-health-fallback-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }

        let model = AppModel(sync: LocalCoupleSyncService(fileURL: url))
        await model.bootstrap()
        model.applyHealthKitWalkingDistance(weeklyKm: 18.4, usedFallback: true)

        XCTAssertEqual(
            model.snapshot.journey.distance(for: .kanto),
            CoupleSnapshot.demo.journey.distance(for: .kanto),
            accuracy: 0.001
        )
        XCTAssertEqual(model.snapshot.journey.healthKitCreditedKm, 0)
    }

    @MainActor
    func testHealthKitDeltaCreditsOnlyUnaccountedWalkingDistance() async {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("futariwalk-journey-health-delta-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }

        let model = AppModel(sync: LocalCoupleSyncService(fileURL: url))
        await model.bootstrap()
        model.saveRoute(
            WalkRoute(
                name: "記録済み散歩",
                startedAt: Date(),
                points: [
                    GeoPoint(latitude: 35.681236, longitude: 139.767125),
                    GeoPoint(latitude: 35.682000, longitude: 139.768000)
                ],
                distanceKm: 2.0
            )
        )
        let seeded = CoupleSnapshot.demo.journey.distance(for: .kanto)
        model.applyHealthKitWalkingDistance(weeklyKm: 5.0, usedFallback: false)
        XCTAssertEqual(model.snapshot.journey.distance(for: .kanto), seeded + 5.0, accuracy: 0.001)

        model.applyHealthKitWalkingDistance(weeklyKm: 5.0, usedFallback: false)
        XCTAssertEqual(model.snapshot.journey.distance(for: .kanto), seeded + 5.0, accuracy: 0.001)

        model.applyHealthKitWalkingDistance(weeklyKm: 6.5, usedFallback: false)
        XCTAssertEqual(model.snapshot.journey.distance(for: .kanto), seeded + 6.5, accuracy: 0.001)
        XCTAssertEqual(model.snapshot.journey.healthKitCreditedKm, 4.5, accuracy: 0.001)
    }

    func testLegacyWalkRouteWithoutCourseLinkStillLoads() throws {
        let route = WalkRoute(
            name: "旧散歩",
            startedAt: Date(),
            points: [GeoPoint(latitude: 35.681236, longitude: 139.767125)],
            distanceKm: 1.0,
            appliedJourneyCourseID: .kanto
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(route)
        var object = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        object.removeValue(forKey: "appliedJourneyCourseID")
        object.removeValue(forKey: "spotIDs")
        let legacy = try JSONSerialization.data(withJSONObject: object)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(WalkRoute.self, from: legacy)
        XCTAssertNil(decoded.appliedJourneyCourseID)
        XCTAssertEqual(decoded.spotIDs, [])
        XCTAssertEqual(decoded.distanceKm, 1.0, accuracy: 0.001)
    }

    @MainActor
    func testResetJourneyCoursesFromModel() async {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("futariwalk-journey-reset-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }

        let model = AppModel(sync: LocalCoupleSyncService(fileURL: url))
        await model.bootstrap()
        model.saveRoute(
            WalkRoute(
                name: "関東リセット前",
                startedAt: Date(),
                points: [
                    GeoPoint(latitude: 35.681236, longitude: 139.767125),
                    GeoPoint(latitude: 35.682000, longitude: 139.768000)
                ],
                distanceKm: 4.0
            )
        )
        model.selectJourneyCourse(.japan)
        model.saveRoute(
            WalkRoute(
                name: "日本リセット前",
                startedAt: Date(),
                points: [
                    GeoPoint(latitude: 35.681236, longitude: 139.767125),
                    GeoPoint(latitude: 35.683000, longitude: 139.769000)
                ],
                distanceKm: 8.0
            )
        )
        model.resetJourneyCourse(.kanto)
        XCTAssertEqual(model.snapshot.journey.distance(for: .kanto), 0)
        XCTAssertEqual(
            model.snapshot.journey.distance(for: .japan),
            CoupleSnapshot.demo.journey.distance(for: .japan) + 4.0 + 8.0,
            accuracy: 0.001
        )

        model.resetAllJourneyCourses()
        for _ in 0..<50 where model.isResetting {
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTAssertEqual(model.snapshot.journey.distance(for: .japan), 0)
        XCTAssertEqual(model.snapshot.journey.distance(for: .world), 0)
    }

    private func distanceToRouteKm(_ point: GeoPoint, on course: JourneyCourse) -> Double {
        guard course.routePoints.count >= 2 else { return .infinity }
        var best = Double.infinity
        for index in 0..<(course.routePoints.count - 1) {
            let start = course.routePoints[index]
            let end = course.routePoints[index + 1]
            for step in 0...8 {
                let sample = JourneyCourse.interpolate(from: start, to: end, t: Double(step) / 8)
                best = min(best, JourneyCourse.haversineKm(from: point, to: sample))
            }
        }
        return best
    }
}
