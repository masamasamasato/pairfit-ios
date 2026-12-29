import XCTest
@testable import FutariWalk

final class BMICalculatorTests: XCTestCase {
    func testBMICalculation() {
        let bmi = BMICalculator.bmi(weightKg: 62.0, heightCm: 165)
        XCTAssertEqual(bmi, 22.773186409550046, accuracy: 0.0001)
    }

    func testBMIForClassicExample() {
        let bmi = BMICalculator.bmi(weightKg: 65.0, heightCm: 170)
        XCTAssertEqual(bmi, 22.49134948096886, accuracy: 0.0001)
    }

    func testBMIZeroHeightIsSafe() {
        XCTAssertEqual(BMICalculator.bmi(weightKg: 60, heightCm: 0), 0)
    }

    func testMorphFactorIsContinuousAndClamped() {
        XCTAssertEqual(BMICalculator.morphFactor(for: 16), 0, accuracy: 0.0001)
        XCTAssertEqual(BMICalculator.morphFactor(for: 35), 1, accuracy: 0.0001)
        XCTAssertEqual(BMICalculator.morphFactor(for: 10), 0, accuracy: 0.0001)
        XCTAssertEqual(BMICalculator.morphFactor(for: 40), 1, accuracy: 0.0001)
        let mid = BMICalculator.morphFactor(for: 25.5)
        XCTAssertGreaterThan(mid, 0.4)
        XCTAssertLessThan(mid, 0.6)
    }

    func testInterpolatedStageMovesSmoothlyAcrossBoundary() {
        let below = BMICalculator.interpolatedStageValue(for: 21.9)
        let above = BMICalculator.interpolatedStageValue(for: 22.1)
        XCTAssertLessThan(below, 3.0)
        XCTAssertGreaterThan(above, 3.0)
        XCTAssertLessThan(above - below, 0.2)
    }
}
