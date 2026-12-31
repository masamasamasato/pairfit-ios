import UIKit

/// 今のステージの全身画像から、リードタグ用の顔を切り抜く。
enum AvatarFaceCrop {
    private static let cache = NSCache<NSString, UIImage>()

    static func faceImage(
        for gender: Gender,
        stage: AvatarStage,
        in bundle: Bundle = .main
    ) -> UIImage? {
        let name = AvatarCatalog.resourceName(for: gender, stage: stage, index: 0)
        if let cached = cache.object(forKey: name as NSString) {
            return cached
        }
        guard let source = AvatarCatalog.image(for: gender, stage: stage, index: 0, in: bundle),
              let face = faceImage(from: source) else {
            return nil
        }
        cache.setObject(face, forKey: name as NSString)
        return face
    }

    static func faceRect(in image: UIImage) -> CGRect? {
        guard let bitmap = Bitmap(image: image),
              let figure = bitmap.figureBounds() else {
            return nil
        }
        let figureHeight = figure.maxY - figure.minY
        let bandBottom = min(figure.maxY, figure.minY + figureHeight * LeadTagConst.headBandRatio)
        guard let head = bitmap.horizontalBounds(minY: figure.minY, maxY: bandBottom, minX: figure.minX, maxX: figure.maxX) else {
            return nil
        }
        let headWidth = head.maxX - head.minX
        let headHeight = bandBottom - figure.minY
        let side = max(headWidth, headHeight) * LeadTagConst.facePaddingRatio
        let centerX = (head.minX + head.maxX) / 2
        let top = figure.minY - side * LeadTagConst.faceTopLiftRatio
        let left = centerX - side / 2
        return CGRect(x: left, y: top, width: side, height: side)
    }

    static func faceImage(from image: UIImage) -> UIImage? {
        guard let rect = faceRect(in: image),
              let bitmap = Bitmap(image: image) else {
            return nil
        }
        return bitmap.croppedFace(rect: rect)
    }
}

private struct Bitmap {
    var width: Int
    var height: Int
    var pixels: [UInt8]

    init?(image: UIImage) {
        guard let cgImage = image.cgImage else { return nil }
        width = cgImage.width
        height = cgImage.height
        pixels = [UInt8](repeating: 0, count: width * height * 4)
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
            context.translateBy(x: 0, y: CGFloat(height))
            context.scaleBy(x: 1, y: -1)
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
    }

    func figureBounds() -> CGRect? {
        var minX = width
        var minY = height
        var maxX = 0
        var maxY = 0
        for y in 0..<height {
            for x in 0..<width {
                if isFigure(x: x, y: y) {
                    minX = min(minX, x)
                    minY = min(minY, y)
                    maxX = max(maxX, x)
                    maxY = max(maxY, y)
                }
            }
        }
        guard minX <= maxX, minY <= maxY else { return nil }
        return CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
    }

    func horizontalBounds(minY: CGFloat, maxY: CGFloat, minX: CGFloat, maxX: CGFloat) -> (minX: CGFloat, maxX: CGFloat)? {
        let y0 = max(0, Int(minY.rounded(.down)))
        let y1 = min(height, Int(maxY.rounded(.up)))
        let x0 = max(0, Int(minX.rounded(.down)))
        let x1 = min(width, Int(maxX.rounded(.up)))
        var foundMin = width
        var foundMax = 0
        var found = false
        for y in y0..<y1 {
            for x in x0..<x1 {
                if isFigure(x: x, y: y) {
                    found = true
                    foundMin = min(foundMin, x)
                    foundMax = max(foundMax, x)
                }
            }
        }
        guard found else { return nil }
        return (CGFloat(foundMin), CGFloat(foundMax + 1))
    }

    func croppedFace(rect: CGRect) -> UIImage? {
        let side = max(1, Int(rect.width.rounded()))
        var output = [UInt8](repeating: 0, count: side * side * 4)
        let originX = Int(rect.minX.rounded())
        let originY = Int(rect.minY.rounded())
        for y in 0..<side {
            for x in 0..<side {
                let sourceX = originX + x
                let sourceY = originY + y
                let dest = (y * side + x) * 4
                guard sourceX >= 0, sourceY >= 0, sourceX < width, sourceY < height else { continue }
                let source = (sourceY * width + sourceX) * 4
                output[dest] = pixels[source]
                output[dest + 1] = pixels[source + 1]
                output[dest + 2] = pixels[source + 2]
                output[dest + 3] = pixels[source + 3]
            }
        }
        clearBackground(&output, side: side)
        let data = Data(output)
        guard let provider = CGDataProvider(data: data as CFData),
              let cgImage = CGImage(
                width: side,
                height: side,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: side * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: provider,
                decode: nil,
                shouldInterpolate: true,
                intent: .defaultIntent
              ) else {
            return nil
        }
        return UIImage(cgImage: cgImage, scale: 1, orientation: .up)
    }

    private func isFigure(x: Int, y: Int) -> Bool {
        let index = (y * width + x) * 4
        let alpha = pixels[index + 3]
        let luma = Int(pixels[index]) + Int(pixels[index + 1]) + Int(pixels[index + 2])
        return alpha > LeadTagConst.figureAlphaMin && luma > LeadTagConst.figureLumaMin
    }

    private func clearBackground(_ output: inout [UInt8], side: Int) {
        var seen = [Bool](repeating: false, count: side * side)
        var queue: [(Int, Int)] = []
        queue.reserveCapacity(side * 4)
        for x in 0..<side {
            queue.append((x, 0))
            queue.append((x, side - 1))
        }
        for y in 0..<side {
            queue.append((0, y))
            queue.append((side - 1, y))
        }
        var cursor = 0
        while cursor < queue.count {
            let (x, y) = queue[cursor]
            cursor += 1
            if x < 0 || y < 0 || x >= side || y >= side { continue }
            let cell = y * side + x
            if seen[cell] { continue }
            seen[cell] = true
            let index = cell * 4
            let alpha = output[index + 3]
            let luma = Int(output[index]) + Int(output[index + 1]) + Int(output[index + 2])
            let background = alpha <= LeadTagConst.figureAlphaMin || luma <= LeadTagConst.backgroundLumaMax
            guard background else { continue }
            output[index] = 0
            output[index + 1] = 0
            output[index + 2] = 0
            output[index + 3] = 0
            queue.append((x + 1, y))
            queue.append((x - 1, y))
            queue.append((x, y + 1))
            queue.append((x, y - 1))
        }
    }
}
