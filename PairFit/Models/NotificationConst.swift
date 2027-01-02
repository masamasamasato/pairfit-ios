import Foundation

/// 端末内の通知設定。
enum NotificationConst {
    static let defaultsKey = "pairfit.notification.settings"
    static let requestIdentifier = "pairfit.notification.reminder"
    static let rowTitle = "通知"
    static let offTitle = "オフ"
    static let dailyTitle = "毎日"
    static let weeklyTitle = "毎週"
    static let weekdayTitle = "曜日"
    static let timeTitle = "時刻"
    static let saveTitle = "保存"
    static let permissionDenied = "通知が許可されていません"
    static let permissionRequestFailed = "通知の許可を確認できませんでした。もう一度保存してください"
    static let scheduleFailed = "通知を予約できませんでした"
    static let openSettingsTitle = "設定を開く"
    static let weeklyBody = "今週の記録を確認しましょう"
    static let dailyBody = "今日の記録を確認しましょう"
    static let timeZoneIdentifier = "Asia/Tokyo"
    static let timeZone = TimeZone(identifier: timeZoneIdentifier) ?? .gmt
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }
    static let defaultWeekday = 2
    static let defaultHour = 9
    static let defaultMinute = 0
    static let minimumWeekday = 1
    static let maximumWeekday = 7
    static let minimumHour = 0
    static let maximumHour = 23
    static let minimumMinute = 0
    static let maximumMinute = 59
    static let weekdayTitles = ["日", "月", "火", "水", "木", "金", "土"]
}
