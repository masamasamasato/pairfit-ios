import XCTest
@testable import FutariWalk

final class AvatarVideoTests: XCTestCase {
    func testBundledGenderStageVideosExistInMainBundle() {
        for gender in [Gender.male, Gender.female] {
            for index in 1...10 {
                let name = "\(gender.rawValue)_stage\(index)"
                let url = Bundle.main.url(forResource: name, withExtension: "mp4")
                XCTAssertNotNil(url, "Bundle.main に \(name).mp4 がありません")
            }
        }
    }

    func testLegacyUngenderedStageVideosAreRemoved() {
        for index in 1...10 {
            XCTAssertNil(
                Bundle.main.url(forResource: "stage\(index)", withExtension: "mp4"),
                "旧 stage\(index).mp4 がバンドルに残っています"
            )
        }
    }

    func testCatalogResolvesAllGenderStageVideos() {
        XCTAssertEqual(AvatarVideoStage.allCases.map(\.rawValue), Array(1...10))
        XCTAssertEqual(Gender.allCases.map(\.rawValue), ["female", "male", "other"])
        for gender in Gender.allCases {
            for stage in AvatarVideoStage.allCases {
                let expected = "\(gender.avatarGender.rawValue)_stage\(stage.rawValue).mp4"
                let url = AvatarVideoCatalog.url(for: gender, stage: stage)
                XCTAssertNotNil(url, "\(expected) を解決できません")
                XCTAssertEqual(url?.lastPathComponent, expected)
            }
        }
    }

    func testGenderAndStageToFilenameMapping() {
        XCTAssertEqual(AvatarVideoCatalog.resourceName(for: .male, stage: .stage1), "male_stage1")
        XCTAssertEqual(AvatarVideoCatalog.resourceName(for: .male, stage: .stage10), "male_stage10")
        XCTAssertEqual(AvatarVideoCatalog.resourceName(for: .female, stage: .stage1), "female_stage1")
        XCTAssertEqual(AvatarVideoCatalog.resourceName(for: .female, stage: .stage6), "female_stage6")
        XCTAssertEqual(AvatarVideoCatalog.resourceName(for: .female, stage: .stage10), "female_stage10")
        XCTAssertEqual(AvatarVideoCatalog.resourceName(for: .other, stage: .stage1), "female_stage1")
        XCTAssertEqual(AvatarVideoCatalog.resourceName(for: .other, stage: .stage10), "female_stage10")
    }

    func testGenderSwitchSelectsMatchingAsset() {
        let bmi = BMICalculator.bmi(weightKg: 88, heightCm: 165)
        XCTAssertEqual(
            AvatarVideoCatalog.url(for: .male, bmi: bmi)?.lastPathComponent,
            "male_stage1.mp4"
        )
        XCTAssertEqual(
            AvatarVideoCatalog.url(for: .female, bmi: bmi)?.lastPathComponent,
            "female_stage1.mp4"
        )
    }

    func testGenderTitlesAreJapanese() {
        XCTAssertEqual(Gender.male.title, "男性")
        XCTAssertEqual(Gender.female.title, "女性")
        XCTAssertEqual(Gender.other.title, "その他")
    }

    func testPairStageLabelIsJapaneseAndHidesBodyNumbers() {
        for stage in AvatarVideoStage.allCases {
            XCTAssertEqual(stage.pairStageLabel, "ステージ \(stage.rawValue) / 10")
            XCTAssertFalse(stage.pairStageLabel.contains("kg"))
            XCTAssertFalse(stage.pairStageLabel.localizedCaseInsensitiveContains("BMI"))
        }
        XCTAssertEqual(AvatarVideoStage.stage4.pairStageLabel, "ステージ 4 / 10")
        XCTAssertEqual(AvatarVideoStage.stage5.pairStageLabel, "ステージ 5 / 10")
    }

    func testDemoPairStagesFollowAvatarVideosWithoutShowingWeight() {
        let demo = CoupleSnapshot.demo
        let myStage = AvatarVideoStage.stage(forBMI: demo.profile.bmi)
        let partnerStage = AvatarVideoStage.stage(forBMI: demo.partner.bmi)

        XCTAssertEqual(myStage, .stage7)
        XCTAssertEqual(partnerStage, .stage7)
        XCTAssertEqual(myStage.pairStageLabel, "ステージ 7 / 10")
        XCTAssertEqual(partnerStage.pairStageLabel, "ステージ 7 / 10")
        XCTAssertEqual(
            AvatarVideoCatalog.url(for: demo.profile.gender, stage: myStage)?.lastPathComponent,
            "female_stage7.mp4"
        )
        XCTAssertEqual(
            AvatarVideoCatalog.url(for: demo.partner.gender, stage: partnerStage)?.lastPathComponent,
            "male_stage7.mp4"
        )
    }

    func testGenderPersistsAcrossLocalReload() async throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("futariwalk-gender-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }

        let sync = LocalCoupleSyncService(fileURL: url)
        var snapshot = CoupleSnapshot.demo
        snapshot.profile.gender = .male
        try await sync.saveSnapshot(snapshot)
        let maleLoaded = try await sync.loadSnapshot()
        XCTAssertEqual(maleLoaded.profile.gender, .male)

        snapshot.profile.gender = .female
        try await sync.saveSnapshot(snapshot)
        let femaleLoaded = try await sync.loadSnapshot()
        XCTAssertEqual(femaleLoaded.profile.gender, .female)

        snapshot.profile.gender = .other
        try await sync.saveSnapshot(snapshot)
        let otherLoaded = try await sync.loadSnapshot()
        XCTAssertEqual(otherLoaded.profile.gender, .other)
    }

    func testTenStageBMIBoundaries() {
        XCTAssertEqual(AvatarVideoStage.stage(forBMI: 32.0), .stage1)
        XCTAssertEqual(AvatarVideoStage.stage(forBMI: 31.99), .stage2)
        XCTAssertEqual(AvatarVideoStage.stage(forBMI: 30.0), .stage2)
        XCTAssertEqual(AvatarVideoStage.stage(forBMI: 29.99), .stage3)
        XCTAssertEqual(AvatarVideoStage.stage(forBMI: 28.0), .stage3)
        XCTAssertEqual(AvatarVideoStage.stage(forBMI: 27.99), .stage4)
        XCTAssertEqual(AvatarVideoStage.stage(forBMI: 26.5), .stage4)
        XCTAssertEqual(AvatarVideoStage.stage(forBMI: 26.49), .stage5)
        XCTAssertEqual(AvatarVideoStage.stage(forBMI: 25.0), .stage5)
        XCTAssertEqual(AvatarVideoStage.stage(forBMI: 24.99), .stage6)
        XCTAssertEqual(AvatarVideoStage.stage(forBMI: 23.5), .stage6)
        XCTAssertEqual(AvatarVideoStage.stage(forBMI: 23.49), .stage7)
        XCTAssertEqual(AvatarVideoStage.stage(forBMI: 22.0), .stage7)
        XCTAssertEqual(AvatarVideoStage.stage(forBMI: 21.99), .stage8)
        XCTAssertEqual(AvatarVideoStage.stage(forBMI: 20.5), .stage8)
        XCTAssertEqual(AvatarVideoStage.stage(forBMI: 20.49), .stage9)
        XCTAssertEqual(AvatarVideoStage.stage(forBMI: 19.0), .stage9)
        XCTAssertEqual(AvatarVideoStage.stage(forBMI: 18.99), .stage10)
        XCTAssertEqual(AvatarVideoStage.stage(forBMI: 17.0), .stage10)
    }

    func testScreenshotWeightsMapToRequestedStages() {
        let stage1 = BMICalculator.bmi(weightKg: 88, heightCm: 165)
        XCTAssertGreaterThanOrEqual(stage1, 32.0)
        XCTAssertEqual(AvatarVideoStage.stage(forBMI: stage1), .stage1)
        XCTAssertEqual(AvatarVideoCatalog.url(for: .male, bmi: stage1)?.lastPathComponent, "male_stage1.mp4")
        XCTAssertEqual(AvatarVideoCatalog.url(for: .female, bmi: stage1)?.lastPathComponent, "female_stage1.mp4")

        let stage6 = BMICalculator.bmi(weightKg: 65, heightCm: 165)
        XCTAssertGreaterThanOrEqual(stage6, 23.5)
        XCTAssertLessThan(stage6, 25.0)
        XCTAssertEqual(AvatarVideoStage.stage(forBMI: stage6), .stage6)
        XCTAssertEqual(AvatarVideoCatalog.url(for: .male, bmi: stage6)?.lastPathComponent, "male_stage6.mp4")
        XCTAssertEqual(AvatarVideoCatalog.url(for: .female, bmi: stage6)?.lastPathComponent, "female_stage6.mp4")

        let stage10 = BMICalculator.bmi(weightKg: 50, heightCm: 165)
        XCTAssertLessThan(stage10, 19.0)
        XCTAssertEqual(AvatarVideoStage.stage(forBMI: stage10), .stage10)
        XCTAssertEqual(AvatarVideoCatalog.url(for: .male, bmi: stage10)?.lastPathComponent, "male_stage10.mp4")
        XCTAssertEqual(AvatarVideoCatalog.url(for: .female, bmi: stage10)?.lastPathComponent, "female_stage10.mp4")
    }
}
