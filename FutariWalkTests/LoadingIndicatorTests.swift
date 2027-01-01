import XCTest
@testable import FutariWalk

final class LoadingIndicatorTests: XCTestCase {
    func testケース1_表示遅延が300ミリ秒であることを確認する() {
        let inputData1 = LoadingConst.appearDelay
        XCTAssertEqual(inputData1, 0.3)
    }

    func testケース2_遅延前は表示せず遅延後は表示することを確認する() {
        let inputData2Before = 0.29
        let inputData2After = 0.3
        XCTAssertFalse(LoadingReveal.isVisible(elapsed: inputData2Before))
        XCTAssertTrue(LoadingReveal.isVisible(elapsed: inputData2After))
    }

    func testケース3_サイズが小中大の3種類であることを確認する() {
        let inputData3 = PairFitLoadingSize.allCases
        XCTAssertEqual(inputData3, [.small, .medium, .large])
        XCTAssertEqual(PairFitLoadingSize.small.side, 16)
        XCTAssertEqual(PairFitLoadingSize.medium.side, 28)
        XCTAssertEqual(PairFitLoadingSize.large.side, 56)
        XCTAssertLessThan(PairFitLoadingSize.small.side, PairFitLoadingSize.medium.side)
        XCTAssertLessThan(PairFitLoadingSize.medium.side, PairFitLoadingSize.large.side)
    }

    func testケース4_ループ開始時は弧がまだ描かれていないことを確認する() {
        let inputData4 = 0.0
        XCTAssertEqual(LoadingMotion.arcTrim(progress: inputData4), 0)
        XCTAssertEqual(LoadingMotion.arcOpacity(progress: inputData4), 1)
    }

    func testケース5_描画区間の終わりで弧が描き切られることを確認する() {
        let inputData5 = LoadingConst.drawPortion
        XCTAssertEqual(LoadingMotion.arcTrim(progress: inputData5), 1, accuracy: 0.0001)
        XCTAssertEqual(LoadingMotion.arcOpacity(progress: inputData5), 1, accuracy: 0.0001)
    }

    func testケース6_ループ終了時は弧が消えていることを確認する() {
        let inputData6 = 1.0
        XCTAssertEqual(LoadingMotion.arcTrim(progress: inputData6), 1)
        XCTAssertEqual(LoadingMotion.arcOpacity(progress: inputData6), 0, accuracy: 0.0001)
    }

    func testケース7_進捗が範囲外でも0から1に収まることを確認する() {
        let inputData7Low = -0.4
        let inputData7High = 1.8
        XCTAssertEqual(LoadingMotion.arcTrim(progress: inputData7Low), 0)
        XCTAssertEqual(LoadingMotion.arcTrim(progress: inputData7High), 1)
        XCTAssertEqual(LoadingMotion.arcOpacity(progress: inputData7High), 0, accuracy: 0.0001)
    }

    func testケース8_経過時間が周期をまたいでも進捗が0から1に戻ることを確認する() {
        let inputData8 = LoadingConst.loopDuration
        XCTAssertEqual(LoadingMotion.cycleProgress(elapsed: 0), 0)
        XCTAssertEqual(LoadingMotion.cycleProgress(elapsed: inputData8), 0, accuracy: 0.0001)
        XCTAssertEqual(
            LoadingMotion.cycleProgress(elapsed: inputData8 / 2),
            0.5,
            accuracy: 0.0001
        )
    }

    func testケース9_点滅の不透明度が下限と上限のあいだであることを確認する() {
        let inputData9 = LoadingMotion.blinkOpacity(progress: 0)
        let mid = LoadingMotion.blinkOpacity(progress: 0.5)
        XCTAssertGreaterThanOrEqual(inputData9, LoadingConst.blinkMinOpacity)
        XCTAssertLessThanOrEqual(inputData9, LoadingConst.blinkMaxOpacity)
        XCTAssertGreaterThanOrEqual(mid, LoadingConst.blinkMinOpacity)
        XCTAssertLessThanOrEqual(mid, LoadingConst.blinkMaxOpacity)
        XCTAssertNotEqual(inputData9, mid)
    }

    func testケース10_読み上げ文言が読み込み中であることを確認する() {
        let inputData10 = LoadingConst.accessibilityLabel
        XCTAssertEqual(inputData10, "読み込み中")
        XCTAssertEqual(LoadingConst.defaultMessage, "読み込み中")
    }

    func testケース11_ロゴと同じ青とテラコッタを使うことを確認する() {
        let inputData11Blue = LoadingConst.barBlueHex
        let inputData11Arc = LoadingConst.arcTerracottaHex
        XCTAssertEqual(inputData11Blue, 0x3A668C)
        XCTAssertEqual(inputData11Arc, 0xC25934)
    }

    func testケース12_デモ起動引数があるときだけデモ画面を出すことを確認する() {
        #if DEBUG
        let inputData12 = [LoadingConst.demoArgument]
        XCTAssertTrue(LoadingDemoLaunch.isEnabled(arguments: inputData12))
        XCTAssertFalse(LoadingDemoLaunch.prefersDark(arguments: inputData12))
        XCTAssertTrue(LoadingDemoLaunch.prefersDark(arguments: [LoadingConst.demoDarkArgument]))
        XCTAssertFalse(LoadingDemoLaunch.isEnabled(arguments: []))
        #endif
    }

    func testケース13_周期が0のとき進捗が0であることを確認する() {
        let inputData13 = 0.0
        XCTAssertEqual(LoadingMotion.cycleProgress(elapsed: 1, duration: inputData13), 0)
    }

    func testケース14_遅延が0なら経過0でも表示することを確認する() {
        let inputData14 = 0.0
        XCTAssertTrue(LoadingReveal.isVisible(elapsed: inputData14, delay: 0))
    }

    func testケース15_ダーク背景色が定数で決まっていることを確認する() {
        let inputData15 = LoadingConst.darkCanvasHex
        XCTAssertEqual(inputData15, 0x1C1C1E)
        XCTAssertNotEqual(inputData15, 0xFFFFFF)
    }

    func testケース16_ダーク表示の青がライトの青と違うことを確認する() {
        let inputData16 = LoadingConst.barBlueOnDarkHex
        XCTAssertEqual(inputData16, 0x5B8BB5)
        XCTAssertNotEqual(inputData16, LoadingConst.barBlueHex)
    }
}
