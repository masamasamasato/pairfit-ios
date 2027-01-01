import Foundation
import HealthKit

/// ヘルスケアと手入力の歩行距離。
enum HealthDistanceConst {
    static let sectionTitle = "歩行距離"
    static let healthRowTitle = "ヘルスケア"
    static let connectTitle = "連携する"
    static let connectedTitle = "連携済み"
    static let unreadableTitle = "読み取れません"
    static let manualRowTitle = "手入力"
    static let manualHint = "ヘルスケアを許可しない場合は、歩いた距離を手入力します。"
    static let saveTitle = "保存"
    static let cancelTitle = "キャンセル"
    static let unitKm = "km"
    static let dailyDefaultsKey = "pairfit.health.dailyKm"
    static let manualDefaultsKey = "pairfit.health.manualDailyKm"
    static let authorizedDefaultsKey = "pairfit.health.authorized"
    static let readableDefaultsKey = "pairfit.health.readable"
    static let importDayCount = 7
    static let metersPerKm = 1000.0
    static let kmScale = 10.0
    static let minimumKm = 0.0
    static let maximumKm = 200.0
    static let kmTolerance = 0.0001
    static let dayKeyFormat = "yyyy-MM-dd"
    static let posixLocale = "en_US_POSIX"
    static let sourceHealthKit = "healthkit"
    static let sourceManual = "manual"
    static let backgroundPendingKey = "pairfit.health.backgroundUploadPending"
    static let closedDayDefaultsKey = "pairfit.health.closedWalkingDays"
    static let closedWalkDefaultsKey = "pairfit.walk.closedCreates"
    static let backgroundDeliveryEntitlement = "com.apple.developer.healthkit.background-delivery"
    static let backgroundFrequency = HKUpdateFrequency.hourly
    static let daySeconds: TimeInterval = 86_400
    static let importNotBeforeKey = "pairfit.health.importNotBefore"
}
