import XCTest
@testable import FutariWalk

final class OnboardingTests: XCTestCase {
    func testLaunchRouterShowsSplashUntilReadyThenWelcomeOrHome() {
        XCTAssertEqual(
            LaunchRouter.destination(isLoaded: false, splashFinished: false, hasCompletedOnboarding: false),
            .splash
        )
        XCTAssertEqual(
            LaunchRouter.destination(isLoaded: true, splashFinished: false, hasCompletedOnboarding: true),
            .splash
        )
        XCTAssertEqual(
            LaunchRouter.destination(isLoaded: false, splashFinished: true, hasCompletedOnboarding: false),
            .splash
        )
        XCTAssertEqual(
            LaunchRouter.destination(isLoaded: true, splashFinished: true, hasCompletedOnboarding: false),
            .welcome
        )
        XCTAssertEqual(
            LaunchRouter.destination(isLoaded: true, splashFinished: true, hasCompletedOnboarding: true),
            .home
        )
        XCTAssertGreaterThanOrEqual(LaunchRouter.splashDuration, 0.9)
        XCTAssertLessThanOrEqual(LaunchRouter.splashDuration, 1.2)
    }

    func testGenderSelectionUpdatesDefaultImageColorUntilCustomized() {
        var draft = OnboardingDraft.initial
        XCTAssertEqual(draft.gender, .female)
        XCTAssertEqual(draft.imageColor, .terracotta)
        XCTAssertFalse(draft.imageColorManuallySet)

        draft.applyGender(.male)
        XCTAssertEqual(draft.gender, .male)
        XCTAssertEqual(draft.imageColor, .slateBlue)
        XCTAssertFalse(draft.imageColorManuallySet)

        draft.applyGender(.other)
        XCTAssertEqual(draft.gender, .other)
        XCTAssertEqual(draft.imageColor, .sage)
        XCTAssertFalse(draft.imageColorManuallySet)

        draft.selectImageColor(.rose)
        XCTAssertEqual(draft.imageColor, .rose)
        XCTAssertTrue(draft.imageColorManuallySet)

        draft.applyGender(.female)
        XCTAssertEqual(draft.gender, .female)
        XCTAssertEqual(draft.imageColor, .rose)
        XCTAssertTrue(draft.imageColorManuallySet)
    }

    func testDraftRequiresNameAndBodyMetricsBeforeSubmit() {
        var draft = OnboardingDraft.initial
        XCTAssertFalse(draft.canSubmit)

        draft.displayName = "みお"
        draft.heightText = "162"
        draft.weightText = "54.5"
        draft.targetWeightText = "50"
        XCTAssertTrue(draft.canSubmit)
        XCTAssertEqual(draft.resolvedInput?.displayName, "みお")
        XCTAssertEqual(draft.resolvedInput?.heightCm, 162)
        XCTAssertEqual(draft.resolvedInput?.weightKg, 54.5)
        XCTAssertEqual(draft.resolvedInput?.targetWeightKg, 50)

        draft.heightText = "120"
        XCTAssertFalse(draft.canSubmit)
    }

    func testFreshInstallStartsWithoutOnboardingAndLegacySnapshotSkipsIt() async throws {
        let freshURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("futariwalk-onboarding-fresh-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: freshURL) }

        let fresh = try await LocalCoupleSyncService(fileURL: freshURL).loadSnapshot()
        XCTAssertFalse(fresh.hasCompletedOnboarding)
        XCTAssertEqual(fresh.profile.gender, .female)
        XCTAssertEqual(fresh.partner.gender, .male)

        let legacyURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("futariwalk-onboarding-legacy-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: legacyURL) }

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(CoupleSnapshot.demo)
        var object = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        object.removeValue(forKey: "hasCompletedOnboarding")
        try JSONSerialization.data(withJSONObject: object).write(to: legacyURL)

        let legacy = try await LocalCoupleSyncService(fileURL: legacyURL).loadSnapshot()
        XCTAssertTrue(legacy.hasCompletedOnboarding)
        XCTAssertEqual(
            LaunchRouter.destination(
                isLoaded: true,
                splashFinished: true,
                hasCompletedOnboarding: legacy.hasCompletedOnboarding
            ),
            .home
        )
    }

    @MainActor
    func testRegistrationSavesProfileAndRelaunchGoesHome() async throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("futariwalk-onboarding-register-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }

        let model = AppModel(sync: LocalCoupleSyncService(fileURL: url))
        await model.bootstrap()
        XCTAssertFalse(model.snapshot.hasCompletedOnboarding)
        XCTAssertEqual(
            LaunchRouter.destination(
                isLoaded: model.isLoaded,
                splashFinished: true,
                hasCompletedOnboarding: model.snapshot.hasCompletedOnboarding
            ),
            .welcome
        )

        var draft = OnboardingDraft.initial
        draft.displayName = "みお"
        draft.applyGender(.male)
        XCTAssertEqual(draft.imageColor, .slateBlue)
        draft.heightText = "170"
        draft.weightText = "68.2"
        draft.targetWeightText = "62"
        guard let input = draft.resolvedInput else {
            return XCTFail("登録入力が揃っていません")
        }

        model.completeOnboarding(input)
        XCTAssertTrue(model.snapshot.hasCompletedOnboarding)
        XCTAssertEqual(model.snapshot.profile.displayName, "みお")
        XCTAssertEqual(model.snapshot.profile.gender, .male)
        XCTAssertEqual(model.snapshot.profile.imageColor, .slateBlue)
        XCTAssertFalse(model.snapshot.profile.imageColorManuallySet)
        XCTAssertEqual(model.snapshot.profile.heightCm, 170)
        XCTAssertEqual(model.snapshot.profile.weightKg, 68.2)
        XCTAssertEqual(model.snapshot.profile.targetWeightKg, 62)
        XCTAssertEqual(model.snapshot.profile.monthStartWeightKg, 68.2)
        XCTAssertEqual(model.snapshot.weightLogs.map(\.weightKg), [68.2])
        XCTAssertEqual(model.selectedTab, .home)
        XCTAssertEqual(
            LaunchRouter.destination(
                isLoaded: true,
                splashFinished: true,
                hasCompletedOnboarding: model.snapshot.hasCompletedOnboarding
            ),
            .home
        )

        await model.persist()
        let relaunched = AppModel(sync: LocalCoupleSyncService(fileURL: url))
        await relaunched.bootstrap()
        XCTAssertTrue(relaunched.snapshot.hasCompletedOnboarding)
        XCTAssertEqual(relaunched.snapshot.profile.displayName, "みお")
        XCTAssertEqual(relaunched.snapshot.profile.gender, .male)
        XCTAssertEqual(relaunched.snapshot.profile.imageColor, .slateBlue)
        XCTAssertEqual(relaunched.snapshot.profile.heightCm, 170)
        XCTAssertEqual(relaunched.snapshot.profile.weightKg, 68.2)
        XCTAssertEqual(relaunched.snapshot.profile.targetWeightKg, 62)
        XCTAssertEqual(
            LaunchRouter.destination(
                isLoaded: relaunched.isLoaded,
                splashFinished: true,
                hasCompletedOnboarding: relaunched.snapshot.hasCompletedOnboarding
            ),
            .home
        )
    }

    @MainActor
    func testManualColorSurvivesRegistrationAndOtherGenderUsesSage() async throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("futariwalk-onboarding-color-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }

        let model = AppModel(sync: LocalCoupleSyncService(fileURL: url))
        await model.bootstrap()

        var draft = OnboardingDraft.initial
        draft.displayName = "あおい"
        draft.applyGender(.other)
        XCTAssertEqual(draft.imageColor, .sage)
        draft.selectImageColor(.lavender)
        draft.applyGender(.female)
        XCTAssertEqual(draft.imageColor, .lavender)
        draft.heightText = "158"
        draft.weightText = "51"
        draft.targetWeightText = "49"
        guard let input = draft.resolvedInput else {
            return XCTFail("登録入力が揃っていません")
        }

        model.completeOnboarding(input)
        XCTAssertEqual(model.snapshot.profile.gender, .female)
        XCTAssertEqual(model.snapshot.profile.imageColor, .lavender)
        XCTAssertTrue(model.snapshot.profile.imageColorManuallySet)
        XCTAssertEqual(AvatarCatalog.resourceName(for: .other, stage: .stage7, index: 0), "01_female_stage7_running")
    }
}
