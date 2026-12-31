import SwiftUI

enum ImageColor: String, Codable, CaseIterable, Identifiable {
    case terracotta
    case slateBlue
    case sage
    case rose
    case amber
    case lavender

    var id: String { rawValue }

    var title: String {
        switch self {
        case .terracotta: return "テラコッタ"
        case .slateBlue: return "スレートブルー"
        case .sage: return "セージ"
        case .rose: return "ローズ"
        case .amber: return "アンバー"
        case .lavender: return "ラベンダー"
        }
    }

    var hex: UInt32 {
        switch self {
        case .terracotta: return 0xC25934
        case .slateBlue: return 0x3A668C
        case .sage: return 0x3D6E5E
        case .rose: return 0xB85673
        case .amber: return 0xC4882E
        case .lavender: return 0x6B5B8E
        }
    }

    var color: Color {
        Color(hex: hex)
    }

    /// 女性はテラコッタ、男性はスレートブルー、その他・未指定はセージ。
    static func defaultColor(for gender: Gender?) -> ImageColor {
        switch gender {
        case .female: return .terracotta
        case .male: return .slateBlue
        case .other, nil: return .sage
        }
    }
}

/// 画面上のイメージカラー表示。色名の文字は出さず、読み上げだけ色名を残す。
enum ImageColorPresentation {
    static let heading = "イメージカラー"

    static func visibleName(for color: ImageColor) -> String? {
        nil
    }

    static func voiceOverLabel(for color: ImageColor) -> String {
        color.title
    }

    static func isSelected(_ color: ImageColor, selected: ImageColor) -> Bool {
        color == selected
    }
}

protocol ImageColorOwning {
    var gender: Gender { get set }
    var imageColor: ImageColor { get set }
    var imageColorManuallySet: Bool { get set }
}

extension ImageColorOwning {
    mutating func applyGender(_ gender: Gender) {
        self.gender = gender
        if !imageColorManuallySet {
            imageColor = ImageColor.defaultColor(for: gender)
        }
    }

    mutating func selectImageColor(_ color: ImageColor) {
        imageColor = color
        imageColorManuallySet = true
    }
}
