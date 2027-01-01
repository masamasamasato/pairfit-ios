import Foundation

/// 身長・体重の入力範囲と、保存前の下書き値。
enum BodyMetrics {
    static let heightRange: ClosedRange<Double> = 140...200
    static let weightRange: ClosedRange<Double> = 40...120
    static let heightStep: Double = 1
    static let weightStep: Double = 0.1

    static func clampedHeight(_ cm: Double) -> Double {
        min(max(cm.rounded(), heightRange.lowerBound), heightRange.upperBound)
    }

    static func clampedWeight(_ kg: Double) -> Double {
        let rounded = PrivacySharing.roundedTenth(kg)
        return min(max(rounded, weightRange.lowerBound), weightRange.upperBound)
    }
}

/// 編集シート内の下書き。保存するまで元の値は変えない。
struct BodyMetricDraft: Equatable {
    var original: Double
    var value: Double

    init(original: Double) {
        self.original = original
        self.value = original
    }

    var hasChanges: Bool {
        value != original
    }

    mutating func discard() {
        value = original
    }
}
