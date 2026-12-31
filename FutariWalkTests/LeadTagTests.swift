import UIKit
import XCTest
@testable import FutariWalk

final class LeadTagTests: XCTestCase {
    func testWeightLeadPicksMasatoAndFormatsDelta() {
        let tag = LeadTagModel.weight(
            myDelta: -0.6,
            partnerDelta: -0.4,
            myName: "まさと",
            partnerName: "なな"
        )
        XCTAssertEqual(tag.side, .me)
        XCTAssertEqual(tag.name, "まさと")
        XCTAssertEqual(tag.deltaText, "0.2")
        XCTAssertFalse(tag.deltaText.contains("+"))
        XCTAssertFalse(tag.deltaText.contains("-"))
        XCTAssertFalse(tag.deltaText.contains("−"))
        XCTAssertEqual(tag.unit, "kg")
        XCTAssertEqual(tag.accessibilityLabel, "まさとが 0.2 kg リード")
    }

    func testCompactDisplayStillReadsTheFullLead() {
        let tag = LeadTagModel.weight(
            myDelta: -0.6,
            partnerDelta: -0.4,
            myName: "まさと",
            partnerName: "なな"
        )
        // 画面が名前や「リード」を省いても、読み上げは全文のまま。
        XCTAssertEqual(tag.accessibilityLabel, "まさとが 0.2 kg リード")
        XCTAssertEqual(LeadTagConst.leadSuffix, "リード")
    }

    func testWeightLeadPicksNana() {
        let tag = LeadTagModel.weight(
            myDelta: -0.3,
            partnerDelta: -0.5,
            myName: "まさと",
            partnerName: "なな"
        )
        XCTAssertEqual(tag.side, .partner)
        XCTAssertEqual(tag.name, "なな")
        XCTAssertEqual(tag.deltaText, "0.2")
        XCTAssertEqual(tag.accessibilityLabel, "ななが 0.2 kg リード")
    }

    func testWeightTie() {
        let tag = LeadTagModel.weight(
            myDelta: -0.4,
            partnerDelta: -0.4,
            myName: "まさと",
            partnerName: "なな"
        )
        XCTAssertEqual(tag.side, .tie)
        XCTAssertNil(tag.name)
        XCTAssertEqual(tag.deltaText, "")
        XCTAssertEqual(tag.accessibilityLabel, "同点")

        let zero = LeadTagModel.weight(
            myDelta: 0.0,
            partnerDelta: 0.0,
            myName: "まさと",
            partnerName: "なな"
        )
        XCTAssertEqual(zero.side, .tie)
        XCTAssertEqual(zero.deltaText, "")
        XCTAssertEqual(zero.accessibilityLabel, "同点")
    }

    func testDistanceLeadFormatsTwoPointSix() {
        let mine = LeadTagModel.distance(
            mine: 12.4,
            partner: 9.8,
            myName: "まさと",
            partnerName: "なな"
        )
        XCTAssertEqual(mine.side, .me)
        XCTAssertEqual(mine.deltaText, "2.6")
        XCTAssertEqual(mine.unit, "km")
        XCTAssertEqual(mine.accessibilityLabel, "まさとが 2.6 km リード")

        let partner = LeadTagModel.distance(
            mine: 9.8,
            partner: 12.4,
            myName: "まさと",
            partnerName: "なな"
        )
        XCTAssertEqual(partner.side, .partner)
        XCTAssertEqual(partner.name, "なな")
        XCTAssertEqual(partner.deltaText, "2.6")
        XCTAssertEqual(partner.accessibilityLabel, "ななが 2.6 km リード")
    }

    func testDistanceTie() {
        let tag = LeadTagModel.distance(
            mine: 10,
            partner: 10,
            myName: "まさと",
            partnerName: "なな"
        )
        XCTAssertEqual(tag.side, .tie)
        XCTAssertEqual(tag.deltaText, "")
        XCTAssertEqual(tag.accessibilityLabel, "同点")
    }

    func testDeltaTextKeepsOneDecimalWithoutSign() {
        XCTAssertEqual(LeadTagModel.deltaText(0.2), "0.2")
        XCTAssertEqual(LeadTagModel.deltaText(2.6), "2.6")
        XCTAssertEqual(LeadTagModel.deltaText(-0.2), "0.2")
        XCTAssertEqual(LeadTagModel.deltaText(0.0), "0.0")
        XCTAssertEqual(LeadTagModel.deltaText(-0.0), "0.0")
        XCTAssertFalse(LeadTagModel.deltaText(-2.6).contains("+"))
        XCTAssertFalse(LeadTagModel.deltaText(-2.6).contains("-"))
        XCTAssertFalse(LeadTagModel.deltaText(-2.6).contains("−"))
        XCTAssertEqual(LeadTagModel.deltaText(-2.6), "2.6")
    }

    func testNegativeLeadStillShowsAbsoluteDelta() {
        let weight = LeadTagModel.weight(
            myDelta: -0.3,
            partnerDelta: -0.5,
            myName: "まさと",
            partnerName: "なな"
        )
        XCTAssertEqual(weight.side, .partner)
        XCTAssertEqual(weight.deltaText, "0.2")

        let distance = LeadTagModel.distance(
            mine: 9.8,
            partner: 12.4,
            myName: "まさと",
            partnerName: "なな"
        )
        XCTAssertEqual(distance.side, .partner)
        XCTAssertEqual(distance.deltaText, "2.6")
    }

    func testLeadTagConstantsMatchCompactBalance() {
        XCTAssertEqual(LeadTagConst.height, 28)
        XCTAssertLessThan(LeadTagConst.height, 34)
        XCTAssertEqual(LeadTagConst.faceSide, 20)
        XCTAssertEqual(LeadTagConst.leadingPadding, 3)
        XCTAssertEqual(LeadTagConst.trailingPadding, 10)
        XCTAssertEqual(LeadTagConst.itemSpacing, 4)
        XCTAssertEqual(LeadTagConst.tieOverlap, 6)
        XCTAssertEqual(LeadTagConst.borderWidth, 1)
        XCTAssertEqual(LeadTagConst.nameSize, 11)
        XCTAssertEqual(LeadTagConst.valueSize, 13)
        XCTAssertEqual(LeadTagConst.unitSize, 11)
        XCTAssertEqual(LeadTagConst.suffixSize, 11)
        XCTAssertEqual(LeadTagConst.masatoHex, 0x3A668C)
        XCTAssertEqual(LeadTagConst.nanaBorderHex, 0xC25934)
        XCTAssertEqual(LeadTagConst.nanaValueHex, 0xA64826)
        XCTAssertEqual(LeadTagConst.nameHex, 0x1E1C1A)
        XCTAssertEqual(LeadTagConst.suffixHex, 0x5C5C66)
        XCTAssertEqual(LeadTagConst.valueHex(forBorder: 0x3A668C), 0x3A668C)
        XCTAssertEqual(LeadTagConst.valueHex(forBorder: 0xC25934), 0xA64826)
        XCTAssertEqual(LeadTagConst.valueHex(forBorder: 0xC4882E), 0x9C6C24)
    }

    func testFaceCropTakesTheHeadFromCurrentStageArt() throws {
        let source = try XCTUnwrap(AvatarCatalog.image(for: .male, stage: .stage4, index: 0))
        let rect = try XCTUnwrap(AvatarFaceCrop.faceRect(in: source))
        XCTAssertLessThan(rect.minY, 220)
        XCTAssertGreaterThan(rect.minY, 120)
        XCTAssertGreaterThan(rect.width, 140)
        XCTAssertLessThan(rect.width, 320)
        XCTAssertEqual(rect.width, rect.height, accuracy: 1)

        let face = try XCTUnwrap(AvatarFaceCrop.faceImage(from: source))
        XCTAssertEqual(face.cgImage?.width, face.cgImage?.height)
        XCTAssertLessThan(face.cgImage?.width ?? 1024, 400)
        XCTAssertGreaterThan(opaquePixelCount(face), 200)
        XCTAssertGreaterThan(
            darkPixelCount(face, topFraction: 0.4),
            darkPixelCount(face, topFraction: 0.4, fromBottom: true),
            "顔の切り抜きが上下逆だと、上側より下側に暗い画素が集まります"
        )
    }

    private func opaquePixelCount(_ image: UIImage) -> Int {
        guard let cgImage = image.cgImage else { return 0 }
        let width = cgImage.width
        let height = cgImage.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = pixels.withUnsafeMutableBytes { raw -> Bool in
            guard let context = CGContext(
                data: raw.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else {
                return false
            }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return 0 }
        var count = 0
        for index in stride(from: 3, to: pixels.count, by: 4) where pixels[index] > 20 {
            count += 1
        }
        return count
    }

    private func darkPixelCount(_ image: UIImage, topFraction: CGFloat, fromBottom: Bool = false) -> Int {
        guard let cgImage = image.cgImage else { return 0 }
        let width = cgImage.width
        let height = cgImage.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = pixels.withUnsafeMutableBytes { raw -> Bool in
            guard let context = CGContext(
                data: raw.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else {
                return false
            }
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return 0 }
        let band = max(1, Int(CGFloat(height) * topFraction))
        let startY = fromBottom ? height - band : 0
        var count = 0
        for y in startY..<(startY + band) {
            for x in 0..<width {
                let index = (y * width + x) * 4
                let alpha = pixels[index + 3]
                let luma = Int(pixels[index]) + Int(pixels[index + 1]) + Int(pixels[index + 2])
                if alpha > 20 && luma < 220 {
                    count += 1
                }
            }
        }
        return count
    }
}
