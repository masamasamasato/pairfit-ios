import XCTest
@testable import FutariWalk

final class PrivacySharingTests: XCTestCase {
    func testDefaultPrivacyIsDeltaOnly() {
        XCTAssertEqual(PrivacyLevel.default, .deltaOnly)
        XCTAssertEqual(UserProfile.demo.privacyLevel, .deltaOnly)
    }

    func testLevel1HidesAbsoluteAndDelta() {
        let shared = PrivacySharing.convert(currentKg: 62.0, baselineKg: 63.4, level: .hidden)
        XCTAssertNil(shared.absoluteKg)
        XCTAssertNil(shared.deltaKg)
        XCTAssertFalse(shared.showsAbsolute)
        XCTAssertFalse(shared.showsDelta)
        XCTAssertEqual(shared.displayText, "非公開")
    }

    func testLevel2ShowsDeltaOnly() {
        let shared = PrivacySharing.convert(currentKg: 62.0, baselineKg: 63.4, level: .deltaOnly)
        XCTAssertNil(shared.absoluteKg)
        XCTAssertEqual(shared.deltaKg, -1.4)
        XCTAssertFalse(shared.showsAbsolute)
        XCTAssertTrue(shared.showsDelta)
        XCTAssertEqual(shared.displayText, "-1.4 kg")
    }

    func testLevel3ShowsAbsoluteAndDelta() {
        let shared = PrivacySharing.convert(currentKg: 62.0, baselineKg: 63.4, level: .full)
        XCTAssertEqual(shared.absoluteKg, 62.0)
        XCTAssertEqual(shared.deltaKg, -1.4)
        XCTAssertTrue(shared.showsAbsolute)
        XCTAssertTrue(shared.showsDelta)
        XCTAssertEqual(shared.displayText, "62.0 kg（-1.4 kg）")
    }

    func testPositiveDeltaFormatting() {
        XCTAssertEqual(PrivacySharing.formatDelta(0.3), "+0.3 kg")
        XCTAssertEqual(PrivacySharing.formatDelta(-0.9), "-0.9 kg")
    }
}
