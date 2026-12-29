import SwiftUI
import XCTest
@testable import FutariWalk

final class DesignSystemTests: XCTestCase {
    func testSpacingTokensFollowFourPointGrid() {
        let values: [CGFloat] = [
            DS.Space.xxs, DS.Space.xs, DS.Space.sm, DS.Space.md,
            DS.Space.lg, DS.Space.xl, DS.Space.screen
        ]
        XCTAssertEqual(DS.Space.xxs, 4)
        XCTAssertEqual(DS.Space.xs, 8)
        XCTAssertEqual(DS.Space.sm, 12)
        XCTAssertEqual(DS.Space.md, 16)
        XCTAssertEqual(DS.Space.lg, 24)
        XCTAssertEqual(DS.Space.xl, 32)
        XCTAssertEqual(DS.Space.screen, 20)
        for value in values {
            XCTAssertEqual(value.truncatingRemainder(dividingBy: 4), 0, "\(value) は 4pt グリッドから外れています")
        }
    }

    func testCanvasIsPureWhiteAndGroupedFillKeepsContrast() {
        XCTAssertEqual(DS.ColorToken.canvas, Color(hex: 0xFFFFFF))
        XCTAssertEqual(DS.ColorToken.surface, Color(hex: 0xFFFFFF))
        XCTAssertEqual(DS.ColorToken.homeSand, Color(hex: 0xFFFFFF))
        XCTAssertEqual(DS.ColorToken.groupedFill, Color(hex: 0xF2F2F7))
        XCTAssertEqual(DS.ColorToken.homeSegmentTrack, Color(hex: 0xF2F2F7))
        XCTAssertEqual(DS.ColorToken.hairlineBorder, Color(hex: 0xE5E5EA))
        XCTAssertEqual(DS.ColorToken.separator, Color(hex: 0xEBEBF0))
        XCTAssertEqual(DS.Stroke.card, 1)
        XCTAssertNotEqual(DS.ColorToken.groupedFill, DS.ColorToken.canvas)
        XCTAssertEqual(DS.ColorToken.terracotta, Color(hex: 0xB5532A))
        XCTAssertEqual(DS.ColorToken.pairSage, Color(hex: 0x3A6B5C))
        XCTAssertEqual(DS.ColorToken.battleInk, Color(hex: 0x262420))
        XCTAssertEqual(DS.ColorToken.imageTerracotta, Color(hex: 0xC25934))
        XCTAssertEqual(DS.ColorToken.imageSlateBlue, Color(hex: 0x3A668C))
        XCTAssertEqual(DS.ColorToken.imageSage, Color(hex: 0x3D6E5E))
    }

    func testRadiusTokens() {
        XCTAssertEqual(DS.Radius.sm, 10)
        XCTAssertEqual(DS.Radius.md, 14)
        XCTAssertEqual(DS.Radius.lg, 20)
        XCTAssertEqual(DS.Radius.pill, 999)
    }

    func testLegacyProfileWithoutTargetWeightStillLoads() throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(UserProfile.demo)
        var object = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        object.removeValue(forKey: "targetWeightKg")
        let legacy = try JSONSerialization.data(withJSONObject: object)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(UserProfile.self, from: legacy)
        XCTAssertEqual(decoded.targetWeightKg, decoded.monthStartWeightKg)
        XCTAssertEqual(decoded.displayName, UserProfile.demo.displayName)
    }
}
