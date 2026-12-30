import Foundation

/// 服・ポーズ違い静止画のクロスフェード再生パラメータ。
enum AvatarPlaybackConst {
    static let variantCount = 12
    static let holdDuration: TimeInterval = 2.2
    static let fadeDuration: TimeInterval = 0.5
    static let fileExtension = "webp"
    static let scenes = [
        "running",
        "casual",
        "stretch",
        "winter",
        "dumbbell",
        "cooking",
        "jumprope",
        "work",
        "yoga",
        "rain",
        "thumbsup",
        "pajamas"
    ]

    static func nextIndex(after index: Int) -> Int {
        (index + 1) % variantCount
    }

    static func shouldAdvance(
        reduceMotion: Bool,
        isVisible: Bool,
        isOnScreen: Bool,
        isSceneActive: Bool
    ) -> Bool {
        !reduceMotion && isVisible && isOnScreen && isSceneActive
    }
}
