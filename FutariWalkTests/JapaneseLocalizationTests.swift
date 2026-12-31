import UIKit
import XCTest
@testable import FutariWalk

final class JapaneseLocalizationTests: XCTestCase {
    func testAppBundleDeclaresJapaneseLocalization() {
        XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "CFBundleDevelopmentRegion") as? String, "ja")
        XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "CFBundleLocalizations") as? [String], ["ja"])
        XCTAssertNotNil(Bundle.main.path(forResource: "Localizable", ofType: "strings", inDirectory: nil, forLocalization: "ja"))
    }

    func testKanjiIsDrawnWithHiragino() {
        XCTAssertNotNil(UIFont(name: "HiraginoSans-W3", size: 12))
        XCTAssertNotNil(UIFont(name: "HiraginoSans-W6", size: 12))

        let title = JapaneseGlyphFont.uiFont(size: 34, weight: .bold)
        let drawn = JapaneseGlyphFont.postScriptName(drawing: "記", font: title)
        XCTAssertTrue(drawn.contains("Hiragino"), drawn)

        let body = JapaneseGlyphFont.uiFont(size: 15, weight: .regular)
        let bodyDrawn = JapaneseGlyphFont.postScriptName(drawing: "記", font: body)
        XCTAssertTrue(bodyDrawn.contains("Hiragino"), bodyDrawn)
    }

    func testTypesettingLanguageIsJapanese() {
        XCTAssertEqual(JapaneseGlyphFont.languageIdentifier, "ja")
        XCTAssertEqual(JapaneseGlyphFont.typesettingLanguage.languageCode?.identifier, "ja")
    }
}
