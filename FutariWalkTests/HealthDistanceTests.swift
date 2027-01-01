import XCTest
@testable import FutariWalk

final class HealthDistanceTests: XCTestCase {
    func testケース1_散歩とヘルスケアが同じ日にあるとき大きい方だけを使うことを確認する() {
        let inputData1Walk = 2.0
        let inputData1Health = 3.5
        XCTAssertEqual(HealthDistanceImport.creditedKm(walkKm: inputData1Walk, healthKm: inputData1Health), 3.5)
    }

    func testケース2_ヘルスケアが散歩より短いとき散歩の距離を使うことを確認する() {
        let inputData2Walk = 4.2
        let inputData2Health = 1.1
        XCTAssertEqual(HealthDistanceImport.creditedKm(walkKm: inputData2Walk, healthKm: inputData2Health), 4.2)
    }

    func testケース3_ヘルスケアがないとき散歩の距離だけを使うことを確認する() {
        let inputData3Walk = 1.5
        XCTAssertEqual(HealthDistanceImport.creditedKm(walkKm: inputData3Walk, healthKm: nil), 1.5)
    }

    func testケース4_どちらも0のとき0であることを確認する() {
        let inputData4Walk = 0.0
        let inputData4Health = 0.0
        XCTAssertEqual(HealthDistanceImport.creditedKm(walkKm: inputData4Walk, healthKm: inputData4Health), 0)
    }

    func testケース5_使えない端末のとき手入力と出すことを確認する() {
        let inputData5Available = false
        XCTAssertEqual(
            HealthDistanceImport.statusTitle(isAvailable: inputData5Available, authorized: false),
            HealthDistanceConst.unavailableTitle
        )
    }

    func testケース6_許可前のとき連携すると出すことを確認する() {
        let inputData6Authorized = false
        XCTAssertEqual(
            HealthDistanceImport.statusTitle(isAvailable: true, authorized: inputData6Authorized),
            HealthDistanceConst.connectTitle
        )
    }

    func testケース7_許可後のとき連携済みと出すことを確認する() {
        let inputData7Authorized = true
        XCTAssertEqual(
            HealthDistanceImport.statusTitle(isAvailable: true, authorized: inputData7Authorized),
            HealthDistanceConst.connectedTitle
        )
    }

    func testケース8_同じ日の散歩距離を合計することを確認する() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let day = calendar.date(from: DateComponents(year: 2027, month: 1, day: 4, hour: 8))!
        let inputData8 = [
            WalkRoute(name: "朝", startedAt: day, points: [], distanceKm: 1.2),
            WalkRoute(name: "夜", startedAt: day.addingTimeInterval(3600), points: [], distanceKm: 0.8),
            WalkRoute(name: "翌日", startedAt: day.addingTimeInterval(86_400), points: [], distanceKm: 5)
        ]
        let key = HealthDistanceImport.dayKey(for: day, calendar: calendar)
        XCTAssertEqual(HealthDistanceImport.walkKm(on: key, routes: inputData8, calendar: calendar), 2.0, accuracy: 0.001)
    }

    func testケース9_取り込んだ日次距離を保存して読み戻せることを確認する() {
        let defaults = UserDefaults(suiteName: "pairfit.health.test.case9")!
        defaults.removePersistentDomain(forName: "pairfit.health.test.case9")
        let inputData9 = ["2027-01-04": 3.2]
        HealthDistanceStore.save(inputData9, defaults: defaults)
        XCTAssertEqual(HealthDistanceStore.load(defaults: defaults)["2027-01-04"], 3.2)
    }
}
