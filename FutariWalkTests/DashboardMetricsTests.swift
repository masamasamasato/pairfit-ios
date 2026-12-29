import XCTest
@testable import FutariWalk

final class DashboardMetricsTests: XCTestCase {
    func testGoalBadgeShowsRemainingLoss() {
        XCTAssertEqual(DashboardMetrics.goalBadgeText(current: 62.0, target: 58.0), "目標まで -4.0 kg")
        XCTAssertEqual(DashboardMetrics.goalBadgeText(current: 58.0, target: 58.0), "目標達成")
        XCTAssertEqual(DashboardMetrics.goalBadgeText(current: 57.4, target: 58.0), "目標達成")
    }

    func testLeadBadgeUsesWeeklyDistanceGap() {
        XCTAssertEqual(DashboardMetrics.leadBadgeText(mine: 18.4, partner: 14.2), "+4.2 km リード")
        XCTAssertEqual(DashboardMetrics.leadBadgeText(mine: 10.0, partner: 12.5), "あと 2.5 km")
        XCTAssertEqual(DashboardMetrics.leadBadgeText(mine: 11.0, partner: 11.0), "同点")
    }

    func testTrendPillAndInitials() {
        XCTAssertEqual(DashboardMetrics.trendPillText(delta: -1.4), "▼ -1.4 kg")
        XCTAssertEqual(DashboardMetrics.trendPillText(delta: 0.2), "▲ +0.2 kg")
        XCTAssertEqual(DashboardMetrics.initial(from: "あなた"), "あ")
        XCTAssertEqual(DashboardMetrics.shareRatio(mine: 18.4, partner: 14.2), 18.4 / 32.6, accuracy: 0.0001)
    }
}
