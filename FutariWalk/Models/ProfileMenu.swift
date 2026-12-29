import Foundation

enum ProfileSheetItem: String, CaseIterable, Equatable {
    case weight
    case targetWeight
    case partner
    case dataManagement

    var title: String {
        switch self {
        case .weight: return "現在の体重"
        case .targetWeight: return "目標体重"
        case .partner: return "パートナー連携"
        case .dataManagement: return "データ管理"
        }
    }
}

enum DataManagementItem: String, CaseIterable, Equatable {
    case displayName
    case residence
    case gender
    case height
    case imageColor
    case journeyReset

    var title: String {
        switch self {
        case .displayName: return "ユーザー名"
        case .residence: return "居住エリア"
        case .gender: return "性別"
        case .height: return "身長"
        case .imageColor: return "イメージカラー"
        case .journeyReset: return "旅チャレンジの記録"
        }
    }
}

enum ProfileMenu {
    static let sheetItems: [ProfileSheetItem] = ProfileSheetItem.allCases
    static let dataManagementItems: [DataManagementItem] = DataManagementItem.allCases
    static let dataManagementSummary = ""
}

/// 性別の下書き。保存するまでプロフィールへ反映しない。
struct GenderDraft: Equatable {
    var original: Gender
    var value: Gender

    init(original: Gender) {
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
