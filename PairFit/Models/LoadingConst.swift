import CoreGraphics
import Foundation

/// 読み込み表示の寸法、時間、文言。マジックナンバーはここだけで持つ。
enum LoadingConst {
    static let appearDelay: TimeInterval = 0.3
    static let loopDuration: TimeInterval = 1.6
    static let drawPortion: Double = 0.72
    static let blinkDuration: TimeInterval = 1.4
    static let blinkMinOpacity: Double = 0.42
    static let blinkMaxOpacity: Double = 1

    static let smallSide: CGFloat = 16
    static let mediumSide: CGFloat = 28
    static let largeSide: CGFloat = 56

    static let barBlueHex: UInt32 = 0x3A668C
    /// ダーク背景 `#1C1C1E` で 3:1 以上になる青。
    static let barBlueOnDarkHex: UInt32 = 0x5B8BB5
    static let arcTerracottaHex: UInt32 = 0xC25934
    static let darkCanvasHex: UInt32 = 0x1C1C1E

    static let accessibilityLabel = "読み込み中"
    static let defaultMessage = "読み込み中"

#if DEBUG
    static let demoArgument = "-PairFitLoadingDemo"
    static let demoDarkArgument = "-PairFitLoadingDemoDark"
#endif

    static let barWidthRatio: CGFloat = 0.18
    static let barLeadingRatio: CGFloat = 0.14
    static let barVerticalInsetRatio: CGFloat = 0.08
    static let arcCenterXRatio: CGFloat = 0.52
    static let arcCenterYRatio: CGFloat = 0.38
    static let arcRadiusRatio: CGFloat = 0.30
    static let arcLineRatio: CGFloat = 0.16
    static let arcStartDegrees: Double = -78
    static let arcEndDegrees: Double = 102
}

enum PairFitLoadingSize: String, CaseIterable, Equatable {
    case small
    case medium
    case large

    var side: CGFloat {
        switch self {
        case .small: return LoadingConst.smallSide
        case .medium: return LoadingConst.mediumSide
        case .large: return LoadingConst.largeSide
        }
    }
}

enum LoadingAccessibility {
    static func label(message: String?) -> String {
        if let message, !message.isEmpty {
            return message
        }
        return LoadingConst.accessibilityLabel
    }
}

enum LoadingReveal {
    static func isVisible(
        elapsed: TimeInterval,
        delay: TimeInterval = LoadingConst.appearDelay
    ) -> Bool {
        elapsed >= delay
    }
}

enum LoadingMotion {
    static func cycleProgress(elapsed: TimeInterval, duration: TimeInterval = LoadingConst.loopDuration) -> Double {
        guard duration > 0 else { return 0 }
        let wrapped = elapsed.truncatingRemainder(dividingBy: duration)
        let positive = wrapped < 0 ? wrapped + duration : wrapped
        return positive / duration
    }

    /// 弧を描き足し、残り時間で消す。
    static func arcTrim(progress: Double) -> Double {
        let clamped = min(max(progress, 0), 1)
        if clamped <= LoadingConst.drawPortion {
            return clamped / LoadingConst.drawPortion
        }
        return 1
    }

    static func arcOpacity(progress: Double) -> Double {
        let clamped = min(max(progress, 0), 1)
        if clamped <= LoadingConst.drawPortion {
            return 1
        }
        let fade = (clamped - LoadingConst.drawPortion) / (1 - LoadingConst.drawPortion)
        return max(0, 1 - fade)
    }

    static func blinkOpacity(progress: Double) -> Double {
        let clamped = min(max(progress, 0), 1)
        let wave = (sin(clamped * .pi * 2 - .pi / 2) + 1) / 2
        return LoadingConst.blinkMinOpacity
            + (LoadingConst.blinkMaxOpacity - LoadingConst.blinkMinOpacity) * wave
    }
}

#if DEBUG
enum LoadingDemoLaunch {
    static func isEnabled(arguments: [String] = ProcessInfo.processInfo.arguments) -> Bool {
        arguments.contains(LoadingConst.demoArgument)
            || arguments.contains(LoadingConst.demoDarkArgument)
    }

    static func prefersDark(arguments: [String] = ProcessInfo.processInfo.arguments) -> Bool {
        arguments.contains(LoadingConst.demoDarkArgument)
    }
}
#endif
