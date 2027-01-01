import XCTest
@testable import PairFit

private enum NotificationTestConst {
    static let friday = 6
    static let eveningHour = 18
    static let halfHour = 30
    static let invalidWeekday = 9
    static let invalidHour = 30
    static let invalidMinute = 80
}

final class NotificationSettingsTests: XCTestCase {
    func testケース1_初期設定が毎週月曜9時であることを確認する() {
        let inputData1 = NotificationSettings.default
        XCTAssertEqual(inputData1.mode, .weekly)
        XCTAssertEqual(inputData1.weekday, NotificationConst.defaultWeekday)
        XCTAssertEqual(inputData1.hour, NotificationConst.defaultHour)
        XCTAssertEqual(inputData1.minute, NotificationConst.defaultMinute)
    }

    func testケース2_毎日のとき曜日を予約に含めないことを確認する() {
        let inputData2 = NotificationSettings(
            mode: .daily,
            weekday: NotificationConst.defaultWeekday,
            hour: NotificationConst.defaultHour,
            minute: NotificationConst.defaultMinute
        )
        let components = NotificationSchedule.dateComponents(for: inputData2)
        XCTAssertEqual(components?.hour, NotificationConst.defaultHour)
        XCTAssertNil(components?.weekday)
    }

    func testケース3_オフのとき予約しないことを確認する() {
        var inputData3 = NotificationSettings.default
        inputData3.mode = .off
        XCTAssertNil(NotificationSchedule.dateComponents(for: inputData3))
    }

    func testケース4_曜日と時刻を変えたときその値で予約することを確認する() {
        let inputData4 = NotificationSettings(
            mode: .weekly,
            weekday: NotificationTestConst.friday,
            hour: NotificationTestConst.eveningHour,
            minute: NotificationTestConst.halfHour
        )
        let components = NotificationSchedule.dateComponents(for: inputData4)
        XCTAssertEqual(components?.weekday, inputData4.weekday)
        XCTAssertEqual(components?.hour, inputData4.hour)
        XCTAssertEqual(components?.minute, inputData4.minute)
    }

    func testケース5_不正な曜日と時刻を既定に戻すことを確認する() {
        let inputData5 = NotificationSettings(
            mode: .weekly,
            weekday: NotificationTestConst.invalidWeekday,
            hour: NotificationTestConst.invalidHour,
            minute: NotificationTestConst.invalidMinute
        ).normalized()
        XCTAssertEqual(inputData5.weekday, NotificationConst.defaultWeekday)
        XCTAssertEqual(inputData5.hour, NotificationConst.defaultHour)
        XCTAssertEqual(inputData5.minute, NotificationConst.defaultMinute)
    }

    func testケース6_アカウント削除後の通知がオフであることを確認する() {
        let inputData6 = NotificationSettings.off
        XCTAssertEqual(inputData6.mode, .off)
        XCTAssertNil(NotificationSchedule.dateComponents(for: inputData6))
    }
}
