import Foundation

enum LaunchDestination: Equatable {
    case splash
    case welcome
    case home
}

enum LaunchRouter {
    static let splashDuration: TimeInterval = 1.05

    static func destination(
        isLoaded: Bool,
        splashFinished: Bool,
        hasCompletedOnboarding: Bool
    ) -> LaunchDestination {
        guard isLoaded, splashFinished else { return .splash }
        return hasCompletedOnboarding ? .home : .welcome
    }
}

struct OnboardingProfileInput: Equatable {
    var displayName: String
    var gender: Gender
    var imageColor: ImageColor
    var imageColorManuallySet: Bool
    var heightCm: Double
    var weightKg: Double
    var targetWeightKg: Double
    var residence: ResidenceArea
}

struct OnboardingDraft: Equatable, ImageColorOwning {
    var displayName: String
    var gender: Gender
    var imageColor: ImageColor
    var imageColorManuallySet: Bool
    var heightText: String
    var weightText: String
    var targetWeightText: String
    var residence: ResidenceArea

    static let initial = OnboardingDraft(
        displayName: "",
        gender: .female,
        imageColor: ImageColor.defaultColor(for: .female),
        imageColorManuallySet: false,
        heightText: "",
        weightText: "",
        targetWeightText: "",
        residence: .unset
    )

    var parsedHeightCm: Double? {
        Self.parseMetric(heightText, range: BodyMetrics.heightRange)
    }

    var parsedWeightKg: Double? {
        Self.parseMetric(weightText, range: BodyMetrics.weightRange)
    }

    var parsedTargetWeightKg: Double? {
        Self.parseMetric(targetWeightText, range: BodyMetrics.weightRange)
    }

    var canSubmit: Bool {
        resolvedInput != nil
    }

    var resolvedInput: OnboardingProfileInput? {
        guard ProfileIdentity.isDisplayNameSet(displayName),
              let heightCm = parsedHeightCm,
              let weightKg = parsedWeightKg,
              let targetWeightKg = parsedTargetWeightKg
        else {
            return nil
        }
        return OnboardingProfileInput(
            displayName: ProfileIdentity.normalizedDisplayName(displayName),
            gender: gender,
            imageColor: imageColor,
            imageColorManuallySet: imageColorManuallySet,
            heightCm: BodyMetrics.clampedHeight(heightCm),
            weightKg: BodyMetrics.clampedWeight(weightKg),
            targetWeightKg: BodyMetrics.clampedWeight(targetWeightKg),
            residence: residence.normalized()
        )
    }

    static func parseMetric(_ raw: String, range: ClosedRange<Double>) -> Double? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard let value = Double(trimmed), range.contains(value) else { return nil }
        return value
    }
}
