import CoreGraphics
import Foundation

/// ホームのリード表示タグ。色と寸法はここだけで持つ。
enum LeadTagConst {
    /// 体重｜距離の切替と同じ高さ。13pt 文字の上下 6pt と、外側の 3pt。
    static let height: CGFloat = 34
    static let faceSide: CGFloat = 23
    static let leadingPadding: CGFloat = 4
    static let trailingPadding: CGFloat = 7
    static let itemSpacing: CGFloat = 4
    static let tieOverlap: CGFloat = 6
    static let borderWidth: CGFloat = 1

    static let nameSize: CGFloat = 12
    static let valueSize: CGFloat = 15
    static let unitSize: CGFloat = 11
    static let suffixSize: CGFloat = 11
    static let tieSize: CGFloat = 12
    static let initialSize: CGFloat = 11

    static let fillHex: UInt32 = 0xFFFFFF
    static let nameHex: UInt32 = 0x1E1C1A
    static let suffixHex: UInt32 = 0x5C5C66
    static let tieBorderHex: UInt32 = 0xE5E5EA
    /// まさとの既定色。枠と数字に使う。
    static let masatoHex: UInt32 = 0x3A668C
    /// ななの枠。
    static let nanaBorderHex: UInt32 = 0xC25934
    /// ななの数字と単位。枠より一段濃い。
    static let nanaValueHex: UInt32 = 0xA64826
    /// アンバーの数字と単位。白地の 12pt でも読める濃さ。
    static let amberValueHex: UInt32 = 0x9C6C24

    static let leadSuffix = "リード"
    static let tieLabel = "同点"
    static let unavailableLabel = "—"

    /// 顔切り抜き。人物の上端から頭の帯を取り、少し余白を足す。
    static let headBandRatio: CGFloat = 0.20
    static let facePaddingRatio: CGFloat = 1.12
    static let faceTopLiftRatio: CGFloat = 0.06
    static let figureAlphaMin: UInt8 = 20
    static let figureLumaMin: Int = 30
    static let backgroundLumaMax: Int = 40

    static func valueHex(forBorder borderHex: UInt32) -> UInt32 {
        switch borderHex {
        case nanaBorderHex: return nanaValueHex
        case 0xC4882E: return amberValueHex
        default: return borderHex
        }
    }
}
