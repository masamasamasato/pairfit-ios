import XCTest
@testable import FutariWalk

final class ProfileSheetLayoutTests: XCTestCase {
    func testAvatarUsesMostOfTheScreenWithoutCoveringPeekSheet() {
        let side = ProfileSheetLayout.avatarSide(screenHeight: 874, stageWidth: 402, stageHeight: 700)
        XCTAssertGreaterThanOrEqual(side, 874 * 0.55)
        XCTAssertLessThanOrEqual(side, 874 * 0.65)
        XCTAssertLessThanOrEqual(side, 700 - ProfileSheetLayout.peekHeight)
        XCTAssertEqual(side, 874 * 0.60, accuracy: 0.5)
    }

    func testDragUpFromPeekExpandsAndDragDownFromExpandedCollapses() {
        XCTAssertEqual(
            ProfileSheetLayout.snap(from: .peek, translation: -60, predictedTranslation: -80),
            .expanded
        )
        XCTAssertEqual(
            ProfileSheetLayout.snap(from: .peek, translation: -12, predictedTranslation: -20),
            .peek
        )
        XCTAssertEqual(
            ProfileSheetLayout.snap(from: .expanded, translation: 70, predictedTranslation: 90),
            .peek
        )
        XCTAssertEqual(
            ProfileSheetLayout.snap(from: .expanded, translation: 10, predictedTranslation: 16),
            .expanded
        )
    }

    func testLiveHeightStaysBetweenPeekAndExpanded() {
        let expanded: CGFloat = 480
        XCTAssertEqual(
            ProfileSheetLayout.liveHeight(detent: .peek, dragTranslation: -40, expandedHeight: expanded),
            ProfileSheetLayout.peekHeight + 40
        )
        XCTAssertEqual(
            ProfileSheetLayout.liveHeight(detent: .peek, dragTranslation: 30, expandedHeight: expanded),
            ProfileSheetLayout.peekHeight
        )
        XCTAssertEqual(
            ProfileSheetLayout.liveHeight(detent: .expanded, dragTranslation: -80, expandedHeight: expanded),
            expanded
        )
        XCTAssertEqual(ProfileSheetLayout.toggled(.peek), .expanded)
        XCTAssertEqual(ProfileSheetLayout.toggled(.expanded), .peek)
    }
}
