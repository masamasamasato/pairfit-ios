import UIKit
import XCTest
@testable import FutariWalk

final class JapaneseLocalizationTests: XCTestCase {
    func testケース1_開発言語と対応言語が日本語であることを確認する() {
        let inputData1 = Bundle.main.object(forInfoDictionaryKey: "CFBundleDevelopmentRegion") as? String
        XCTAssertEqual(inputData1, "ja")
        XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "CFBundleLocalizations") as? [String], ["ja"])
    }

    func testケース2_対象の漢字がヒラギノで描かれることを確認する() {
        let inputData2 = JapaneseGlyphFont.sampleKanji
        XCTAssertEqual(inputData2, ["令", "直", "骨", "週", "道", "差", "海", "草", "冷", "領"])
        let font = JapaneseGlyphFont.uiFont(size: 15, weight: .regular)
        for kanji in inputData2 {
            let drawn = JapaneseGlyphFont.postScriptName(drawing: kanji, font: font)
            XCTAssertTrue(drawn.contains("Hiragino"), "\(kanji): \(drawn)")
            XCTAssertFalse(drawn.contains("PingFang"), "\(kanji): \(drawn)")
        }
    }

    func testケース3_令の字形判定に使う文字がヒラギノであることを確認する() {
        let inputData3 = "令"
        let font = JapaneseGlyphFont.uiFont(size: 34, weight: .bold)
        let drawn = JapaneseGlyphFont.postScriptName(drawing: inputData3, font: font)
        XCTAssertTrue(drawn.contains("Hiragino"), drawn)
    }

    func testケース4_組み方向の言語が日本語であることを確認する() {
        let inputData4 = JapaneseGlyphFont.languageIdentifier
        XCTAssertEqual(inputData4, "ja")
        XCTAssertEqual(JapaneseGlyphFont.localeIdentifier, "ja_JP")
        XCTAssertEqual(JapaneseGlyphFont.typesettingLanguage.languageCode?.identifier, "ja")
    }

    func testケース5_属性文字列の言語が日本語になることを確認する() {
        var inputData5 = AttributedString("法令")
        inputData5.applyJapaneseLanguage()
        XCTAssertEqual(inputData5.languageIdentifier, "ja")
    }

    func testケース6_ヒラギノフォントが端末にあることを確認する() {
        let inputData6 = UIFont(name: "HiraginoSans-W3", size: 12)
        XCTAssertNotNil(inputData6)
        XCTAssertNotNil(UIFont(name: "HiraginoSans-W6", size: 12))
    }

    func testケース7_字形確認の起動引数名を確認する() {
        #if DEBUG
        let inputData7 = JapaneseGlyphFont.sampleArgument
        XCTAssertEqual(inputData7, "-glyphSample")
        #endif
    }

    func testケース9_本文と見出しのフォントが文字サイズ設定で拡大できることを確認する() {
        let styles: [(UIFont.TextStyle, UIFont.Weight)] = [
            (.body, .regular),
            (.headline, .semibold),
            (.largeTitle, .bold)
        ]
        for (style, weight) in styles {
            let inputData9 = JapaneseGlyphFont.scaledUIFont(
                textStyle: style,
                weight: weight,
                contentSizeCategory: .large
            )
            let enlarged = JapaneseGlyphFont.scaledUIFont(
                textStyle: style,
                weight: weight,
                contentSizeCategory: .accessibilityExtraExtraExtraLarge
            )
            XCTAssertGreaterThan(enlarged.pointSize, inputData9.pointSize, "\(style)")
        }
    }

    func testケース8_英数字はヒラギノに置き換えないことを確認する() {
        let inputData8 = "PairFit 12"
        let font = JapaneseGlyphFont.uiFont(size: 15, weight: .regular)
        let drawn = JapaneseGlyphFont.postScriptName(drawing: inputData8, font: font)
        XCTAssertFalse(drawn.contains("Hiragino"), drawn)
        XCTAssertFalse(drawn.contains("PingFang"), drawn)
    }
}
