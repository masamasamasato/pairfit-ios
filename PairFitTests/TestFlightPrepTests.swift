import XCTest
@testable import PairFit

final class TestFlightPrepTests: XCTestCase {
    func testケース1_InfoPlistのビルド番号がビルド設定から入ることを確認する() throws {
        let inputData1 = try Self.appInfoPlist()
        let version = inputData1["CFBundleVersion"] as? String ?? ""
        XCTAssertFalse(version.isEmpty)
        XCTAssertNotEqual(version, "$(CURRENT_PROJECT_VERSION)")
    }

    func testケース2_輸出コンプライアンスの申告が不要であることを確認する() throws {
        let inputData2 = try Self.appInfoPlist()
        XCTAssertEqual(inputData2["ITSAppUsesNonExemptEncryption"] as? Bool, false)
    }

    func testケース3_プライバシーマニフェストにUserDefaultsと収集データがあることを確認する() throws {
        let inputData3 = try Self.privacyManifest()
        let accessed = inputData3["NSPrivacyAccessedAPITypes"] as? [[String: Any]] ?? []
        let reasons = accessed.first?["NSPrivacyAccessedAPITypeReasons"] as? [String] ?? []
        XCTAssertEqual(accessed.first?["NSPrivacyAccessedAPIType"] as? String, "NSPrivacyAccessedAPICategoryUserDefaults")
        XCTAssertEqual(reasons, ["CA92.1"])
        let collected = (inputData3["NSPrivacyCollectedDataTypes"] as? [[String: Any]] ?? []).compactMap {
            $0["NSPrivacyCollectedDataType"] as? String
        }
        XCTAssertEqual(
            collected,
            [
                "NSPrivacyCollectedDataTypeHealth",
                "NSPrivacyCollectedDataTypePreciseLocation",
                "NSPrivacyCollectedDataTypeCoarseLocation",
                "NSPrivacyCollectedDataTypePhotosorVideos",
                "NSPrivacyCollectedDataTypeName",
                "NSPrivacyCollectedDataTypeFitness",
                "NSPrivacyCollectedDataTypeOtherUserContent",
            ]
        )
    }

    func testケース4_本番URLが空や未展開のとき空文字になることを確認する() {
        let inputData4Empty = ApiConst.resolvedProductionURL(plistURL: "")
        let inputData4Placeholder = ApiConst.resolvedProductionURL(plistURL: "$(PAIRFIT_PRODUCTION_URL)")
        XCTAssertEqual(inputData4Empty, "")
        XCTAssertEqual(inputData4Placeholder, "")
    }

    func testケース5_本番URLを渡したときそのURLになることを確認する() {
        let inputData5 = "https://api.example.test"
        XCTAssertEqual(ApiConst.resolvedProductionURL(plistURL: inputData5), inputData5)
    }

    func testケース6_本番URLの末尾に区切りがあるとき除いて返すことを確認する() {
        let inputData6 = "https://api.example.test/"
        XCTAssertEqual(ApiConst.resolvedProductionURL(plistURL: inputData6), "https://api.example.test")
        XCTAssertEqual(
            ApiConst.resolvedProductionURL(plistURL: "https://api.example.test/prod/"),
            "https://api.example.test/prod"
        )
    }

    func testケース7_xcconfigの本番URLがコメントで切れない書き方になっていることを確認する() throws {
        let inputData7 = try String(contentsOf: Self.repoFile("Config/Local.xcconfig.example"), encoding: .utf8)
        XCTAssertTrue(inputData7.contains("https:/$()/"))
        let release = try String(contentsOf: Self.repoFile("Config/Release.xcconfig"), encoding: .utf8)
        XCTAssertTrue(release.contains("https:/$()/"))
        let script = try String(contentsOf: Self.repoFile("scripts/check_release_api_url.sh"), encoding: .utf8)
        XCTAssertTrue(script.contains("https://?*"))
        XCTAssertTrue(script.contains("host="))
        XCTAssertTrue(script.contains("port="))
        XCTAssertTrue(script.contains("*\\?*|*\\#*"))
    }

    func testケース8_本番URLに問い合わせや断片があるときRelease検査が失敗することを確認する() throws {
        let inputData8 = try String(contentsOf: Self.repoFile("scripts/check_release_api_url.sh"), encoding: .utf8)
        XCTAssertTrue(inputData8.contains("*\\?*|*\\#*"))
        XCTAssertTrue(inputData8.contains("問い合わせや断片"))
    }

    func testケース9_整数範囲を超えるポートをRelease検査が拒否する書き方になっていることを確認する() throws {
        let inputData9 = try String(contentsOf: Self.repoFile("scripts/check_release_api_url.sh"), encoding: .utf8)
        XCTAssertTrue(inputData9.contains("maximum_port_digits=5"))
        XCTAssertTrue(inputData9.contains("! [ \"$port\" -ge \"$minimum_port\" ]"))
        XCTAssertTrue(inputData9.contains("! [ \"$port\" -le \"$maximum_port\" ]"))
    }

    func testケース10_再実行でもビルド番号が前回と重ならないことを確認する() throws {
        let inputData10 = try String(contentsOf: Self.repoFile(".github/workflows/testflight.yml"), encoding: .utf8)
        XCTAssertTrue(inputData10.contains("github.run_number"))
        XCTAssertTrue(inputData10.contains("github.run_attempt"))
    }

    private static func repoFile(_ relativePath: String) -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent(relativePath)
    }

    private static func appInfoPlist() throws -> [String: Any] {
        let bundle = Bundle(for: AppModel.self)
        let url = try XCTUnwrap(bundle.url(forResource: "Info", withExtension: "plist"))
        let data = try Data(contentsOf: url)
        let plist = try PropertyListSerialization.propertyList(from: data, format: nil)
        return try XCTUnwrap(plist as? [String: Any])
    }

    private static func privacyManifest() throws -> [String: Any] {
        let bundle = Bundle(for: AppModel.self)
        let url = try XCTUnwrap(bundle.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        let data = try Data(contentsOf: url)
        let plist = try PropertyListSerialization.propertyList(from: data, format: nil)
        return try XCTUnwrap(plist as? [String: Any])
    }
}
