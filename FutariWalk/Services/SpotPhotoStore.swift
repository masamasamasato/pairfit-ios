import Foundation
import UIKit

/// スポット写真を端末内に保存し、ファイル名で参照する。
final class SpotPhotoStore {
    static let shared = SpotPhotoStore()

    static let demoResourceNames = [
        "demo_riverside_bench",
        "demo_riverside_path"
    ]

    private let directory: URL
    private let fileManager: FileManager

    init(directory: URL? = nil, fileManager: FileManager = .default) {
        self.fileManager = fileManager
        if let directory {
            self.directory = directory
        } else {
            let support = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? fileManager.temporaryDirectory
            self.directory = support
                .appendingPathComponent("FutariWalk", isDirectory: true)
                .appendingPathComponent("spot-photos", isDirectory: true)
        }
        try? fileManager.createDirectory(at: self.directory, withIntermediateDirectories: true)
    }

    func fileURL(for fileName: String) -> URL {
        directory.appendingPathComponent(fileName)
    }

    func image(named fileName: String) -> UIImage? {
        guard !Self.isRemote(fileName) else { return nil }
        let url = fileURL(for: fileName)
        guard fileManager.fileExists(atPath: url.path) else { return nil }
        return UIImage(contentsOfFile: url.path)
    }

    static func isRemote(_ fileName: String) -> Bool {
        fileName.hasPrefix(ApiConst.httpPrefix)
    }

    @discardableResult
    func saveJPEG(_ image: UIImage, fileName: String? = nil) throws -> String {
        let name = fileName ?? "spot_\(UUID().uuidString).jpg"
        let prepared = Self.resized(image, maxDimension: 1600)
        guard let data = prepared.jpegData(compressionQuality: 0.82) else {
            throw SpotPhotoStoreError.encodeFailed
        }
        try data.write(to: fileURL(for: name), options: .atomic)
        return name
    }

    func delete(_ fileName: String) {
        guard !Self.isRemote(fileName) else { return }
        let url = fileURL(for: fileName)
        try? fileManager.removeItem(at: url)
    }

    func deleteAll(_ fileNames: [String]) {
        fileNames.forEach(delete)
    }

    /// 初回デモ起動時だけ、同梱の散歩写真をローカル保存へコピーする。
    func seedDemoPhotosIfNeeded(bundle: Bundle = .main) {
        for resource in Self.demoResourceNames {
            let fileName = "\(resource).jpg"
            let destination = fileURL(for: fileName)
            guard !fileManager.fileExists(atPath: destination.path) else { continue }
            guard let source = bundle.url(forResource: resource, withExtension: "jpg") else { continue }
            try? fileManager.copyItem(at: source, to: destination)
        }
    }

    private static func resized(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let size = image.size
        let longest = max(size.width, size.height)
        guard longest > maxDimension, longest > 0 else { return image }
        let scale = maxDimension / longest
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: target, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }
}

enum SpotPhotoDraft {
    static func unsaved(draft: [String], original: [String]) -> [String] {
        Array(Set(draft).subtracting(original))
    }
}

enum SpotPhotoStoreError: LocalizedError {
    case encodeFailed

    var errorDescription: String? {
        switch self {
        case .encodeFailed: return "写真を保存できませんでした"
        }
    }
}
