import UIKit
import XCTest
@testable import FutariWalk

final class JapaneseLocalizationTests: XCTestCase {
    func testAppBundleDeclaresJapaneseLocalization() {
        XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "CFBundleDevelopmentRegion") as? String, "ja")
        XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "CFBundleLocalizations") as? [String], ["ja"])
        XCTAssertNotNil(Bundle.main.path(forResource: "Localizable", ofType: "strings", inDirectory: nil, forLocalization: "ja"))
    }

    func testJapaneseFallbackFontIsHiragino() {
        XCTAssertNotNil(UIFont(name: "HiraginoSans-W3", size: 12))
        XCTAssertNotNil(UIFont(name: "HiraginoSans-W6", size: 12))
        let font = JapaneseGlyphFont.uiFont(size: 17, weight: .bold)
        let cascade = font.fontDescriptor.fontAttributes[.cascadeList] as? [UIFontDescriptor]
        XCTAssertEqual(cascade?.first?.postscriptName, "HiraginoSans-W6")
    }
}
