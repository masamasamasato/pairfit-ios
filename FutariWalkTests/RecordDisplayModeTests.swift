import XCTest
@testable import FutariWalk

final class RecordDisplayModeTests: XCTestCase {
    func testDefaultModeIsChart() {
        XCTAssertEqual(RecordDisplayMode.default, .chart)
        XCTAssertEqual(RecordDisplayMode.allCases.map(\.title), ["グラフ", "履歴"])
    }

    func testChartModeShowsOnlyChart() {
        XCTAssertTrue(RecordDisplayMode.chart.showsChart)
        XCTAssertFalse(RecordDisplayMode.chart.showsHistory)
    }

    func testHistoryModeShowsOnlyHistory() {
        XCTAssertTrue(RecordDisplayMode.history.showsHistory)
        XCTAssertFalse(RecordDisplayMode.history.showsChart)
    }
}
