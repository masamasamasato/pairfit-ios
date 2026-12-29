import XCTest
@testable import FutariWalk

final class ResidenceAreaTests: XCTestCase {
    func testDisplayNameTrimsAndFallsBackWhenEmpty() {
        XCTAssertEqual(ProfileIdentity.normalizedDisplayName("  はる  "), "はる")
        XCTAssertEqual(ProfileIdentity.resolvedDisplayName(""), "あなた")
        XCTAssertEqual(ProfileIdentity.resolvedDisplayName("   "), "あなた")
        XCTAssertEqual(ProfileIdentity.resolvedDisplayName(" みお "), "みお")
        XCTAssertEqual(DashboardMetrics.initial(from: ProfileIdentity.resolvedDisplayName("")), "あ")
        XCTAssertEqual(DashboardMetrics.initial(from: ProfileIdentity.resolvedDisplayName("みお")), "み")
        XCTAssertEqual(ProfileIdentity.managementDisplayName(""), "未設定")
        XCTAssertFalse(UserProfile.demo.hasProfileIdentity)
        XCTAssertEqual(UserProfile.demo.resolvedDisplayName, "あなた")
    }

    func testAllPrefecturesMapOntoEightRegions() {
        XCTAssertEqual(JapanPrefecture.allCases.count, 47)
        XCTAssertEqual(JapanRegion.allCases.count, 8)
        XCTAssertEqual(ResidenceResolver.japanPrefectureAnchors.count, 47)
        XCTAssertEqual(
            Set(ResidenceResolver.japanPrefectureAnchors.map(\.administrativeArea)),
            Set(JapanPrefecture.allCases.map(\.title))
        )
        XCTAssertEqual(
            JapanRegion.allCases.map(\.title),
            ["北海道", "東北", "関東", "中部", "関西", "中国", "四国", "九州・沖縄"]
        )

        let mapped = JapanRegion.allCases.flatMap(\.prefectures)
        XCTAssertEqual(Set(mapped), Set(JapanPrefecture.allCases))
        XCTAssertEqual(mapped.count, 47)

        XCTAssertEqual(JapanPrefecture.matching("Tokyo"), .tokyo)
        XCTAssertEqual(JapanPrefecture.matching("東京都"), .tokyo)
        XCTAssertEqual(JapanPrefecture.tokyo.region, .kanto)
        XCTAssertEqual(JapanPrefecture.osaka.region, .kansai)
        XCTAssertEqual(JapanPrefecture.okinawa.region, .kyushuOkinawa)
    }

    func testJapanPinKeepsPrefectureAndDropsLocality() {
        let tokyo = ResidenceResolver.area(
            from: ResidencePlacemark(
                latitude: 35.6812,
                longitude: 139.7671,
                countryCode: "JP",
                countryName: "日本",
                administrativeArea: "Tokyo",
                locality: "千代田区"
            )
        )
        XCTAssertEqual(tokyo.countryCode, "JP")
        XCTAssertEqual(tokyo.countryName, "日本")
        XCTAssertEqual(tokyo.administrativeArea, "東京都")
        XCTAssertEqual(tokyo.subRegion, "関東")
        XCTAssertNil(tokyo.locality)
        XCTAssertTrue(tokyo.hasPrefectureLevel)
        XCTAssertEqual(tokyo.summaryText, "東京都（関東）")
        XCTAssertEqual(tokyo.pathText, "日本・関東・東京都")
        XCTAssertFalse(tokyo.summaryText.contains("千代田"))
        XCTAssertFalse(tokyo.pathText.contains("千代田"))
    }

    func testOverseasPinKeepsStateAndDropsLocality() {
        let california = ResidenceResolver.area(
            from: ResidencePlacemark(
                latitude: 37.7749,
                longitude: -122.4194,
                countryCode: "US",
                countryName: "アメリカ合衆国",
                administrativeArea: "California",
                locality: "San Francisco"
            )
        )
        XCTAssertEqual(california.countryCode, "US")
        XCTAssertEqual(california.shortCountryName, "アメリカ")
        XCTAssertEqual(california.administrativeArea, "California")
        XCTAssertNil(california.subRegion)
        XCTAssertNil(california.locality)
        XCTAssertTrue(california.hasPrefectureLevel)
        XCTAssertEqual(california.summaryText, "California（アメリカ）")
        XCTAssertEqual(california.pathText, "アメリカ・California")
        XCTAssertFalse(california.pathText.contains("San Francisco"))
    }

    func testMissingPrefectureFallsBackToNearbyLand() {
        let japanWithoutPrefecture = ResidenceResolver.resolvedArea(
            placemark: ResidencePlacemark(
                latitude: 34.7025,
                longitude: 135.4959,
                countryCode: "JP",
                countryName: "日本",
                administrativeArea: nil,
                locality: "大阪市"
            ),
            latitude: 34.7025,
            longitude: 135.4959
        )
        XCTAssertEqual(japanWithoutPrefecture.administrativeArea, "大阪府")
        XCTAssertEqual(japanWithoutPrefecture.subRegion, "関西")
        XCTAssertNil(japanWithoutPrefecture.locality)
        XCTAssertEqual(japanWithoutPrefecture.summaryText, "大阪府（関西）")
        XCTAssertEqual(japanWithoutPrefecture.pathText, "日本・関西・大阪府")

        let overseasFallback = ResidenceResolver.fallback(latitude: 37.77, longitude: -122.42)
        XCTAssertEqual(overseasFallback.countryCode, "US")
        XCTAssertEqual(overseasFallback.administrativeArea, "California")
        XCTAssertNil(overseasFallback.locality)
        XCTAssertEqual(overseasFallback.summaryText, "California（アメリカ）")
        XCTAssertEqual(overseasFallback.pathText, "アメリカ・California")

        let tokyoFallback = ResidenceResolver.fallback(latitude: 35.68, longitude: 139.76)
        XCTAssertEqual(tokyoFallback.countryCode, "JP")
        XCTAssertEqual(tokyoFallback.administrativeArea, "東京都")
        XCTAssertEqual(tokyoFallback.subRegion, "関東")
        XCTAssertEqual(tokyoFallback.summaryText, "東京都（関東）")
    }

    func testOpenOceanDoesNotInventAPrefecture() {
        let ocean = ResidenceResolver.resolvedArea(
            placemark: nil,
            latitude: 20.0,
            longitude: 160.0
        )
        XCTAssertEqual(ocean, .unset)
        XCTAssertFalse(ocean.hasPrefectureLevel)
    }

    func testFallbackAndLegacyResidenceDecode() throws {
        let legacy = """
        {"country":"japan","region":"kanto","prefecture":"tokyo"}
        """.data(using: .utf8)!
        let decodedLegacy = try JSONDecoder().decode(ResidenceArea.self, from: legacy)
        XCTAssertEqual(decodedLegacy.countryCode, "JP")
        XCTAssertEqual(decodedLegacy.administrativeArea, "東京都")
        XCTAssertEqual(decodedLegacy.subRegion, "関東")
        XCTAssertNil(decodedLegacy.locality)
        XCTAssertEqual(decodedLegacy.summaryText, "東京都（関東）")
        XCTAssertEqual(decodedLegacy.pathText, "日本・関東・東京都")

        let storedWithCity = """
        {"latitude":35.68,"longitude":139.76,"countryCode":"JP","countryName":"日本","administrativeArea":"東京都","subRegion":"関東","locality":"千代田区","granularity":"area"}
        """.data(using: .utf8)!
        let decodedCity = try JSONDecoder().decode(ResidenceArea.self, from: storedWithCity)
        XCTAssertNil(decodedCity.locality)
        XCTAssertEqual(decodedCity.administrativeArea, "東京都")
        XCTAssertEqual(decodedCity.summaryText, "東京都（関東）")
        let tokyoAnchor = ResidenceResolver.japanPrefectureAnchors.first { $0.administrativeArea == "東京都" }
        XCTAssertEqual(decodedCity.latitude, tokyoAnchor?.latitude)
        XCTAssertEqual(decodedCity.longitude, tokyoAnchor?.longitude)

        let encoded = try JSONEncoder().encode(decodedCity)
        let object = try JSONSerialization.jsonObject(with: encoded) as! [String: Any]
        XCTAssertNil(object["locality"])
        XCTAssertEqual(object["administrativeArea"] as? String, "東京都")
        XCTAssertEqual(object["subRegion"] as? String, "関東")
        let roundTrip = try JSONDecoder().decode(ResidenceArea.self, from: encoded)
        XCTAssertEqual(roundTrip.summaryText, "東京都（関東）")
        XCTAssertEqual(roundTrip.countryCode, "JP")
        XCTAssertNil(roundTrip.locality)
    }

    func testLegacyProfileWithoutResidenceStillDecodes() throws {
        let encoder = JSONEncoder()
        let data = try encoder.encode(UserProfile.demo)
        var object = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        object.removeValue(forKey: "residence")
        let legacy = try JSONSerialization.data(withJSONObject: object)
        let decoded = try JSONDecoder().decode(UserProfile.self, from: legacy)
        XCTAssertEqual(decoded.residence, .unset)
        XCTAssertEqual(decoded.displayName, UserProfile.demo.displayName)
    }
}
