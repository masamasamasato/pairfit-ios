import UIKit
import XCTest
@testable import FutariWalk

final class AvatarStillTests: XCTestCase {
    func testAllTwoHundredFortyVariantImagesAreBundled() {
        var count = 0
        for gender in [Gender.male, Gender.female] {
            for stage in AvatarStage.allCases {
                for index in 0..<AvatarPlaybackConst.variantCount {
                    let name = AvatarCatalog.resourceName(for: gender, stage: stage, index: index)
                    let url = Bundle.main.url(forResource: name, withExtension: AvatarPlaybackConst.fileExtension)
                    XCTAssertNotNil(url, "Bundle.main に \(name).webp がありません")
                    let image = AvatarCatalog.image(named: name)
                    XCTAssertNotNil(image, "\(name).webp を画像として読めません")
                    XCTAssertEqual(image?.cgImage?.width, AvatarPlaybackConst.pixelSize, "\(name) の幅")
                    XCTAssertEqual(image?.cgImage?.height, AvatarPlaybackConst.pixelSize, "\(name) の高さ")
                    count += 1
                }
            }
        }
        XCTAssertEqual(count, 240)
    }

    func testLegacyStillAndBlinkImagesAreRemovedFromBundle() {
        for gender in [Gender.male, Gender.female] {
            for index in 1...10 {
                let name = "\(gender.rawValue)_stage\(index)"
                XCTAssertNil(Bundle.main.url(forResource: name, withExtension: "png"), "旧 \(name).png が残っています")
                XCTAssertNil(
                    Bundle.main.url(forResource: "\(name)_blink", withExtension: "png"),
                    "旧 \(name)_blink.png が残っています"
                )
            }
        }
    }

    func testGenderAndStageBuildTwelveVariantPaths() {
        XCTAssertEqual(AvatarPlaybackConst.variantCount, 12)
        XCTAssertEqual(AvatarPlaybackConst.scenes.count, 12)
        XCTAssertEqual(
            AvatarPlaybackConst.scenes,
            ["running", "casual", "stretch", "winter", "dumbbell", "cooking", "jumprope", "work", "yoga", "rain", "thumbsup", "pajamas"]
        )

        for gender in Gender.allCases {
            for stage in AvatarStage.allCases {
                let names = AvatarCatalog.resourceNames(for: gender, stage: stage)
                XCTAssertEqual(names.count, 12)
                for (index, name) in names.enumerated() {
                    let expected = String(
                        format: "%02d_%@_stage%d_%@",
                        index + 1,
                        gender.avatarGender.rawValue,
                        stage.artworkStage,
                        AvatarPlaybackConst.scenes[index]
                    )
                    XCTAssertEqual(name, expected)
                    XCTAssertEqual(
                        AvatarCatalog.url(for: gender, stage: stage, index: index)?.lastPathComponent,
                        "\(expected).webp"
                    )
                }
            }
        }
    }

    func testNextVariantIndexLoopsFromTwelfthToFirst() {
        for index in 0..<11 {
            XCTAssertEqual(AvatarPlaybackConst.nextIndex(after: index), index + 1)
        }
        XCTAssertEqual(AvatarPlaybackConst.nextIndex(after: 11), 0)
        XCTAssertEqual(AvatarPlaybackConst.nextIndex(after: 0), 1)
    }

    func testReduceMotionStopsAutomaticAdvance() {
        XCTAssertFalse(
            AvatarPlaybackConst.shouldAdvance(
                reduceMotion: true,
                isVisible: true,
                isOnScreen: true,
                isSceneActive: true
            )
        )
        XCTAssertTrue(
            AvatarPlaybackConst.shouldAdvance(
                reduceMotion: false,
                isVisible: true,
                isOnScreen: true,
                isSceneActive: true
            )
        )
    }

    func testHiddenAvatarStopsAutomaticAdvance() {
        XCTAssertFalse(
            AvatarPlaybackConst.shouldAdvance(
                reduceMotion: false,
                isVisible: false,
                isOnScreen: true,
                isSceneActive: true
            )
        )
        XCTAssertFalse(
            AvatarPlaybackConst.shouldAdvance(
                reduceMotion: false,
                isVisible: true,
                isOnScreen: false,
                isSceneActive: true
            )
        )
        XCTAssertFalse(
            AvatarPlaybackConst.shouldAdvance(
                reduceMotion: false,
                isVisible: true,
                isOnScreen: true,
                isSceneActive: false
            )
        )
    }

    func testCancelledOrStaleDecodeIsNotApplied() {
        XCTAssertFalse(
            AvatarPlaybackConst.shouldApplyDecodedImage(
                startedKey: "female-7",
                currentKey: "female-7",
                isCancelled: true
            )
        )
        XCTAssertFalse(
            AvatarPlaybackConst.shouldApplyDecodedImage(
                startedKey: "female-7",
                currentKey: "male-7",
                isCancelled: false
            )
        )
        XCTAssertTrue(
            AvatarPlaybackConst.shouldApplyDecodedImage(
                startedKey: "female-7",
                currentKey: "female-7",
                isCancelled: false
            )
        )
    }

    /// キャッシュは MainActor 隔離なので、差し替えローダーのテストも MainActor で実行する。
    @MainActor
    func testStoppedPlaybackLoadsOnlyCurrentImage() async {
        let stoppedCases: [(Bool, Bool, Bool, Bool)] = [
            (true, true, true, true),
            (false, false, true, true),
            (false, true, false, true),
            (false, true, true, false)
        ]
        for item in stoppedCases {
            let spy = AvatarImageLoaderSpy()
            let cache = AvatarStillImageCache { gender, stage, index in
                await spy.load(gender: gender, stage: stage, index: index)
            }
            let canAdvance = AvatarPlaybackConst.shouldAdvance(
                reduceMotion: item.0,
                isVisible: item.1,
                isOnScreen: item.2,
                isSceneActive: item.3
            )
            XCTAssertFalse(canAdvance)
            await cache.load(index: 0, gender: .female, stage: .stage7)
            await cache.continueAfterCurrentImage(
                canAdvance: canAdvance,
                currentIndex: 0,
                gender: .female,
                stage: .stage7
            )
            let loaded = await spy.indexes
            XCTAssertEqual(loaded, [0], "停止中は現在の1枚以外を読んではいけない")
        }
    }

    @MainActor
    func testPlayingPlaybackLoadsCurrentAndNextTwoImages() async {
        let spy = AvatarImageLoaderSpy()
        let cache = AvatarStillImageCache { gender, stage, index in
            await spy.load(gender: gender, stage: stage, index: index)
        }
        let canAdvance = AvatarPlaybackConst.shouldAdvance(
            reduceMotion: false,
            isVisible: true,
            isOnScreen: true,
            isSceneActive: true
        )
        XCTAssertTrue(canAdvance)
        await cache.load(index: 0, gender: .female, stage: .stage7)
        await cache.continueAfterCurrentImage(
            canAdvance: canAdvance,
            currentIndex: 0,
            gender: .female,
            stage: .stage7
        )
        let loaded = await spy.indexes
        XCTAssertEqual(loaded, [0, 1, 2])
        XCTAssertEqual(cache.loadedCount, AvatarPlaybackConst.retainedImageLimit)
        XCTAssertLessThanOrEqual(cache.loadedCount, 3)
    }

    @MainActor
    func testAdvancingReleasesImagesOutsideTheRetainedWindow() async {
        let cache = AvatarStillImageCache { _, _, _ in UIImage() }
        await cache.prepareForDisplay(
            canAdvance: true,
            currentIndex: 0,
            gender: .female,
            stage: .stage7
        )
        await cache.load(index: 3, gender: .female, stage: .stage7)
        cache.releaseImages(
            outside: AvatarPlaybackConst.indexesToLoad(canAdvance: true, currentIndex: 1),
            gender: .female,
            stage: .stage7
        )
        XCTAssertNil(cache.images[0])
        XCTAssertNotNil(cache.images[1])
        XCTAssertNotNil(cache.images[2])
        XCTAssertNotNil(cache.images[3])
        XCTAssertEqual(cache.loadedCount, AvatarPlaybackConst.retainedImageLimit)
    }

    @MainActor
    func testAdvanceRefillsTheNextTwoImages() async {
        let spy = AvatarImageLoaderSpy()
        let cache = AvatarStillImageCache { gender, stage, index in
            await spy.load(gender: gender, stage: stage, index: index)
        }
        await cache.prepareForDisplay(
            canAdvance: true,
            currentIndex: 0,
            gender: .female,
            stage: .stage7
        )
        cache.releaseImages(
            outside: AvatarPlaybackConst.indexesToLoad(canAdvance: true, currentIndex: 1),
            gender: .female,
            stage: .stage7
        )
        await cache.loadRequired(
            canAdvance: true,
            currentIndex: 1,
            gender: .female,
            stage: .stage7
        )
        let loaded = await spy.indexes
        XCTAssertEqual(loaded, [0, 1, 2, 3])
        XCTAssertNil(cache.images[0])
        XCTAssertNotNil(cache.images[1])
        XCTAssertNotNil(cache.images[2])
        XCTAssertNotNil(cache.images[3])
        XCTAssertEqual(cache.loadedCount, AvatarPlaybackConst.retainedImageLimit)
    }

    func testCropAndPreloadConstants() {
        XCTAssertEqual(AvatarPlaybackConst.figureScale, 1.35, accuracy: 0.0001)
        XCTAssertEqual(AvatarPlaybackConst.figureVisibleHeightRatio, 0.975, accuracy: 0.0001)
        XCTAssertEqual(AvatarPlaybackConst.figureTopCropRatio, 0, accuracy: 0.0001)
        XCTAssertEqual(AvatarPlaybackConst.preloadAheadCount, 2)
        XCTAssertEqual(AvatarPlaybackConst.retainedImageLimit, 3)
        XCTAssertEqual(AvatarPlaybackConst.indexesToLoad(canAdvance: true, currentIndex: 11), [11, 0, 1])
        XCTAssertEqual(AvatarPlaybackConst.indexesToLoad(canAdvance: false, currentIndex: 4), [4])
        XCTAssertEqual(AvatarPlaybackConst.pixelSize, 1024)
    }

    @MainActor
    func testPreloadStopsWhenCancelled() async {
        let spy = AvatarImageLoaderSpy(delayNanoseconds: 40_000_000)
        let cache = AvatarStillImageCache { gender, stage, index in
            await spy.load(gender: gender, stage: stage, index: index)
        }
        let task = Task { @MainActor in
            await cache.prepareForDisplay(
                canAdvance: true,
                currentIndex: 0,
                gender: .female,
                stage: .stage7
            )
        }
        try? await Task.sleep(nanoseconds: 50_000_000)
        task.cancel()
        await task.value
        let loaded = await spy.indexes
        XCTAssertFalse(loaded.isEmpty)
        XCTAssertLessThan(loaded.count, AvatarPlaybackConst.retainedImageLimit, "キャンセル後は残りの先読みを続けない")
    }

    func testPlaybackTimingConstants() {
        XCTAssertEqual(AvatarPlaybackConst.holdDuration, 2.2, accuracy: 0.0001)
        XCTAssertEqual(AvatarPlaybackConst.fadeDuration, 0.5, accuracy: 0.0001)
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

    func testDemoPairStagesFollowAvatarVariantsWithoutShowingWeight() {
        let demo = CoupleSnapshot.demo
        let myStage = AvatarStage.stage(forBMI: demo.profile.bmi)
        let partnerStage = AvatarStage.stage(forBMI: demo.partner.bmi)

        XCTAssertEqual(myStage, .stage7)
        XCTAssertEqual(partnerStage, .stage4)
        XCTAssertEqual(
            AvatarCatalog.url(for: demo.profile.gender, stage: myStage, index: 0)?.lastPathComponent,
            "01_female_stage4_running.webp"
        )
        XCTAssertEqual(
            AvatarCatalog.url(for: demo.partner.gender, stage: partnerStage, index: 0)?.lastPathComponent,
            "01_male_stage7_running.webp"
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
        XCTAssertEqual(AvatarStage.stage(forBMI: 18.49), .stage1)
        XCTAssertEqual(AvatarStage.stage(forBMI: 18.5), .stage2)
        XCTAssertEqual(AvatarStage.stage(forBMI: 19.99), .stage2)
        XCTAssertEqual(AvatarStage.stage(forBMI: 20.0), .stage3)
        XCTAssertEqual(AvatarStage.stage(forBMI: 21.49), .stage3)
        XCTAssertEqual(AvatarStage.stage(forBMI: 21.5), .stage4)
        XCTAssertEqual(AvatarStage.stage(forBMI: 22.99), .stage4)
        XCTAssertEqual(AvatarStage.stage(forBMI: 23.0), .stage5)
        XCTAssertEqual(AvatarStage.stage(forBMI: 24.99), .stage5)
        XCTAssertEqual(AvatarStage.stage(forBMI: 25.0), .stage6)
        XCTAssertEqual(AvatarStage.stage(forBMI: 27.49), .stage6)
        XCTAssertEqual(AvatarStage.stage(forBMI: 27.5), .stage7)
        XCTAssertEqual(AvatarStage.stage(forBMI: 28.4), .stage7)
        XCTAssertEqual(AvatarStage.stage(forBMI: 29.99), .stage7)
        XCTAssertEqual(AvatarStage.stage(forBMI: 30.0), .stage8)
        XCTAssertEqual(AvatarStage.stage(forBMI: 32.49), .stage8)
        XCTAssertEqual(AvatarStage.stage(forBMI: 32.5), .stage9)
        XCTAssertEqual(AvatarStage.stage(forBMI: 34.99), .stage9)
        XCTAssertEqual(AvatarStage.stage(forBMI: 35.0), .stage10)
    }

    func testScreenshotWeightsMapToRequestedStages() {
        let stage10 = BMICalculator.bmi(weightKg: 96, heightCm: 165)
        XCTAssertGreaterThanOrEqual(stage10, 35.0)
        XCTAssertEqual(AvatarStage.stage(forBMI: stage10), .stage10)
        XCTAssertEqual(AvatarCatalog.url(for: .male, bmi: stage10)?.lastPathComponent, "01_male_stage1_running.webp")
        XCTAssertEqual(AvatarCatalog.url(for: .female, bmi: stage10)?.lastPathComponent, "01_female_stage1_running.webp")

        let stage7 = BMICalculator.bmi(weightKg: 77.3, heightCm: 165)
        XCTAssertGreaterThanOrEqual(stage7, 27.5)
        XCTAssertLessThan(stage7, 30.0)
        XCTAssertEqual(AvatarStage.stage(forBMI: stage7), .stage7)
        XCTAssertEqual(AvatarCatalog.url(for: .male, bmi: stage7)?.lastPathComponent, "01_male_stage4_running.webp")
        XCTAssertEqual(AvatarCatalog.url(for: .female, bmi: stage7)?.lastPathComponent, "01_female_stage4_running.webp")

        let stage1 = BMICalculator.bmi(weightKg: 50, heightCm: 165)
        XCTAssertLessThan(stage1, 18.5)
        XCTAssertEqual(AvatarStage.stage(forBMI: stage1), .stage1)
        XCTAssertEqual(AvatarCatalog.url(for: .male, bmi: stage1)?.lastPathComponent, "01_male_stage10_running.webp")
        XCTAssertEqual(AvatarCatalog.url(for: .female, bmi: stage1)?.lastPathComponent, "01_female_stage10_running.webp")
    }

    func testCroppedAvatarHiddenFromScrollViewportStopsPlayback() {
        let columnWidth: CGFloat = 160
        let viewport = CGRect(x: 0, y: 120, width: 390, height: 640)
        let visibleHeight = HomePairLayout.figureVisibleHeight(columnWidth: columnWidth)
        let frames = AvatarVisibility.homeCroppedFrames(
            croppedOrigin: CGPoint(x: 16, y: viewport.minY - visibleHeight - 2),
            columnWidth: columnWidth
        )

        XCTAssertLessThanOrEqual(frames.cropped.maxY, viewport.minY)
        XCTAssertFalse(
            AvatarVisibility.isPlaybackVisible(croppedFrame: frames.cropped, viewport: viewport),
            "切り抜き後のアバターがスクロール表示領域から完全に隠れたら停止する"
        )
        XCTAssertTrue(
            viewport.intersects(frames.canvas),
            "表示高さ 97.5% の残りがあるので、クロップ前キャンバスはまだ交差しうる"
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

private actor AvatarImageLoaderSpy {
    private(set) var indexes: [Int] = []
    private let delayNanoseconds: UInt64

    init(delayNanoseconds: UInt64 = 0) {
        self.delayNanoseconds = delayNanoseconds
    }

    func load(gender: Gender, stage: AvatarStage, index: Int) async -> UIImage? {
        indexes.append(index)
        if delayNanoseconds > 0 {
            try? await Task.sleep(nanoseconds: delayNanoseconds)
        }
        return UIImage()
    }
}
