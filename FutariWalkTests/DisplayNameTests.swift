import XCTest
@testable import FutariWalk
import PairFitAPI

final class DisplayNameTests: XCTestCase {
    func testNamedPeopleKeepTheirDisplayNames() {
        XCTAssertEqual(ProfileIdentity.resolvedDisplayName("みお"), "みお")
        XCTAssertEqual(ProfileIdentity.resolvedPartnerName("あかり"), "あかり")
        XCTAssertEqual(DisplayNameConst.selfFallback, "あなた")
        XCTAssertEqual(DisplayNameConst.partnerFallback, "相手")
    }

    func testEmptyNamesUseFallbacks() {
        XCTAssertEqual(ProfileIdentity.resolvedDisplayName(""), "あなた")
        XCTAssertEqual(ProfileIdentity.resolvedDisplayName("   "), "あなた")
        XCTAssertEqual(ProfileIdentity.resolvedPartnerName(""), "相手")
        XCTAssertEqual(ProfileIdentity.resolvedPartnerName("  "), "相手")
        XCTAssertEqual(UserProfile.demo.resolvedDisplayName, "あなた")
        XCTAssertEqual(PartnerSnapshot.demo.resolvedDisplayName, "相手")
    }

    func testDistanceGapCopyUsesPartnerName() {
        let snapshot = HomeDashboardMetrics.pairJourney(
            course: JourneyCatalog.course(.kanto),
            myDistanceKm: 20,
            partnerDistanceKm: 7.2
        )
        XCTAssertEqual(snapshot.partnerGapSummary(partnerName: "あかり"), "あかりと 12.8 km 差")
        XCTAssertEqual(snapshot.partnerGapSummary(partnerName: ""), "相手と 12.8 km 差")
        XCTAssertEqual(snapshot.partnerGapSummary(partnerName: "   "), "相手と 12.8 km 差")
        XCTAssertEqual(snapshot.partnerGapTitle(partnerName: "あかり"), "あかりとの差")
        XCTAssertEqual(snapshot.partnerGapTitle(partnerName: ""), "相手との差")
    }

    func testHomeSummaryFallsBackWhenPartnerNameIsMissing() throws {
        let json = """
        {
          "period": "week",
          "period_start_date": "2026-12-21",
          "period_end_date": "2026-12-27",
          "me": {
            "user_id": "usr_me",
            "name": "  ",
            "gender": "female",
            "color_code": "#C25934",
            "body_stage": 3,
            "weight_change_kg": -0.2,
            "distance_km": 4.0
          },
          "partner": {
            "user_id": "usr_partner",
            "name": "",
            "gender": "male",
            "color_code": "#3A668C",
            "body_stage": 6,
            "weight_change_kg": -0.1,
            "distance_km": 3.0
          },
          "lead": {
            "weight": { "leader": "me", "diff_kg": 0.1 },
            "distance": { "leader": "me", "diff_km": 1.0 }
          },
          "weight_series": [],
          "distance_series": []
        }
        """
        let summary = try JSONDecoder().decode(HomeSummary.self, from: Data(json.utf8))
        let screen = HomeSummaryMapper.map(summary)
        XCTAssertEqual(screen.myName, "あなた")
        XCTAssertEqual(screen.partnerName, "相手")
    }

    func testHomeSummaryKeepsProvidedNames() throws {
        let summary = try JSONDecoder().decode(HomeSummary.self, from: Data(PairFitAPITests.homeSummaryExampleJSON.utf8))
        let screen = HomeSummaryMapper.map(summary)
        XCTAssertEqual(screen.myName, "あなた")
        XCTAssertEqual(screen.partnerName, "パートナー")
    }
}
