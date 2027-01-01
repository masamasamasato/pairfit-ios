import Foundation

/// 服・ポーズ違い静止画のクロスフェード再生パラメータ。
enum AvatarPlaybackConst {
    static let variantCount = 12
    static let holdDuration: TimeInterval = 2.2
    static let fadeDuration: TimeInterval = 0.5
    static let fileExtension = "webp"
    static let pixelSize = 1024
    /// ホームとウェルカムで人物を大きく見せる倍率。1.35 で左右の欠けを避ける。
    static let figureScale: CGFloat = 1.35
    /// 画像の高さのうち表示する割合。97.5% で靴底とヨガマットの下端まで収まる。
    static let figureVisibleHeightRatio: CGFloat = 0.975
    /// 上端は切らない。残り 2.5% は下端だけを切る。
    static let figureTopCropRatio: CGFloat = 0
    /// 表示中の次から先読みする枚数。保持上限は表示中を含めて 3 枚。
    static let preloadAheadCount = 2
    static var retainedImageLimit: Int { 1 + preloadAheadCount }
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

    static func nextIndexes(after index: Int, count: Int) -> [Int] {
        (1...count).map { nextIndex(after: index + $0 - 1) }
    }

    /// 停止中は表示中の1枚だけ。再生中は表示中と次の2枚だけを残す。
    static func indexesToLoad(canAdvance: Bool, currentIndex: Int) -> [Int] {
        if canAdvance {
            return [currentIndex] + nextIndexes(after: currentIndex, count: preloadAheadCount)
        }
        return [currentIndex]
    }

    /// キャンセル済み、または読み込み開始時と今の性別・ステージが違う結果は捨てる。
    static func shouldApplyDecodedImage(
        startedKey: String,
        currentKey: String,
        isCancelled: Bool
    ) -> Bool {
        !isCancelled && startedKey == currentKey
    }
}
