import MapKit
import XCTest
@testable import FutariWalk

final class HomeDashboardTests: XCTestCase {
    func testWeeklyDeltaUsesClosestLogAroundSevenDaysAgo() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let logs = [
            WeightLog(date: now.addingTimeInterval(-20 * 24 * 60 * 60), weightKg: 63.4),
            WeightLog(date: now.addingTimeInterval(-7 * 24 * 60 * 60), weightKg: 62.6),
            WeightLog(date: now.addingTimeInterval(-1 * 24 * 60 * 60), weightKg: 62.2),
            WeightLog(date: now, weightKg: 62.0)
        ]

        XCTAssertEqual(
            HomeDashboardMetrics.weeklyBaselineKg(logs: logs, now: now) ?? -1,
            62.6,
            accuracy: 0.001
        )
        XCTAssertEqual(
            HomeDashboardMetrics.weeklyDeltaKg(currentKg: 62.0, logs: logs, now: now) ?? 0,
            -0.6,
            accuracy: 0.001
        )
    }

    func testWeeklyComparisonRespectsPrivacyAndComputesLead() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let myLogs = [
            WeightLog(date: now.addingTimeInterval(-7 * 24 * 60 * 60), weightKg: 62.6),
            WeightLog(date: now, weightKg: 62.0)
        ]
        let partnerLogs = [
            WeightLog(date: now.addingTimeInterval(-7 * 24 * 60 * 60), weightKg: 69.9),
            WeightLog(date: now, weightKg: 69.5)
        ]

        let visible = HomeDashboardMetrics.weeklyComparison(
            myCurrentKg: 62.0,
            myLogs: myLogs,
            partnerCurrentKg: 69.5,
            partnerLogs: partnerLogs,
            myPrivacy: .deltaOnly,
            partnerPrivacy: .deltaOnly,
            now: now
        )
        XCTAssertEqual(visible.myDeltaKg ?? 0, -0.6, accuracy: 0.001)
        XCTAssertEqual(visible.partnerDeltaKg ?? 0, -0.4, accuracy: 0.001)
        XCTAssertEqual(visible.myText, "-0.6 kg")
        XCTAssertEqual(visible.partnerText, "-0.4 kg")
        XCTAssertEqual(visible.myLossKg, 0.6, accuracy: 0.001)
        XCTAssertEqual(visible.partnerLossKg, 0.4, accuracy: 0.001)
        XCTAssertEqual(visible.leadKg ?? 0, 0.2, accuracy: 0.001)
        XCTAssertEqual(visible.leadBadgeText, "0.2 kg リード")

        let hiddenPartner = HomeDashboardMetrics.weeklyComparison(
            myCurrentKg: 62.0,
            myLogs: myLogs,
            partnerCurrentKg: 69.5,
            partnerLogs: partnerLogs,
            myPrivacy: .deltaOnly,
            partnerPrivacy: .hidden,
            now: now
        )
        XCTAssertEqual(hiddenPartner.myDeltaKg ?? 0, -0.6, accuracy: 0.001)
        XCTAssertNil(hiddenPartner.partnerDeltaKg)
        XCTAssertNil(hiddenPartner.leadKg)
        XCTAssertEqual(hiddenPartner.partnerText, "—")
        XCTAssertEqual(hiddenPartner.leadBadgeText, "—")
    }

    func testWeightLeadBadgeUsesLossGap() {
        XCTAssertEqual(
            HomeDashboardMetrics.weightLeadBadgeText(myDelta: -0.6, partnerDelta: -0.4),
            "0.2 kg リード"
        )
        XCTAssertEqual(
            HomeDashboardMetrics.weightLeadBadgeText(myDelta: -0.3, partnerDelta: -0.5),
            "あと 0.2 kg"
        )
        XCTAssertEqual(
            HomeDashboardMetrics.weightLeadBadgeText(myDelta: -0.4, partnerDelta: -0.4),
            "同点"
        )
        XCTAssertEqual(
            HomeDashboardMetrics.weightLeadKg(myDelta: -0.6, partnerDelta: -0.4),
            0.2,
            accuracy: 0.001
        )
    }

    func testHomePairAvatarsCropPaddingAndScaleFiguresUp() {
        let width: CGFloat = 402
        let side = HomePairLayout.avatarSide(availableWidth: width)
        XCTAssertGreaterThan(side, 148)
        XCTAssertGreaterThan(side, 96)
        XCTAssertLessThanOrEqual(
            side * 2 + HomePairLayout.pairSpacing + HomePairLayout.horizontalInset * 2,
            width + 0.5
        )

        XCTAssertEqual(HomePairLayout.figureScale, 1.35, accuracy: 0.0001)
        XCTAssertEqual(HomePairLayout.figureTopCropRatio, 0, accuracy: 0.0001)
        XCTAssertEqual(AvatarPlaybackConst.figureVisibleHeightRatio, 0.975, accuracy: 0.0001)

        let canvas = HomePairLayout.figureCanvasSide(columnWidth: side)
        let visibleHeight = HomePairLayout.figureVisibleHeight(columnWidth: side)
        XCTAssertGreaterThan(canvas, side)
        XCTAssertGreaterThan(visibleHeight, 185)
        XCTAssertLessThan(visibleHeight, canvas)
        XCTAssertEqual(AvatarStage.stage7.pairStageLabel, "ステージ 7 / 10")
    }

    func testBattleSegmentTitlesAndLeadCopy() {
        XCTAssertEqual(HomeBattleMode.weight.title, "体重")
        XCTAssertEqual(HomeBattleMode.distance.title, "距離")
        XCTAssertEqual(
            HomeDashboardMetrics.weightLeadBadgeText(myDelta: -0.6, partnerDelta: -0.4),
            "0.2 kg リード"
        )
        XCTAssertEqual(
            DashboardMetrics.leadBadgeText(mine: 18.4, partner: 14.2),
            "+4.2 km リード"
        )
        XCTAssertEqual(HomeDashboardMetrics.typographicNumber(-0.6), "−0.6")
        XCTAssertEqual(HomeDashboardMetrics.typographicNumber(-0.4), "−0.4")
        XCTAssertFalse(HomeDashboardMetrics.typographicNumber(-0.6).contains("-"))
    }

    func testDemoWeekTrendSeriesEndsAtBattleTotals() {
        let demo = CoupleSnapshot.demo
        let now = Date()
        let myWeight = HomeDashboardMetrics.weightTrendSeries(
            currentKg: demo.profile.weightKg,
            logs: demo.weightLogs,
            privacy: demo.profile.privacyLevel,
            now: now
        )
        let partnerWeight = HomeDashboardMetrics.weightTrendSeries(
            currentKg: demo.partner.currentWeightKg,
            logs: demo.partner.weightLogs,
            privacy: demo.partner.privacyLevel,
            now: now
        )
        let myDistance = HomeDashboardMetrics.distanceTrendSeries(
            weeklyKm: demo.myWeeklyDistanceKm,
            routes: demo.routes,
            now: now
        )
        let partnerDistance = HomeDashboardMetrics.distanceTrendSeries(
            weeklyKm: demo.partner.weeklyDistanceKm,
            routes: [],
            now: now
        )
        let today = HomeDashboardMetrics.weekdayIndex(for: now)

        XCTAssertEqual(myWeight.count, 7)
        XCTAssertEqual(partnerWeight.count, 7)
        if today == 0 {
            XCTAssertEqual(myWeight[0] ?? 99, -0.6, accuracy: 0.001)
            XCTAssertEqual(partnerWeight[0] ?? 99, -0.4, accuracy: 0.001)
        } else {
            XCTAssertEqual(myWeight[0] ?? 99, 0.0, accuracy: 0.001)
            XCTAssertEqual(partnerWeight[0] ?? 99, 0.0, accuracy: 0.001)
        }
        XCTAssertEqual(myWeight[today] ?? 99, -0.6, accuracy: 0.001)
        XCTAssertEqual(partnerWeight[today] ?? 99, -0.4, accuracy: 0.001)
        XCTAssertEqual(myDistance[today] ?? 0, 18.4, accuracy: 0.001)
        XCTAssertEqual(partnerDistance[today] ?? 0, 14.2, accuracy: 0.001)
        if today > 0 {
            XCTAssertEqual(myDistance[0] ?? -1, 0.0, accuracy: 0.001)
            XCTAssertEqual(partnerDistance[0] ?? -1, 0.0, accuracy: 0.001)
            XCTAssertGreaterThan(myDistance[today] ?? 0, myDistance[0] ?? 0)
        }
        XCTAssertEqual(HomeDashboardMetrics.weekdayLabels, ["月", "火", "水", "木", "金", "土", "日"])
        if today < 6 {
            XCTAssertNil(myWeight[6])
            XCTAssertNil(myDistance[6])
        }
    }

    func testDemoSeedProducesReadablePeriodPairChange() {
        let demo = CoupleSnapshot.demo
        let now = Date()

        func comparison(_ period: HomeBattlePeriod) -> WeeklyWeightComparison {
            HomeDashboardMetrics.comparison(
                period: period,
                myCurrentKg: demo.profile.weightKg,
                myLogs: demo.weightLogs,
                partnerCurrentKg: demo.partner.currentWeightKg,
                partnerLogs: demo.partner.weightLogs,
                myPrivacy: demo.profile.privacyLevel,
                partnerPrivacy: demo.partner.privacyLevel,
                myStartKg: demo.profile.monthStartWeightKg,
                partnerStartKg: demo.partner.monthStartWeightKg,
                now: now
            )
        }

        let week = comparison(.week)
        let month = comparison(.month)
        let start = comparison(.start)
        XCTAssertEqual(week.myDeltaKg ?? 0, -0.6, accuracy: 0.001)
        XCTAssertEqual(week.partnerDeltaKg ?? 0, -0.4, accuracy: 0.001)
        XCTAssertEqual(week.leadBadgeText, "0.2 kg リード")
        XCTAssertEqual(month.myDeltaKg ?? 0, -1.9, accuracy: 0.001)
        XCTAssertEqual(month.partnerDeltaKg ?? 0, -1.4, accuracy: 0.001)
        XCTAssertEqual(month.leadBadgeText, "0.5 kg リード")
        XCTAssertEqual(start.myDeltaKg ?? 0, -4.2, accuracy: 0.001)
        XCTAssertEqual(start.partnerDeltaKg ?? 0, -3.1, accuracy: 0.001)
        XCTAssertEqual(start.leadBadgeText, "1.1 kg リード")
        XCTAssertLessThan(start.myDeltaKg ?? 0, month.myDeltaKg ?? 0)
        XCTAssertLessThan(month.myDeltaKg ?? 0, week.myDeltaKg ?? 0)

        let myWeekKm = HomeDashboardMetrics.distanceKm(
            period: .week,
            weeklyKm: demo.myWeeklyDistanceKm,
            monthlyKm: demo.myMonthlyDistanceKm,
            lifetimeKm: demo.myLifetimeDistanceKm,
            routes: demo.routes,
            now: now
        )
        let myMonthKm = HomeDashboardMetrics.distanceKm(
            period: .month,
            weeklyKm: demo.myWeeklyDistanceKm,
            monthlyKm: demo.myMonthlyDistanceKm,
            lifetimeKm: demo.myLifetimeDistanceKm,
            routes: demo.routes,
            now: now
        )
        let myStartKm = HomeDashboardMetrics.distanceKm(
            period: .start,
            weeklyKm: demo.myWeeklyDistanceKm,
            monthlyKm: demo.myMonthlyDistanceKm,
            lifetimeKm: demo.myLifetimeDistanceKm,
            routes: demo.routes,
            now: now
        )
        let partnerWeekKm = HomeDashboardMetrics.distanceKm(
            period: .week,
            weeklyKm: demo.partner.weeklyDistanceKm,
            monthlyKm: demo.partner.monthlyDistanceKm,
            lifetimeKm: demo.partner.lifetimeDistanceKm,
            routes: [],
            now: now
        )
        let partnerMonthKm = HomeDashboardMetrics.distanceKm(
            period: .month,
            weeklyKm: demo.partner.weeklyDistanceKm,
            monthlyKm: demo.partner.monthlyDistanceKm,
            lifetimeKm: demo.partner.lifetimeDistanceKm,
            routes: [],
            now: now
        )
        let partnerStartKm = HomeDashboardMetrics.distanceKm(
            period: .start,
            weeklyKm: demo.partner.weeklyDistanceKm,
            monthlyKm: demo.partner.monthlyDistanceKm,
            lifetimeKm: demo.partner.lifetimeDistanceKm,
            routes: [],
            now: now
        )
        XCTAssertEqual(myWeekKm, 18.4, accuracy: 0.001)
        XCTAssertEqual(partnerWeekKm, 14.2, accuracy: 0.001)
        XCTAssertEqual(myMonthKm, 32.6, accuracy: 0.001)
        XCTAssertEqual(partnerMonthKm, 26.8, accuracy: 0.001)
        XCTAssertEqual(myStartKm, 71.4, accuracy: 0.001)
        XCTAssertEqual(partnerStartKm, 58.3, accuracy: 0.001)
        XCTAssertGreaterThan(myMonthKm, myWeekKm)
        XCTAssertGreaterThan(myStartKm, myMonthKm)
        XCTAssertEqual(
            DashboardMetrics.leadBadgeText(mine: myMonthKm, partner: partnerMonthKm),
            "+5.8 km リード"
        )
        XCTAssertEqual(
            DashboardMetrics.leadBadgeText(mine: myStartKm, partner: partnerStartKm),
            "+13.1 km リード"
        )

        let monthWeight = HomeDashboardMetrics.weightTrendSeries(
            period: .month,
            currentKg: demo.profile.weightKg,
            logs: demo.weightLogs,
            privacy: demo.profile.privacyLevel,
            startKg: demo.profile.monthStartWeightKg,
            now: now
        )
        let startWeight = HomeDashboardMetrics.weightTrendSeries(
            period: .start,
            currentKg: demo.profile.weightKg,
            logs: demo.weightLogs,
            privacy: demo.profile.privacyLevel,
            startKg: demo.profile.monthStartWeightKg,
            now: now
        )
        let monthDistance = HomeDashboardMetrics.distanceTrendSeries(
            period: .month,
            totalKm: myMonthKm,
            weeklyKm: demo.myWeeklyDistanceKm,
            routes: demo.routes,
            now: now
        )
        let startDistance = HomeDashboardMetrics.distanceTrendSeries(
            period: .start,
            totalKm: myStartKm,
            weeklyKm: demo.myWeeklyDistanceKm,
            routes: demo.routes,
            now: now
        )
        XCTAssertEqual(monthWeight.count, 5)
        XCTAssertEqual(startWeight.count, 5)
        XCTAssertEqual(monthWeight.compactMap { $0 }.last ?? 99, -1.9, accuracy: 0.001)
        XCTAssertEqual(startWeight.compactMap { $0 }.last ?? 99, -4.2, accuracy: 0.001)
        XCTAssertEqual(monthDistance.count, 5)
        XCTAssertEqual(startDistance.count, 5)
        XCTAssertEqual(monthDistance.compactMap { $0 }.last ?? 0, 32.6, accuracy: 0.001)
        XCTAssertEqual(startDistance.compactMap { $0 }.last ?? 0, 71.4, accuracy: 0.001)
        XCTAssertEqual(HomeBattlePeriod.week.title, "先週比")
        XCTAssertEqual(HomeBattlePeriod.month.title, "先月比")
        XCTAssertEqual(HomeBattlePeriod.start.title, "スタート比")
        XCTAssertEqual(
            HomeDashboardMetrics.trendAxisLabels(period: .week, logs: demo.weightLogs, now: now),
            ["月", "火", "水", "木", "金", "土", "日"]
        )
        XCTAssertEqual(HomeDashboardMetrics.trendAxisLabels(period: .month, logs: demo.weightLogs, now: now).count, 5)
        let startLabels = HomeDashboardMetrics.trendAxisLabels(period: .start, logs: demo.weightLogs, now: now)
        XCTAssertEqual(startLabels.count, 5)
        XCTAssertTrue(startLabels.first?.hasSuffix("月") == true)
        XCTAssertEqual(Set(startLabels).count, startLabels.count)
        XCTAssertTrue(startLabels.contains { $0.hasSuffix("月") })
        XCTAssertTrue(startLabels.contains { $0.hasSuffix("日") })
    }

    func testDemoSeedProducesReadableWeeklyPairChange() {
        let demo = CoupleSnapshot.demo
        let comparison = HomeDashboardMetrics.weeklyComparison(
            myCurrentKg: demo.profile.weightKg,
            myLogs: demo.weightLogs,
            partnerCurrentKg: demo.partner.currentWeightKg,
            partnerLogs: demo.partner.weightLogs,
            myPrivacy: demo.profile.privacyLevel,
            partnerPrivacy: demo.partner.privacyLevel
        )
        XCTAssertEqual(comparison.myDeltaKg ?? 0, -0.6, accuracy: 0.001)
        XCTAssertEqual(comparison.partnerDeltaKg ?? 0, -0.4, accuracy: 0.001)
        XCTAssertEqual(comparison.leadBadgeText, "0.2 kg リード")
    }

    func testPairJourneyPlacesAndGapOnKantoCourse() {
        let course = JourneyCatalog.kanto
        let snapshot = HomeDashboardMetrics.pairJourney(
            course: course,
            myDistanceKm: 18.4,
            partnerDistanceKm: 31.2
        )

        XCTAssertEqual(snapshot.courseTitle, "関東一周")
        XCTAssertEqual(snapshot.stops.map(\.name), ["東京", "横浜", "鎌倉", "箱根"])
        XCTAssertEqual(snapshot.myPlaceText, "東京→横浜")
        XCTAssertEqual(snapshot.partnerPlaceText, "横浜手前")
        XCTAssertEqual(snapshot.gapKm, 12.8, accuracy: 0.001)
        XCTAssertEqual(snapshot.gapText, "差 12.8 km")
        XCTAssertGreaterThan(snapshot.partnerTrackRatio, snapshot.myTrackRatio)
        XCTAssertGreaterThan(snapshot.myTrackRatio, 0)
        XCTAssertLessThan(snapshot.partnerTrackRatio, 1.0 / 3.0 + 0.02)
    }

    func testDemoSeedPlacesPartnerJustBeforeYokohama() {
        let demo = CoupleSnapshot.demo
        let course = JourneyCatalog.course(demo.journey.selectedCourseID)
        let snapshot = HomeDashboardMetrics.pairJourney(
            course: course,
            myDistanceKm: demo.journey.distance(for: course.id),
            partnerDistanceKm: demo.partner.journeyDistance(for: course.id)
        )
        XCTAssertEqual(snapshot.myDistanceKm, 18.4, accuracy: 0.001)
        XCTAssertEqual(snapshot.partnerDistanceKm, 31.2, accuracy: 0.001)
        XCTAssertEqual(snapshot.myPlaceText, "東京→横浜")
        XCTAssertEqual(snapshot.partnerPlaceText, "横浜手前")
        XCTAssertEqual(snapshot.gapKm, 12.8, accuracy: 0.001)
    }

    func testPlaceTextUsesCheckpointWhenStandingOnIt() {
        let course = JourneyCatalog.kanto
        XCTAssertEqual(HomeDashboardMetrics.placeText(course: course, distanceKm: 0), "東京")
        XCTAssertEqual(
            HomeDashboardMetrics.placeText(course: course, distanceKm: course.checkpoints[1].distanceKm),
            "横浜→鎌倉"
        )
    }

    func testPartnerCoordinateFollowsCoursePolyline() {
        let course = JourneyCatalog.kanto
        let coordinates = HomeDashboardMetrics.pairCoordinates(
            course: course,
            myDistanceKm: 18.4,
            partnerDistanceKm: 31.2
        )
        let yokohama = course.checkpoints[1]

        XCTAssertEqual(coordinates.mine.latitude, course.position(at: 18.4).latitude, accuracy: 0.000001)
        XCTAssertEqual(coordinates.partner.latitude, course.position(at: 31.2).latitude, accuracy: 0.000001)
        XCTAssertEqual(coordinates.partner.longitude, course.position(at: 31.2).longitude, accuracy: 0.000001)
        XCTAssertLessThan(distanceToRouteKm(coordinates.partner, on: course), 0.15)
        XCTAssertGreaterThan(
            JourneyCourse.haversineKm(from: coordinates.mine, to: coordinates.partner),
            8
        )
        XCTAssertLessThan(
            JourneyCourse.haversineKm(from: coordinates.partner, to: yokohama.point),
            JourneyCourse.haversineKm(from: coordinates.mine, to: yokohama.point)
        )
    }

    func testDemoPartnerCoordinateIsJustBeforeYokohama() {
        let demo = CoupleSnapshot.demo
        let course = JourneyCatalog.course(demo.journey.selectedCourseID)
        let coordinates = HomeDashboardMetrics.pairCoordinates(
            course: course,
            myDistanceKm: demo.journey.distance(for: course.id),
            partnerDistanceKm: demo.partner.journeyDistance(for: course.id)
        )
        XCTAssertLessThan(distanceToRouteKm(coordinates.mine, on: course), 0.15)
        XCTAssertLessThan(distanceToRouteKm(coordinates.partner, on: course), 0.15)
        XCTAssertNotEqual(coordinates.mine.latitude, coordinates.partner.latitude, accuracy: 0.0001)
    }

    func testHomeJourneyPreviewLayoutAndLinkCopy() {
        XCTAssertGreaterThanOrEqual(HomeJourneyPreviewLayout.mapHeight, 150)
        XCTAssertLessThanOrEqual(HomeJourneyPreviewLayout.mapHeight, 170)
        XCTAssertEqual(HomeJourneyPreviewLayout.cardCornerRadius, 20)
        XCTAssertEqual(HomeJourneyPreviewLayout.cardTitle, "旅チャレンジ")
        XCTAssertEqual(
            HomeJourneyPreviewLayout.linkTitle(myName: "みお", partnerName: "あかり", showsPartner: true),
            "マップでみおとあかりの現在地を見る"
        )
        XCTAssertEqual(
            HomeJourneyPreviewLayout.linkTitle(myName: "", partnerName: "", showsPartner: true),
            "マップであなたと相手の現在地を見る"
        )
        XCTAssertEqual(
            HomeJourneyPreviewLayout.linkTitle(myName: "みお", partnerName: "あかり", showsPartner: false),
            "マップでみおの現在地を見る"
        )
        XCTAssertEqual(HomeJourneyPreviewLayout.allCoursesTitle, "すべてのコースを見る")
        XCTAssertGreaterThanOrEqual(HomeJourneyPreviewLayout.scrollBottomInset, 48)
    }

    func testHomeJourneyCardFollowsSelectedCourse() {
        var snapshot = CoupleSnapshot.demo
        snapshot.journey.distancesKm["japan"] = 180
        snapshot.journey.distancesKm["world"] = 900
        snapshot.partner.journeyDistancesKm["japan"] = 420
        snapshot.partner.journeyDistancesKm["world"] = 2400

        let kanto = HomeDashboardMetrics.pairJourney(snapshot: snapshot)
        XCTAssertEqual(snapshot.journey.selectedCourseID, .kanto)
        XCTAssertEqual(kanto.courseID, .kanto)
        XCTAssertEqual(kanto.courseTitle, "関東一周")
        XCTAssertEqual(kanto.myDistanceKm, 18.4, accuracy: 0.001)
        XCTAssertEqual(kanto.partnerDistanceKm, 31.2, accuracy: 0.001)
        XCTAssertEqual(kanto.gapKm, 12.8, accuracy: 0.001)
        XCTAssertEqual(kanto.gapText, "差 12.8 km")

        snapshot.journey.selectDisplayedCourse(.japan)
        let japan = HomeDashboardMetrics.pairJourney(snapshot: snapshot)
        let japanCourse = JourneyCatalog.course(snapshot.journey.selectedCourseID)
        let japanCoordinates = HomeDashboardMetrics.pairCoordinates(
            course: japanCourse,
            myDistanceKm: japan.myDistanceKm,
            partnerDistanceKm: japan.partnerDistanceKm
        )
        let japanRegion = japanCourse.homePreviewMapRegion(
            myDistanceKm: japan.myDistanceKm,
            partnerDistanceKm: japan.partnerDistanceKm
        )
        XCTAssertEqual(japan.courseID, .japan)
        XCTAssertEqual(japan.courseTitle, "日本一周")
        XCTAssertEqual(japan.myDistanceKm, 180, accuracy: 0.001)
        XCTAssertEqual(japan.partnerDistanceKm, 420, accuracy: 0.001)
        XCTAssertEqual(japan.gapKm, 240, accuracy: 0.001)
        XCTAssertEqual(japan.gapText, "差 240.0 km")
        XCTAssertNotEqual(japan.courseTitle, kanto.courseTitle)
        XCTAssertTrue(contains(japanCoordinates.mine, in: japanRegion))
        XCTAssertTrue(contains(japanCoordinates.partner, in: japanRegion))
        XCTAssertGreaterThan(
            JourneyCourse.haversineKm(from: japanCoordinates.mine, to: japanCoordinates.partner),
            100
        )

        snapshot.journey.select(.world)
        let world = HomeDashboardMetrics.pairJourney(snapshot: snapshot)
        let worldCourse = JourneyCatalog.course(snapshot.journey.selectedCourseID)
        let worldCoordinates = HomeDashboardMetrics.pairCoordinates(
            course: worldCourse,
            myDistanceKm: world.myDistanceKm,
            partnerDistanceKm: world.partnerDistanceKm
        )
        let worldRegion = worldCourse.homePreviewMapRegion(
            myDistanceKm: world.myDistanceKm,
            partnerDistanceKm: world.partnerDistanceKm
        )
        XCTAssertEqual(world.courseID, .world)
        XCTAssertEqual(world.courseTitle, "世界一周")
        XCTAssertEqual(world.myDistanceKm, 900, accuracy: 0.001)
        XCTAssertEqual(world.partnerDistanceKm, 2400, accuracy: 0.001)
        XCTAssertEqual(world.gapKm, 1500, accuracy: 0.001)
        XCTAssertTrue(contains(worldCoordinates.mine, in: worldRegion))
        XCTAssertTrue(contains(worldCoordinates.partner, in: worldRegion))
        XCTAssertGreaterThan(worldRegion.span.latitudeDelta, japanRegion.span.latitudeDelta)
        XCTAssertNotEqual(worldCoordinates.mine.latitude, japanCoordinates.mine.latitude, accuracy: 0.01)
    }

    func testHomeCourseMenuSwitchesDemoJapanChallenge() {
        var snapshot = CoupleSnapshot.demo
        XCTAssertEqual(snapshot.journey.activeCourses, [.kanto, .japan])

        let kanto = HomeDashboardMetrics.pairJourney(snapshot: snapshot)
        XCTAssertEqual(kanto.courseTitle, "関東一周")
        XCTAssertEqual(kanto.gapText, "差 12.8 km")

        snapshot.journey.selectDisplayedCourse(.japan)
        let japan = HomeDashboardMetrics.pairJourney(snapshot: snapshot)
        let japanCourse = JourneyCatalog.course(snapshot.journey.selectedCourseID)
        let coordinates = HomeDashboardMetrics.pairCoordinates(
            course: japanCourse,
            myDistanceKm: japan.myDistanceKm,
            partnerDistanceKm: japan.partnerDistanceKm
        )
        let region = japanCourse.homePreviewMapRegion(
            myDistanceKm: japan.myDistanceKm,
            partnerDistanceKm: japan.partnerDistanceKm
        )

        XCTAssertEqual(japan.courseID, .japan)
        XCTAssertEqual(japan.courseTitle, "日本一周")
        XCTAssertEqual(japan.myDistanceKm, 142.6, accuracy: 0.001)
        XCTAssertEqual(japan.partnerDistanceKm, 168.0, accuracy: 0.001)
        XCTAssertEqual(japan.gapKm, 25.4, accuracy: 0.001)
        XCTAssertEqual(japan.gapText, "差 25.4 km")
        XCTAssertTrue(contains(coordinates.mine, in: region))
        XCTAssertTrue(contains(coordinates.partner, in: region))
        XCTAssertNotEqual(japan.myDistanceKm, kanto.myDistanceKm)
    }

    func testHomePreviewMapRegionFitsTokyoYokohamaPairAndRoute() {
        let course = JourneyCatalog.kanto
        let region = course.homePreviewMapRegion(myDistanceKm: 18.4, partnerDistanceKm: 31.2)
        let coordinates = HomeDashboardMetrics.pairCoordinates(
            course: course,
            myDistanceKm: 18.4,
            partnerDistanceKm: 31.2
        )
        let slice = course.routeSlice(from: 0, through: course.checkpoints[1].distanceKm)

        XCTAssertTrue(contains(coordinates.mine, in: region))
        XCTAssertTrue(contains(coordinates.partner, in: region))
        XCTAssertTrue(contains(course.checkpoints[0].point, in: region))
        XCTAssertTrue(contains(course.checkpoints[1].point, in: region))
        XCTAssertGreaterThan(slice.count, 8)
        XCTAssertLessThan(distanceToRouteKm(slice[slice.count / 2], on: course), 0.15)
        XCTAssertLessThan(region.span.latitudeDelta, 0.55)
        XCTAssertGreaterThan(region.span.latitudeDelta, 0.38)
        XCTAssertLessThan(region.span.longitudeDelta, 0.55)
        XCTAssertGreaterThan(region.center.latitude, course.checkpoints[1].point.latitude)
        XCTAssertLessThan(region.center.latitude, course.checkpoints[0].point.latitude)
        XCTAssertFalse(contains(course.checkpoints[3].point, in: region))
    }

    func testPairMapRegionContainsBothTravelersAndNextCheckpoint() {
        let course = JourneyCatalog.kanto
        let region = course.pairMapRegion(myDistanceKm: 18.4, partnerDistanceKm: 31.2)
        let coordinates = HomeDashboardMetrics.pairCoordinates(
            course: course,
            myDistanceKm: 18.4,
            partnerDistanceKm: 31.2
        )
        XCTAssertTrue(contains(coordinates.mine, in: region))
        XCTAssertTrue(contains(coordinates.partner, in: region))
        XCTAssertTrue(contains(course.checkpoints[0].point, in: region))
        XCTAssertTrue(contains(course.checkpoints[1].point, in: region))
        XCTAssertLessThan(region.span.latitudeDelta, 1.2)
        XCTAssertGreaterThan(region.span.latitudeDelta, 0.28)
    }

    private func contains(_ point: GeoPoint, in region: MKCoordinateRegion) -> Bool {
        abs(point.latitude - region.center.latitude) <= region.span.latitudeDelta / 2 + 0.0001
            && abs(point.longitude - region.center.longitude) <= region.span.longitudeDelta / 2 + 0.0001
    }

    private func distanceToRouteKm(_ point: GeoPoint, on course: JourneyCourse) -> Double {
        guard course.routePoints.count >= 2 else { return .infinity }
        var best = Double.infinity
        for index in 0..<(course.routePoints.count - 1) {
            best = min(
                best,
                distanceToSegmentKm(
                    point,
                    from: course.routePoints[index],
                    to: course.routePoints[index + 1]
                )
            )
        }
        return best
    }

    private func distanceToSegmentKm(_ point: GeoPoint, from start: GeoPoint, to end: GeoPoint) -> Double {
        let lat0 = ((start.latitude + end.latitude) / 2) * .pi / 180
        let metersPerDegLat = 111_320.0
        let metersPerDegLon = 111_320.0 * cos(lat0)
        let endX = (end.longitude - start.longitude) * metersPerDegLon
        let endY = (end.latitude - start.latitude) * metersPerDegLat
        let pointX = (point.longitude - start.longitude) * metersPerDegLon
        let pointY = (point.latitude - start.latitude) * metersPerDegLat
        let lengthSquared = endX * endX + endY * endY
        let t: Double
        if lengthSquared <= 1e-9 {
            t = 0
        } else {
            t = min(max((pointX * endX + pointY * endY) / lengthSquared, 0), 1)
        }
        let dx = pointX - endX * t
        let dy = pointY - endY * t
        return sqrt(dx * dx + dy * dy) / 1000
    }
}
