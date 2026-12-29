import Foundation

enum BMIStage: Int, CaseIterable, Codable, Identifiable, Equatable {
    case stage1 = 1
    case stage2 = 2
    case stage3 = 3
    case stage4 = 4
    case stage5 = 5

    var id: Int { rawValue }

    var shortLabel: String { "Stage \(rawValue)" }

    var title: String {
        switch self {
        case .stage1: return "ステージ1 やや細め"
        case .stage2: return "ステージ2 標準"
        case .stage3: return "ステージ3 ふつう+"
        case .stage4: return "ステージ4 ぽっちゃり"
        case .stage5: return "ステージ5 しっかり"
        }
    }
}

enum BMICalculator {
    /// BMI = 体重(kg) / 身長(m)^2
    static func bmi(weightKg: Double, heightCm: Double) -> Double {
        guard heightCm > 0, weightKg > 0 else { return 0 }
        let meters = heightCm / 100.0
        return weightKg / (meters * meters)
    }

    /// 日本肥満学会の区分をベースにした Stage 1〜5。
    /// 1: <18.5 / 2: 18.5..<22 / 3: 22..<25 / 4: 25..<30 / 5: >=30
    static func stage(for bmi: Double) -> BMIStage {
        switch bmi {
        case ..<18.5: return .stage1
        case ..<22.0: return .stage2
        case ..<25.0: return .stage3
        case ..<30.0: return .stage4
        default: return .stage5
        }
    }

    /// 体型モーフ用の連続値。BMI 16 → 0、BMI 35 → 1。
    static func morphFactor(for bmi: Double) -> Double {
        let minBMI = 16.0
        let maxBMI = 35.0
        let clamped = min(max(bmi, minBMI), maxBMI)
        return (clamped - minBMI) / (maxBMI - minBMI)
    }

    /// Stage 境界をまたいでも見た目が飛ばないよう、1.0〜5.0 の連続ステージ値。
    static func interpolatedStageValue(for bmi: Double) -> Double {
        let anchors: [(bmi: Double, stage: Double)] = [
            (15.0, 1.0),
            (18.5, 2.0),
            (22.0, 3.0),
            (25.0, 4.0),
            (30.0, 5.0),
            (35.0, 5.0)
        ]
        if bmi <= anchors[0].bmi { return anchors[0].stage }
        if bmi >= anchors[anchors.count - 1].bmi { return anchors[anchors.count - 1].stage }
        for index in 0..<(anchors.count - 1) {
            let left = anchors[index]
            let right = anchors[index + 1]
            if bmi >= left.bmi && bmi <= right.bmi {
                let span = right.bmi - left.bmi
                let t = span == 0 ? 0 : (bmi - left.bmi) / span
                return left.stage + (right.stage - left.stage) * t
            }
        }
        return Double(stage(for: bmi).rawValue)
    }
}
