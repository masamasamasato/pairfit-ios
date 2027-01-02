import Foundation
import HealthKit

/// ヘルスケアの歩行距離。
enum HealthDistanceConst {
    static let sectionTitle = "歩行距離"
    static let healthRowTitle = "ヘルスケア"
    static let connectTitle = "連携する"
    static let connectedTitle = "確認済み"
    static let unreadableTitle = "読み取れません"
    static let unavailableTitle = "使えません"
    static let permissionHint = "許可すると、歩いた距離も対決に入ります。"
    static let openSettingsTitle = "設定を開く"
    static let dailyDefaultsKey = "pairfit.health.dailyKm"
    static let legacyManualDefaultsKey = "pairfit.health.manualDailyKm"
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
    static let backgroundPendingKey = "pairfit.health.backgroundUploadPending"
    static let closedDayDefaultsKey = "pairfit.health.closedWalkingDays"
    static let badRequestDayDefaultsKey = "pairfit.health.badRequestWalkingDays"
    static let timeZoneIdentifier = "Asia/Tokyo"
    static let timeZone = TimeZone(identifier: timeZoneIdentifier) ?? TimeZone(secondsFromGMT: 9 * 3600)!
    static let mondayWeekday = 2
    static let closedWalkDefaultsKey = "pairfit.walk.closedCreates"
    static let backgroundDeliveryEntitlement = "com.apple.developer.healthkit.background-delivery"
    static let backgroundFrequency = HKUpdateFrequency.hourly
    static let daySeconds: TimeInterval = 86_400
    static let importNotBeforeKey = "pairfit.health.importNotBefore"
}
