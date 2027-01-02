import Foundation

/// 週の勝ち負けポップアップ。
enum WeeklyResultConst {
    static let shownWeekDefaultsKey = "pairfit.weeklyResult.shownWeek"
    static let previousMineDefaultsKey = "pairfit.weeklyResult.previousMineKm"
    static let previousPartnerDefaultsKey = "pairfit.weeklyResult.previousPartnerKm"
    static let storedWeekDefaultsKey = "pairfit.weeklyResult.storedWeek"
    static let lastWeekPeriod = "last_week"
    static let resultMe = "me"
    static let resultPartner = "partner"
    static let resultTie = "tie"
    static let resultNone = "none"
    static let mondayWeekday = 2
    static let daysInWeek = 7
    static let timeZoneIdentifier = "Asia/Tokyo"
    static let timeZone = TimeZone(identifier: timeZoneIdentifier) ?? .gmt
    static let winTitle = "先週は勝ちました"
    static let loseTitle = "先週は負けました"
    static let tieTitle = "先週は引き分けです"
    static let closeTitle = "閉じる"
    static let kmFormat = "%.1f km"
    static let mineDistancePrefix = "自分 "
    static let partnerDistancePrefix = "相手 "
    static let distanceSeparator = " ／ "
}
