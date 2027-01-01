import Foundation

/// ヘルスケアの歩行距離取り込み。
enum HealthDistanceConst {
    static let rowTitle = "ヘルスケア"
    static let connectTitle = "連携する"
    static let connectedTitle = "連携済み"
    static let unavailableTitle = "手入力"
    static let deniedTitle = "未許可"
    static let usage = "歩いた距離を自動で取り込むため、ヘルスケアの歩行距離を読み取ります。"
    static let dailyDefaultsKey = "pairfit.health.dailyKm"
    static let importDayCount = 7
    static let metersPerKm = 1000.0
    static let kmScale = 10.0
    static let dayKeyFormat = "yyyy-MM-dd"
}
