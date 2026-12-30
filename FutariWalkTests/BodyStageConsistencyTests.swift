import XCTest
@testable import FutariWalk

final class BodyStageConsistencyTests: XCTestCase {
    private let demoBMI = BMICalculator.bmi(weightKg: 62.0, heightCm: 165)

    func testWeekMonthAndStartKeepTheSameSelfStage() {
        let summaryStageByPeriod: [HomeBattlePeriod: Int] = [
            .week: 2,
            .month: 7,
            .start: 4
        ]
        let stages = HomeBattlePeriod.allCases.map { period in
            AvatarStage.homeSelfStage(
                period: period,
                summaryStage: summaryStageByPeriod[period],
                bmi: demoBMI
            )
        }
        XCTAssertEqual(Set(stages).count, 1)
        XCTAssertEqual(stages.first, AvatarStage.currentBodyStage(bmi: demoBMI))
    }

    func testHomeAndProfileUseTheSameCurrentBodyStage() {
        let profileStage = AvatarStage.currentBodyStage(bmi: demoBMI)
        for period in HomeBattlePeriod.allCases {
            let homeStage = AvatarStage.homeSelfStage(
                period: period,
                summaryStage: 2,
                bmi: demoBMI
            )
            XCTAssertEqual(homeStage, profileStage)
        }
        XCTAssertEqual(profileStage, .stage7)
    }
}
