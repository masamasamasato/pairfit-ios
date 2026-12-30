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
        XCTAssertEqual(snapshot.partnerGapParts(partnerName: "ななちゃんだいすきです").name, "ななちゃんだいすきです")
        XCTAssertEqual(snapshot.partnerGapParts(partnerName: "ななちゃんだいすきです").suffix, "と 12.8 km 差")
        XCTAssertEqual(snapshot.partnerGapTitleParts(partnerName: "ななちゃんだいすきです").suffix, "との差")
    }

    func testSelfNamePrefersProfileThenSummaryThenFallback() {
        XCTAssertEqual(
            ProfileIdentity.preferredSelfDisplayName(profileName: "まさと", summaryName: "あなた"),
            "まさと"
        )
        XCTAssertEqual(
            ProfileIdentity.preferredSelfDisplayName(profileName: "  ", summaryName: "まさと"),
            "まさと"
        )
        XCTAssertEqual(
            ProfileIdentity.preferredSelfDisplayName(profileName: "", summaryName: "  "),
            "あなた"
        )
        XCTAssertEqual(
            ProfileIdentity.preferredSelfDisplayName(profileName: "", summaryName: nil),
            "あなた"
        )
    }

    func testComparisonAndRecordCopyUseDisplayNames() {
        XCTAssertEqual(
            HomeDashboardMetrics.namedWeightLeadBadgeText(
                myDelta: -0.6,
                partnerDelta: -0.4,
                myName: "みお",
                partnerName: "あかり"
            ),
            "みおが 0.2 kg リード"
        )
        XCTAssertEqual(
            HomeDashboardMetrics.namedWeightLeadBadgeText(
                myDelta: -0.3,
                partnerDelta: -0.5,
                myName: "",
                partnerName: ""
            ),
            "相手が 0.2 kg リード"
        )
        XCTAssertEqual(
            DashboardMetrics.namedLeadBadgeText(
                mine: 18.4,
                partner: 14.2,
                myName: "みお",
                partnerName: "あかり"
            ),
            "みおが 4.2 km リード"
        )
        XCTAssertEqual(
            DashboardMetrics.namedLeadBadgeText(
                mine: 10,
                partner: 12.5,
                myName: "みお",
                partnerName: "あかり"
            ),
            "あかりが 2.5 km リード"
        )
        let weightParts = HomeDashboardMetrics.namedWeightLeadParts(
            myDelta: -0.3,
            partnerDelta: -0.5,
            myName: "まさと",
            partnerName: "ななちゃんだいすきです"
        )
        XCTAssertEqual(weightParts.name, "ななちゃんだいすきです")
        XCTAssertEqual(weightParts.suffix, "が 0.2 kg リード")
        let distanceParts = DashboardMetrics.namedLeadParts(
            mine: 10,
            partner: 12.5,
            myName: "まさと",
            partnerName: "ななちゃんだいすきです"
        )
        XCTAssertEqual(distanceParts.name, "ななちゃんだいすきです")
        XCTAssertEqual(distanceParts.suffix, "が 2.5 km リード")
        XCTAssertEqual(ProfileIdentity.resolvedDisplayName("みお") + "の記録", "みおの記録")
        XCTAssertEqual(ProfileIdentity.resolvedDisplayName("") + "の記録はまだありません", "あなたの記録はまだありません")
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
