import SwiftUI
import UIKit
import XCTest
@testable import FutariWalk

final class ImageColorTests: XCTestCase {
    func testPaletteHasSixSettledColors() {
        XCTAssertEqual(ImageColor.allCases, [
            .terracotta, .slateBlue, .sage, .rose, .amber, .lavender
        ])
        XCTAssertEqual(ImageColor.terracotta.hex, 0xC25934)
        XCTAssertEqual(ImageColor.slateBlue.hex, 0x3A668C)
        XCTAssertEqual(ImageColor.sage.hex, 0x3D6E5E)
        XCTAssertEqual(ImageColor.rose.hex, 0xB85673)
        XCTAssertEqual(ImageColor.amber.hex, 0xC4882E)
        XCTAssertEqual(ImageColor.lavender.hex, 0x6B5B8E)
        XCTAssertEqual(ImageColor.terracotta.title, "テラコッタ")
        XCTAssertEqual(ImageColor.slateBlue.title, "スレートブルー")
        XCTAssertEqual(ImageColor.sage.title, "セージ")
        XCTAssertEqual(DS.ColorToken.imageTerracotta, Color(hex: 0xC25934))
        XCTAssertEqual(DS.ColorToken.imageSlateBlue, Color(hex: 0x3A668C))
        XCTAssertEqual(DS.ColorToken.imageSage, Color(hex: 0x3D6E5E))
        XCTAssertEqual(DS.ColorToken.imageRose, Color(hex: 0xB85673))
        XCTAssertEqual(DS.ColorToken.imageAmber, Color(hex: 0xC4882E))
        XCTAssertEqual(DS.ColorToken.imageLavender, Color(hex: 0x6B5B8E))
    }

    func testGenderDefaultsResolveFemaleMaleAndUnspecified() {
        XCTAssertEqual(ImageColor.defaultColor(for: .female), .terracotta)
        XCTAssertEqual(ImageColor.defaultColor(for: .male), .slateBlue)
        XCTAssertEqual(ImageColor.defaultColor(for: .other), .sage)
        XCTAssertEqual(ImageColor.defaultColor(for: nil), .sage)
        XCTAssertEqual(UserProfile.demo.gender, .female)
        XCTAssertEqual(UserProfile.demo.imageColor, .terracotta)
        XCTAssertFalse(UserProfile.demo.imageColorManuallySet)
        XCTAssertEqual(PartnerSnapshot.demo.gender, .male)
        XCTAssertEqual(PartnerSnapshot.demo.imageColor, .slateBlue)
        XCTAssertFalse(PartnerSnapshot.demo.imageColorManuallySet)
    }

    func testGenderChangeFollowsDefaultUntilColorIsChosenManually() {
        var profile = UserProfile.demo
        profile.applyGender(.male)
        XCTAssertEqual(profile.gender, .male)
        XCTAssertEqual(profile.imageColor, .slateBlue)
        XCTAssertFalse(profile.imageColorManuallySet)

        profile.selectImageColor(.rose)
        XCTAssertEqual(profile.imageColor, .rose)
        XCTAssertTrue(profile.imageColorManuallySet)

        profile.applyGender(.female)
        XCTAssertEqual(profile.gender, .female)
        XCTAssertEqual(profile.imageColor, .rose)
        XCTAssertTrue(profile.imageColorManuallySet)

        var partner = PartnerSnapshot.demo
        partner.applyGender(.female)
        XCTAssertEqual(partner.imageColor, .terracotta)
        partner.selectImageColor(.lavender)
        partner.applyGender(.male)
        XCTAssertEqual(partner.imageColor, .lavender)
    }

    func testImageColorPersistsThroughSnapshotRoundTrip() async throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("futariwalk-image-color-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }

        let sync = LocalCoupleSyncService(fileURL: url)
        var snapshot = CoupleSnapshot.demo
        snapshot.profile.selectImageColor(.amber)
        snapshot.partner.selectImageColor(.lavender)
        try await sync.saveSnapshot(snapshot)

        let loaded = try await sync.loadSnapshot()
        XCTAssertEqual(loaded.profile.imageColor, .amber)
        XCTAssertTrue(loaded.profile.imageColorManuallySet)
        XCTAssertEqual(loaded.partner.imageColor, .lavender)
        XCTAssertTrue(loaded.partner.imageColorManuallySet)
    }

    func testLegacyProfileWithoutImageColorUsesGenderDefault() throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(UserProfile.demo)
        var object = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        object.removeValue(forKey: "imageColor")
        object.removeValue(forKey: "imageColorManuallySet")
        object["gender"] = "male"
        let legacy = try JSONSerialization.data(withJSONObject: object)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(UserProfile.self, from: legacy)
        XCTAssertEqual(decoded.gender, .male)
        XCTAssertEqual(decoded.imageColor, .slateBlue)
        XCTAssertFalse(decoded.imageColorManuallySet)
    }

    func testLegacyPartnerWithoutImageColorUsesGenderDefault() throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(PartnerSnapshot.demo)
        var object = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        object.removeValue(forKey: "imageColor")
        object.removeValue(forKey: "imageColorManuallySet")
        object["gender"] = "female"
        let legacy = try JSONSerialization.data(withJSONObject: object)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(PartnerSnapshot.self, from: legacy)
        XCTAssertEqual(decoded.gender, .female)
        XCTAssertEqual(decoded.imageColor, .terracotta)
        XCTAssertFalse(decoded.imageColorManuallySet)
    }

    @MainActor
    func testAppModelKeepsManualColorWhenGenderChangesAndPersists() async throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("futariwalk-image-color-model-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }

        let model = AppModel(sync: LocalCoupleSyncService(fileURL: url))
        await model.bootstrap()
        XCTAssertEqual(model.snapshot.profile.imageColor, .terracotta)
        XCTAssertEqual(model.snapshot.partner.imageColor, .slateBlue)

        model.updateGender(.male)
        XCTAssertEqual(model.snapshot.profile.imageColor, .slateBlue)
        XCTAssertFalse(model.snapshot.profile.imageColorManuallySet)

        model.updateImageColor(.amber)
        XCTAssertEqual(model.snapshot.profile.imageColor, .amber)
        XCTAssertTrue(model.snapshot.profile.imageColorManuallySet)

        model.updateGender(.female)
        XCTAssertEqual(model.snapshot.profile.gender, .female)
        XCTAssertEqual(model.snapshot.profile.imageColor, .amber)

        await model.persist()
        let loaded = try await LocalCoupleSyncService(fileURL: url).loadSnapshot()
        XCTAssertEqual(loaded.profile.gender, .female)
        XCTAssertEqual(loaded.profile.imageColor, .amber)
        XCTAssertTrue(loaded.profile.imageColorManuallySet)
        XCTAssertEqual(loaded.partner.imageColor, .slateBlue)
    }

    @MainActor
    func testCase1OnboardingHidesImageColorName() async throws {
        // ケース1：初回登録のイメージカラーを見るとき、色名が文字で表示されないことを確認する
        let model = try await Self.makeModel()
        let hosted = Self.host(
            OnboardingRegisterView(onBack: {}).environmentObject(model)
        )
        let nodes = Self.accessibilityNodes(in: hosted.view)
        XCTAssertTrue(nodes.contains { $0.label == "イメージカラー" })
        XCTAssertFalse(nodes.contains { $0.identifier == "label_onboarding_image_color" })
        XCTAssertFalse(Self.visibleColorNames(in: nodes).contains(model.snapshot.profile.imageColor.title))
        XCTAssertFalse(Self.visibleColorNames(in: nodes).contains(OnboardingDraft.initial.imageColor.title))
    }

    @MainActor
    func testCase2DataManagementHidesImageColorName() async throws {
        // ケース2：データ管理のイメージカラーを見るとき、色名が文字で表示されないことを確認する
        let model = try await Self.makeModel()
        model.updateImageColor(.rose)
        let hosted = Self.host(
            ImageColorPicker(selected: model.snapshot.profile.imageColor) { _ in }
        )
        let nodes = Self.accessibilityNodes(in: hosted.view)
        XCTAssertTrue(nodes.contains { $0.label == "イメージカラー" })
        XCTAssertFalse(nodes.contains { $0.identifier == "label_image_color_name" })
        XCTAssertFalse(Self.visibleColorNames(in: nodes).contains("ローズ"))
    }

    @MainActor
    func testCase3SwatchesKeepVoiceOverNameAndSelection() {
        // ケース3：色の丸を読むとき、VoiceOver の色名と選択状態が残ることを確認する
        let hosted = Self.host(
            ImageColorPicker(selected: .amber) { _ in }
        )
        let nodes = Self.accessibilityNodes(in: hosted.view)
        for color in ImageColor.allCases {
            let swatch = nodes.first { $0.identifier == "swatch_image_color_\(color.rawValue)" }
            XCTAssertEqual(swatch?.label, color.title)
            XCTAssertEqual(swatch?.isSelected, color == .amber)
        }
        XCTAssertFalse(Self.visibleColorNames(in: nodes).contains("アンバー"))
    }

    @MainActor
    private static func makeModel() async throws -> AppModel {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("futariwalk-image-color-ui-\(UUID().uuidString).json")
        let model = AppModel(sync: LocalCoupleSyncService(fileURL: url))
        await model.bootstrap()
        return model
    }

    @MainActor
    private static func host<Content: View>(_ view: Content) -> UIHostingController<Content> {
        let host = UIHostingController(rootView: view)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        window.rootViewController = host
        window.makeKeyAndVisible()
        host.view.frame = window.bounds
        host.view.setNeedsLayout()
        host.view.layoutIfNeeded()
        return host
    }

    private struct AccessNode {
        var identifier: String?
        var label: String?
        var isSelected: Bool
        var isButton: Bool
    }

    @MainActor
    private static func accessibilityNodes(in view: UIView) -> [AccessNode] {
        var nodes: [AccessNode] = []
        func walk(_ view: UIView) {
            nodes.append(
                AccessNode(
                    identifier: view.accessibilityIdentifier,
                    label: view.accessibilityLabel,
                    isSelected: view.accessibilityTraits.contains(.selected),
                    isButton: view.accessibilityTraits.contains(.button)
                )
            )
            if let elements = view.accessibilityElements {
                for element in elements {
                    if let child = element as? UIView {
                        walk(child)
                    } else if let object = element as? NSObject {
                        let identifiable = element as? UIAccessibilityIdentification
                        nodes.append(
                            AccessNode(
                                identifier: identifiable?.accessibilityIdentifier,
                                label: object.accessibilityLabel,
                                isSelected: object.accessibilityTraits.contains(.selected),
                                isButton: object.accessibilityTraits.contains(.button)
                            )
                        )
                    }
                }
            }
            for child in view.subviews {
                walk(child)
            }
        }
        walk(view)
        return nodes
    }

    private static func visibleColorNames(in nodes: [AccessNode]) -> [String] {
        let titles = Set(ImageColor.allCases.map(\.title))
        return nodes.compactMap { node in
            guard let label = node.label, titles.contains(label), !node.isButton else { return nil }
            return label
        }
    }
}
