import XCTest
@testable import FutariWalk

final class ProfileMenuTests: XCTestCase {
    func testProfileSheetKeepsDailyItemsAndMovesRareSettingsAway() {
        XCTAssertEqual(
            ProfileMenu.sheetItems,
            [.weight, .targetWeight, .partner, .dataManagement]
        )
        XCTAssertFalse(ProfileMenu.sheetItems.map(\.title).contains("性別"))
        XCTAssertFalse(ProfileMenu.sheetItems.map(\.title).contains("身長"))
        XCTAssertEqual(ProfileMenu.dataManagementSummary, "")
    }

    func testDataManagementCollectsGenderHeightAndReset() {
        XCTAssertEqual(
            ProfileMenu.dataManagementItems,
            [.displayName, .residence, .gender, .height, .imageColor, .journeyReset]
        )
        XCTAssertEqual(DataManagementItem.journeyReset.title, "旅チャレンジの記録")
    }

    func testGenderDraftDoesNotChangeOriginalUntilSaved() {
        var draft = GenderDraft(original: .female)
        draft.value = .male
        XCTAssertTrue(draft.hasChanges)
        XCTAssertEqual(draft.original, .female)
        draft.discard()
        XCTAssertEqual(draft.value, .female)
        XCTAssertFalse(draft.hasChanges)
    }
}
