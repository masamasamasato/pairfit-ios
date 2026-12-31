import SwiftUI
import UIKit
import XCTest
@testable import FutariWalk

final class SplashMarkTests: XCTestCase {
    func testCase1LogoHeightIsAroundSixtyFourPoints() {
        // ケース1：スプラッシュのロゴ定数を読むとき、高さが64pt前後であることを確認する
        XCTAssertEqual(SplashMarkConst.height, 64)
        XCTAssertGreaterThanOrEqual(SplashMarkConst.height, 56)
        XCTAssertLessThanOrEqual(SplashMarkConst.height, 72)
        XCTAssertEqual(SplashMarkConst.width, SplashMarkConst.height * SplashMarkConst.aspectRatio, accuracy: 0.01)
        XCTAssertEqual(SplashMarkConst.stackSpacing, DS.Space.md)
        XCTAssertEqual(SplashMarkConst.titleSize, 34)
        XCTAssertEqual(SplashMarkConst.titleTracking, -0.6)
    }

    func testCase2LogoAssetIsTransparentWithoutWhiteBox() throws {
        // ケース2：ロゴ画像アセットを読むとき、透過PNGで白い箱がないことを確認する
        let image = try XCTUnwrap(Self.logoImage())
        XCTAssertEqual(image.size.height, SplashMarkConst.height, accuracy: 0.5)
        XCTAssertEqual(image.size.width, SplashMarkConst.width, accuracy: 1.0)

        let pixels = try XCTUnwrap(Self.rgbaPixels(from: image))
        let width = pixels.width
        let height = pixels.height
        XCTAssertGreaterThan(width, 0)
        XCTAssertGreaterThan(height, 0)

        let corners = [
            pixels.alpha(x: 0, y: 0),
            pixels.alpha(x: width - 1, y: 0),
            pixels.alpha(x: 0, y: height - 1),
            pixels.alpha(x: width - 1, y: height - 1)
        ]
        for alpha in corners {
            XCTAssertEqual(alpha, 0, "角が透過していない")
        }

        var opaqueWhite = 0
        var visible = 0
        for y in 0..<height {
            for x in 0..<width {
                let sample = pixels.sample(x: x, y: y)
                if sample.a < 16 { continue }
                visible += 1
                if sample.r > 245 && sample.g > 245 && sample.b > 245 && sample.a > 200 {
                    opaqueWhite += 1
                }
            }
        }
        XCTAssertGreaterThan(visible, 100)
        XCTAssertEqual(opaqueWhite, 0, "白い箱が残っている")
    }

    func testCase3LogoKeepsIconBlueAndTerracotta() throws {
        // ケース3：ロゴ画像の色を見るとき、アイコンと同じ青とテラコッタであることを確認する
        let image = try XCTUnwrap(Self.logoImage())
        let pixels = try XCTUnwrap(Self.rgbaPixels(from: image))

        var sawBlue = false
        var sawTerracotta = false
        for y in 0..<pixels.height {
            for x in 0..<pixels.width {
                let sample = pixels.sample(x: x, y: y)
                guard sample.a > 240 else { continue }
                if Self.isNear(sample, hex: 0x3A668C) { sawBlue = true }
                if Self.isNear(sample, hex: 0xC25934) { sawTerracotta = true }
            }
        }
        XCTAssertTrue(sawBlue)
        XCTAssertTrue(sawTerracotta)
        XCTAssertEqual(DS.ColorToken.imageSlateBlue, Color(hex: 0x3A668C))
        XCTAssertEqual(DS.ColorToken.imageTerracotta, Color(hex: 0xC25934))
    }

    func testCase4LaunchScreenUsesTheSameLogoStoryboard() {
        // ケース4：Launch Screen の設定を読むとき、同じロゴ用ストーリーボードが指定されていることを確認する
        let bundle = Bundle(for: AppModel.self)
        XCTAssertEqual(
            bundle.object(forInfoDictionaryKey: "UILaunchStoryboardName") as? String,
            SplashMarkConst.launchStoryboardName
        )
        XCTAssertNotNil(bundle.path(forResource: SplashMarkConst.launchStoryboardName, ofType: "storyboardc"))
        XCTAssertNotNil(Self.logoImage())
    }

    func testCase5SplashDurationStaysTheSame() {
        // ケース5：スプラッシュの表示時間を読むとき、既存の1.05秒のままであることを確認する
        XCTAssertEqual(LaunchRouter.splashDuration, 1.05)
        XCTAssertEqual(AppIdentity.displayName, "PairFit")
    }

    func testCase6LogoIsDecorativeForVoiceOver() {
        // ケース6：ロゴの読み上げ設定を読むとき、装飾扱いで読み上げないことを確認する
        XCTAssertTrue(SplashMarkConst.isDecorative)
        XCTAssertEqual(SplashMarkConst.assetName, "SplashLogo")
    }

    func testCase7BuiltInfoPlistKeepsLaunchStoryboard() {
        // ケース7：ビルド済みの起動設定を読むとき、LaunchScreen が指定され UILaunchScreen が残っていないことを確認する
        let bundle = Bundle(for: AppModel.self)
        XCTAssertEqual(
            bundle.object(forInfoDictionaryKey: "UILaunchStoryboardName") as? String,
            SplashMarkConst.launchStoryboardName
        )
        XCTAssertNil(bundle.object(forInfoDictionaryKey: "UILaunchScreen"))
    }

    func testCase8LaunchTitleUsesTheSameTrackingAsSplash() throws {
        // ケース8：Launch Screen の PairFit を読むとき、スプラッシュと同じ字間 -0.6 であることを確認する
        let bundle = Bundle(for: AppModel.self)
        let storyboard = UIStoryboard(name: SplashMarkConst.launchStoryboardName, bundle: bundle)
        let controller = try XCTUnwrap(storyboard.instantiateInitialViewController())
        controller.loadViewIfNeeded()
        let label = try XCTUnwrap(Self.findLabel(in: controller.view, text: AppIdentity.displayName))
        let attributed = try XCTUnwrap(label.attributedText)
        XCTAssertEqual(attributed.string, AppIdentity.displayName)
        var foundKern = false
        attributed.enumerateAttribute(.kern, in: NSRange(location: 0, length: attributed.length)) { value, _, _ in
            guard let value else { return }
            foundKern = true
            let tracking: CGFloat
            if let number = value as? NSNumber {
                tracking = CGFloat(truncating: number)
            } else if let number = value as? CGFloat {
                tracking = number
            } else {
                tracking = 0
            }
            XCTAssertEqual(tracking, SplashMarkConst.titleTracking, accuracy: 0.01)
        }
        XCTAssertTrue(foundKern, "Launch Screen の PairFit に字間が入っていない")
    }

    private static func logoImage() -> UIImage? {
        UIImage(named: SplashMarkConst.assetName, in: Bundle(for: AppModel.self), compatibleWith: nil)
    }

    private static func findLabel(in view: UIView, text: String) -> UILabel? {
        if let label = view as? UILabel, label.text == text || label.attributedText?.string == text {
            return label
        }
        for child in view.subviews {
            if let match = findLabel(in: child, text: text) {
                return match
            }
        }
        return nil
    }

    private static func isNear(_ sample: PixelSample, hex: UInt32, tolerance: Int = 18) -> Bool {
        let r = Int((hex >> 16) & 0xFF)
        let g = Int((hex >> 8) & 0xFF)
        let b = Int(hex & 0xFF)
        return abs(Int(sample.r) - r) <= tolerance
            && abs(Int(sample.g) - g) <= tolerance
            && abs(Int(sample.b) - b) <= tolerance
    }
}

private struct PixelSample {
    var r: UInt8
    var g: UInt8
    var b: UInt8
    var a: UInt8
}

private struct PixelBuffer {
    let width: Int
    let height: Int
    let bytes: [UInt8]

    func sample(x: Int, y: Int) -> PixelSample {
        let i = (y * width + x) * 4
        return PixelSample(r: bytes[i], g: bytes[i + 1], b: bytes[i + 2], a: bytes[i + 3])
    }

    func alpha(x: Int, y: Int) -> UInt8 {
        sample(x: x, y: y).a
    }
}

private extension SplashMarkTests {
    static func rgbaPixels(from image: UIImage) -> PixelBuffer? {
        guard let cgImage = image.cgImage else { return nil }
        let width = cgImage.width
        let height = cgImage.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let context = CGContext(
            data: &bytes,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        return PixelBuffer(width: width, height: height, bytes: bytes)
    }
}
