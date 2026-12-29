import XCTest
@testable import FutariWalk

final class BodyMetricsTests: XCTestCase {
    func testDisplayNameIsPairFit() {
        XCTAssertEqual(AppIdentity.displayName, "PairFit")
        let bundle = Bundle(for: AppModel.self)
        XCTAssertEqual(bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String, "PairFit")
        XCTAssertEqual(bundle.object(forInfoDictionaryKey: "CFBundleName") as? String, "PairFit")
    }

    func testHeightAndWeightAreClampedToEditableRange() {
        XCTAssertEqual(BodyMetrics.clampedHeight(120), 140)
        XCTAssertEqual(BodyMetrics.clampedHeight(165.4), 165)
        XCTAssertEqual(BodyMetrics.clampedHeight(210), 200)
        XCTAssertEqual(BodyMetrics.clampedWeight(30), 40)
        XCTAssertEqual(BodyMetrics.clampedWeight(62.04), 62.0)
        XCTAssertEqual(BodyMetrics.clampedWeight(180), 120)
    }

    func testDraftDoesNotChangeOriginalUntilSaved() {
        var draft = BodyMetricDraft(original: 165)
        draft.value = 170
        XCTAssertTrue(draft.hasChanges)
        XCTAssertEqual(draft.original, 165)
        draft.discard()
        XCTAssertEqual(draft.value, 165)
        XCTAssertFalse(draft.hasChanges)
    }
}
