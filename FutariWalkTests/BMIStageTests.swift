import XCTest
@testable import FutariWalk

final class BMIStageTests: XCTestCase {
    func testStage1Underweight() {
        XCTAssertEqual(BMICalculator.stage(for: 17.0), .stage1)
        XCTAssertEqual(BMICalculator.stage(for: 18.49), .stage1)
    }

    func testStage2LowerNormal() {
        XCTAssertEqual(BMICalculator.stage(for: 18.5), .stage2)
        XCTAssertEqual(BMICalculator.stage(for: 21.99), .stage2)
    }

    func testStage3UpperNormal() {
        XCTAssertEqual(BMICalculator.stage(for: 22.0), .stage3)
        XCTAssertEqual(BMICalculator.stage(for: 24.99), .stage3)
    }

    func testStage4Overweight() {
        XCTAssertEqual(BMICalculator.stage(for: 25.0), .stage4)
        XCTAssertEqual(BMICalculator.stage(for: 29.99), .stage4)
    }

    func testStage5Obese() {
        XCTAssertEqual(BMICalculator.stage(for: 30.0), .stage5)
        XCTAssertEqual(BMICalculator.stage(for: 34.2), .stage5)
    }

    func testAllFiveStagesAreCovered() {
        XCTAssertEqual(BMIStage.allCases.map(\.rawValue), [1, 2, 3, 4, 5])
    }
}
