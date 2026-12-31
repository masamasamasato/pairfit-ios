import CoreGraphics
import Foundation

/// スプラッシュと Launch Screen で使うロゴ。寸法はここだけで持つ。
enum SplashMarkConst {
    /// アイコンから切り出した P。白地の上に置く高さ。
    static let height: CGFloat = 64
    /// 切り出し画像の幅 ÷ 高さ。
    static let aspectRatio: CGFloat = 580.0 / 698.0
    static var width: CGFloat { height * aspectRatio }

    static let assetName = "SplashLogo"
    static let titleSize: CGFloat = 34
    static let titleTracking: CGFloat = -0.6
    static let stackSpacing: CGFloat = 16
    static let titleHex: UInt32 = 0x141416

    /// ロゴは装飾。VoiceOver では読まない。
    static let isDecorative = true
    static let launchStoryboardName = "LaunchScreen"
}
