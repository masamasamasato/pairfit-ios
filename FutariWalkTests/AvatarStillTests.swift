import XCTest
@testable import FutariWalk

final class AvatarStillTests: XCTestCase {
    func testAllFortyStillImagesAreBundled() {
        var count = 0
        for gender in [Gender.male, Gender.female] {
            for stage in AvatarStage.allCases {
                for blinking in [false, true] {
                    let name = AvatarCatalog.resourceName(for: gender, stage: stage, blinking: blinking)
                    let url = Bundle.main.url(forResource: name, withExtension: "png")
                    XCTAssertNotNil(url, "Bundle.main に \(name).png がありません")
                    XCTAssertNotNil(AvatarCatalog.image(named: name), "\(name).png を画像として読めません")
                    count += 1
                }
            }
        }
        XCTAssertEqual(count, 40)
    }

    func testLegacyAvatarVideosAreRemovedFromBundle() {
        for gender in [Gender.male, Gender.female] {
            for index in 1...10 {
                let name = "\(gender.rawValue)_stage\(index)"
                XCTAssertNil(
                    Bundle.main.url(forResource: name, withExtension: "mp4"),
                    "旧 \(name).mp4 がバンドルに残っています"
                )
            }
        }
        for index in 1...10 {
            XCTAssertNil(
                Bundle.main.url(forResource: "stage\(index)", withExtension: "mp4"),
                "旧 stage\(index).mp4 がバンドルに残っています"
            )
        }
    }

    func testCatalogResolvesAllGenderStageStills() {
        XCTAssertEqual(AvatarStage.allCases.map(\.rawValue), Array(1...10))
        XCTAssertEqual(Gender.allCases.map(\.rawValue), ["female", "male", "other"])
        for gender in Gender.allCases {
            for stage in AvatarStage.allCases {
                let expected = "\(gender.avatarGender.rawValue)_stage\(stage.rawValue).png"
                let url = AvatarCatalog.url(for: gender, stage: stage)
                XCTAssertNotNil(url, "\(expected) を解決できません")
                XCTAssertEqual(url?.lastPathComponent, expected)

                let blinkExpected = "\(gender.avatarGender.rawValue)_stage\(stage.rawValue)_blink.png"
                let blinkURL = AvatarCatalog.url(for: gender, stage: stage, blinking: true)
                XCTAssertNotNil(blinkURL, "\(blinkExpected) を解決できません")
                XCTAssertEqual(blinkURL?.lastPathComponent, blinkExpected)
            }
        }
    }

    func testGenderAndStageToFilenameMapping() {
        XCTAssertEqual(AvatarCatalog.resourceName(for: .male, stage: .stage1), "male_stage1")
        XCTAssertEqual(AvatarCatalog.resourceName(for: .male, stage: .stage10), "male_stage10")
        XCTAssertEqual(AvatarCatalog.resourceName(for: .female, stage: .stage1), "female_stage1")
        XCTAssertEqual(AvatarCatalog.resourceName(for: .female, stage: .stage6), "female_stage6")
        XCTAssertEqual(AvatarCatalog.resourceName(for: .female, stage: .stage10), "female_stage10")
        XCTAssertEqual(AvatarCatalog.resourceName(for: .other, stage: .stage1), "female_stage1")
        XCTAssertEqual(AvatarCatalog.resourceName(for: .other, stage: .stage10), "female_stage10")
        XCTAssertEqual(AvatarCatalog.resourceName(for: .male, stage: .stage7, blinking: true), "male_stage7_blink")
        XCTAssertEqual(AvatarCatalog.resourceName(for: .female, stage: .stage3, blinking: true), "female_stage3_blink")
        XCTAssertEqual(AvatarCatalog.resourceName(for: .other, stage: .stage7, blinking: true), "female_stage7_blink")
    }

    func testGenderSwitchSelectsMatchingAsset() {
        let bmi = BMICalculator.bmi(weightKg: 88, heightCm: 165)
        XCTAssertEqual(
            AvatarCatalog.url(for: .male, bmi: bmi)?.lastPathComponent,
            "male_stage1.png"
        )
        XCTAssertEqual(
            AvatarCatalog.url(for: .female, bmi: bmi)?.lastPathComponent,
            "female_stage1.png"
        )
    }

    func testGenderTitlesAreJapanese() {
        XCTAssertEqual(Gender.male.title, "男性")
        XCTAssertEqual(Gender.female.title, "女性")
        XCTAssertEqual(Gender.other.title, "その他")
    }

    func testPairStageLabelIsJapaneseAndHidesBodyNumbers() {
        for stage in AvatarStage.allCases {
            XCTAssertEqual(stage.pairStageLabel, "ステージ \(stage.rawValue) / 10")
            XCTAssertFalse(stage.pairStageLabel.contains("kg"))
            XCTAssertFalse(stage.pairStageLabel.localizedCaseInsensitiveContains("BMI"))
        }
        XCTAssertEqual(AvatarStage.stage4.pairStageLabel, "ステージ 4 / 10")
        XCTAssertEqual(AvatarStage.stage5.pairStageLabel, "ステージ 5 / 10")
    }

    func testDemoPairStagesFollowAvatarStillsWithoutShowingWeight() {
        let demo = CoupleSnapshot.demo
        let myStage = AvatarStage.stage(forBMI: demo.profile.bmi)
        let partnerStage = AvatarStage.stage(forBMI: demo.partner.bmi)

        XCTAssertEqual(myStage, .stage7)
        XCTAssertEqual(partnerStage, .stage7)
        XCTAssertEqual(myStage.pairStageLabel, "ステージ 7 / 10")
        XCTAssertEqual(partnerStage.pairStageLabel, "ステージ 7 / 10")
        XCTAssertEqual(
            AvatarCatalog.url(for: demo.profile.gender, stage: myStage)?.lastPathComponent,
            "female_stage7.png"
        )
        XCTAssertEqual(
            AvatarCatalog.url(for: demo.partner.gender, stage: partnerStage)?.lastPathComponent,
            "male_stage7.png"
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
        XCTAssertEqual(AvatarStage.stage(forBMI: 32.0), .stage1)
        XCTAssertEqual(AvatarStage.stage(forBMI: 31.99), .stage2)
        XCTAssertEqual(AvatarStage.stage(forBMI: 30.0), .stage2)
        XCTAssertEqual(AvatarStage.stage(forBMI: 29.99), .stage3)
        XCTAssertEqual(AvatarStage.stage(forBMI: 28.0), .stage3)
        XCTAssertEqual(AvatarStage.stage(forBMI: 27.99), .stage4)
        XCTAssertEqual(AvatarStage.stage(forBMI: 26.5), .stage4)
        XCTAssertEqual(AvatarStage.stage(forBMI: 26.49), .stage5)
        XCTAssertEqual(AvatarStage.stage(forBMI: 25.0), .stage5)
        XCTAssertEqual(AvatarStage.stage(forBMI: 24.99), .stage6)
        XCTAssertEqual(AvatarStage.stage(forBMI: 23.5), .stage6)
        XCTAssertEqual(AvatarStage.stage(forBMI: 23.49), .stage7)
        XCTAssertEqual(AvatarStage.stage(forBMI: 22.0), .stage7)
        XCTAssertEqual(AvatarStage.stage(forBMI: 21.99), .stage8)
        XCTAssertEqual(AvatarStage.stage(forBMI: 20.5), .stage8)
        XCTAssertEqual(AvatarStage.stage(forBMI: 20.49), .stage9)
        XCTAssertEqual(AvatarStage.stage(forBMI: 19.0), .stage9)
        XCTAssertEqual(AvatarStage.stage(forBMI: 18.99), .stage10)
        XCTAssertEqual(AvatarStage.stage(forBMI: 17.0), .stage10)
    }

    func testScreenshotWeightsMapToRequestedStages() {
        let stage1 = BMICalculator.bmi(weightKg: 88, heightCm: 165)
        XCTAssertGreaterThanOrEqual(stage1, 32.0)
        XCTAssertEqual(AvatarStage.stage(forBMI: stage1), .stage1)
        XCTAssertEqual(AvatarCatalog.url(for: .male, bmi: stage1)?.lastPathComponent, "male_stage1.png")
        XCTAssertEqual(AvatarCatalog.url(for: .female, bmi: stage1)?.lastPathComponent, "female_stage1.png")

        let stage6 = BMICalculator.bmi(weightKg: 65, heightCm: 165)
        XCTAssertGreaterThanOrEqual(stage6, 23.5)
        XCTAssertLessThan(stage6, 25.0)
        XCTAssertEqual(AvatarStage.stage(forBMI: stage6), .stage6)
        XCTAssertEqual(AvatarCatalog.url(for: .male, bmi: stage6)?.lastPathComponent, "male_stage6.png")
        XCTAssertEqual(AvatarCatalog.url(for: .female, bmi: stage6)?.lastPathComponent, "female_stage6.png")

        let stage10 = BMICalculator.bmi(weightKg: 50, heightCm: 165)
        XCTAssertLessThan(stage10, 19.0)
        XCTAssertEqual(AvatarStage.stage(forBMI: stage10), .stage10)
        XCTAssertEqual(AvatarCatalog.url(for: .male, bmi: stage10)?.lastPathComponent, "male_stage10.png")
        XCTAssertEqual(AvatarCatalog.url(for: .female, bmi: stage10)?.lastPathComponent, "female_stage10.png")
    }

    func testBlinkIntervalStaysWithinRange() {
        var rng = SeededGenerator(seed: 42)
        for _ in 0..<200 {
            let interval = AvatarMotion.nextBlinkInterval(using: &rng)
            XCTAssertGreaterThanOrEqual(interval, AvatarMotion.blinkIntervalMin)
            XCTAssertLessThanOrEqual(interval, AvatarMotion.blinkIntervalMax)
        }
        XCTAssertEqual(AvatarMotion.blinkDuration, 0.133, accuracy: 0.0001)
        XCTAssertEqual(AvatarMotion.doubleBlinkDelay, 0.3, accuracy: 0.0001)
        XCTAssertEqual(AvatarMotion.doubleBlinkChance, 0.2, accuracy: 0.0001)
    }

    func testReduceMotionStopsBreathingAndSway() {
        for gender in [Gender.male, Gender.female, Gender.other] {
            for step in 0...40 {
                let time = Double(step) * 0.25
                let pose = AvatarMotion.pose(gender: gender, time: time, reduceMotion: true)
                XCTAssertEqual(pose.offsetY, 0, accuracy: 0.0001)
                XCTAssertEqual(pose.rotationDegrees, 0, accuracy: 0.0001)
            }
        }
    }

    func testBreathingAndSwayUseSpecifiedAmplitudesAndPeriods() {
        XCTAssertEqual(AvatarMotion.breathAmplitude, 1.5, accuracy: 0.0001)
        XCTAssertEqual(AvatarMotion.breathPeriod(for: .male), 3.8, accuracy: 0.0001)
        XCTAssertEqual(AvatarMotion.breathPeriod(for: .female), 3.6, accuracy: 0.0001)
        XCTAssertEqual(AvatarMotion.swayAmplitude(for: .male), 0.4, accuracy: 0.0001)
        XCTAssertEqual(AvatarMotion.swayAmplitude(for: .female), 0.35, accuracy: 0.0001)
        XCTAssertEqual(AvatarMotion.swayPeriod(for: .male), 5.2, accuracy: 0.0001)
        XCTAssertEqual(AvatarMotion.swayPeriod(for: .female), 4.7, accuracy: 0.0001)

        let malePeak = AvatarMotion.pose(gender: .male, time: 3.8 / 4, reduceMotion: false)
        XCTAssertEqual(malePeak.offsetY, 1.5, accuracy: 0.001)

        let femalePeak = AvatarMotion.pose(gender: .female, time: 3.6 / 4, reduceMotion: false)
        XCTAssertEqual(femalePeak.offsetY, 1.5, accuracy: 0.001)
    }

    func testCroppedAvatarHiddenFromScrollViewportStopsPlayback() {
        let columnWidth: CGFloat = 160
        let viewport = CGRect(x: 0, y: 120, width: 390, height: 640)
        let visibleHeight = HomePairLayout.figureVisibleHeight(columnWidth: columnWidth)
        let frames = AvatarVisibility.homeCroppedFrames(
            croppedOrigin: CGPoint(x: 16, y: viewport.minY - visibleHeight - 8),
            columnWidth: columnWidth
        )

        XCTAssertLessThanOrEqual(frames.cropped.maxY, viewport.minY)
        XCTAssertFalse(
            AvatarVisibility.isPlaybackVisible(croppedFrame: frames.cropped, viewport: viewport),
            "切り抜き後のアバターがスクロール表示領域から完全に隠れたら停止する"
        )
        XCTAssertTrue(
            viewport.intersects(frames.canvas),
            "クロップ前キャンバスはまだ表示領域と交差しうる"
        )
        XCTAssertTrue(
            AvatarVisibility.isPlaybackVisible(croppedFrame: frames.canvas, viewport: viewport),
            "クロップ前キャンバスだけで判定すると止まらない"
        )
    }

    func testCroppedAvatarIntersectingScrollViewportKeepsPlayback() {
        let viewport = CGRect(x: 0, y: 120, width: 390, height: 640)
        let cropped = CGRect(x: 16, y: 140, width: 160, height: 180)
        XCTAssertTrue(AvatarVisibility.isPlaybackVisible(croppedFrame: cropped, viewport: viewport))
    }

    func testPlaybackVisibilityRequiresPositiveIntersection() {
        let viewport = CGRect(x: 0, y: 100, width: 390, height: 700)
        let touching = CGRect(x: 20, y: 40, width: 160, height: 60)
        XCTAssertEqual(touching.maxY, viewport.minY)
        XCTAssertFalse(AvatarVisibility.isPlaybackVisible(croppedFrame: touching, viewport: viewport))

        let overlapping = CGRect(x: 20, y: 40, width: 160, height: 80)
        XCTAssertTrue(AvatarVisibility.isPlaybackVisible(croppedFrame: overlapping, viewport: viewport))
    }
}

private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
