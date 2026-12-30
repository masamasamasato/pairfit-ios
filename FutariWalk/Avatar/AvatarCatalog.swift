import Foundation
import UIKit

/// プロフィール用 2D アバターの Stage。
/// Stage 1 = 最もぽっちゃり（BMI 高め）〜 Stage 10 = 最もスリム（BMI 低め）。
enum AvatarStage: Int, CaseIterable, Identifiable, Equatable {
    case stage1 = 1
    case stage2 = 2
    case stage3 = 3
    case stage4 = 4
    case stage5 = 5
    case stage6 = 6
    case stage7 = 7
    case stage8 = 8
    case stage9 = 9
    case stage10 = 10

    var id: Int { rawValue }

    var shortLabel: String { "Stage \(rawValue) / 10" }

    /// ホームのふたり表示用。体重や BMI の数値は含めない。
    var pairStageLabel: String { "ステージ \(rawValue) / 10" }

    var title: String {
        switch self {
        case .stage1: return "ステージ1 ぽっちゃり"
        case .stage2: return "ステージ2"
        case .stage3: return "ステージ3"
        case .stage4: return "ステージ4"
        case .stage5: return "ステージ5"
        case .stage6: return "ステージ6 標準"
        case .stage7: return "ステージ7"
        case .stage8: return "ステージ8"
        case .stage9: return "ステージ9"
        case .stage10: return "ステージ10 スリム"
        }
    }

    /// Stage 1: BMI >= 32.0
    /// Stage 2: 30.0 <= BMI < 32.0
    /// Stage 3: 28.0 <= BMI < 30.0
    /// Stage 4: 26.5 <= BMI < 28.0
    /// Stage 5: 25.0 <= BMI < 26.5
    /// Stage 6: 23.5 <= BMI < 25.0
    /// Stage 7: 22.0 <= BMI < 23.5
    /// Stage 8: 20.5 <= BMI < 22.0
    /// Stage 9: 19.0 <= BMI < 20.5
    /// Stage 10: BMI < 19.0
    static func stage(forBMI bmi: Double) -> AvatarStage {
        switch bmi {
        case 32.0...: return .stage1
        case 30.0..<32.0: return .stage2
        case 28.0..<30.0: return .stage3
        case 26.5..<28.0: return .stage4
        case 25.0..<26.5: return .stage5
        case 23.5..<25.0: return .stage6
        case 22.0..<23.5: return .stage7
        case 20.5..<22.0: return .stage8
        case 19.0..<20.5: return .stage9
        default: return .stage10
        }
    }

    static func stage(weightKg: Double, heightCm: Double) -> AvatarStage {
        stage(forBMI: BMICalculator.bmi(weightKg: weightKg, heightCm: heightCm))
    }

    /// 今の体型。比較期間やホーム集計のステージでは変えない。
    static func currentBodyStage(bmi: Double) -> AvatarStage {
        stage(forBMI: bmi)
    }

    /// ホームの自分ステージ。期間ごとの集計値は使わず、プロフィールと同じ BMI から決める。
    static func homeSelfStage(period: HomeBattlePeriod, summaryStage: Int?, bmi: Double) -> AvatarStage {
        _ = period
        _ = summaryStage
        return currentBodyStage(bmi: bmi)
    }
}

enum AvatarCatalog {
    static func resourceName(for gender: Gender, stage: AvatarStage, index: Int) -> String {
        let scene = AvatarPlaybackConst.scenes[index]
        let number = String(format: "%02d", index + 1)
        return "\(number)_\(gender.avatarGender.rawValue)_stage\(stage.rawValue)_\(scene)"
    }

    static func resourceNames(for gender: Gender, stage: AvatarStage) -> [String] {
        (0..<AvatarPlaybackConst.variantCount).map { resourceName(for: gender, stage: stage, index: $0) }
    }

    static func url(
        for gender: Gender,
        stage: AvatarStage,
        index: Int,
        in bundle: Bundle = .main
    ) -> URL? {
        url(forResource: resourceName(for: gender, stage: stage, index: index), in: bundle)
    }

    static func url(for gender: Gender, bmi: Double, index: Int = 0, in bundle: Bundle = .main) -> URL? {
        url(for: gender, stage: AvatarStage.stage(forBMI: bmi), index: index, in: bundle)
    }

    static func url(forResource name: String, in bundle: Bundle = .main) -> URL? {
        if let url = bundle.url(forResource: name, withExtension: AvatarPlaybackConst.fileExtension) {
            return url
        }
        // 単体テストの TEST_HOST では Bundle.main がアプリになるが、念のためアプリバンドルも見る。
        let appBundle = Bundle(for: AppModel.self)
        if appBundle != bundle {
            return appBundle.url(forResource: name, withExtension: AvatarPlaybackConst.fileExtension)
        }
        return nil
    }

    static func image(
        for gender: Gender,
        stage: AvatarStage,
        index: Int,
        in bundle: Bundle = .main
    ) -> UIImage? {
        image(named: resourceName(for: gender, stage: stage, index: index), in: bundle)
    }

    static func image(named name: String, in bundle: Bundle = .main) -> UIImage? {
        if let cached = cache.object(forKey: name as NSString) {
            return cached
        }
        guard let url = url(forResource: name, in: bundle),
              let image = UIImage(contentsOfFile: url.path) else {
            return nil
        }
        let prepared = image.preparingForDisplay() ?? image
        cache.setObject(prepared, forKey: name as NSString)
        return prepared
    }

    static func release(for gender: Gender, stage: AvatarStage, index: Int) {
        cache.removeObject(forKey: resourceName(for: gender, stage: stage, index: index) as NSString)
    }

    private static let cache = NSCache<NSString, UIImage>()
}
