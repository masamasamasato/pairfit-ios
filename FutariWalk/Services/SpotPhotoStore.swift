import Foundation
import UIKit

/// スポット写真を端末内に保存し、ファイル名で参照する。
final class SpotPhotoStore {
    static let shared = SpotPhotoStore()

    static let demoResourceNames = [
        "demo_riverside_bench",
        "demo_riverside_path"
    ]

    let directory: URL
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
        safeFileURL(for: fileName) ?? directory.appendingPathComponent("invalid")
    }

    func image(named fileName: String) -> UIImage? {
        guard !Self.isRemote(fileName) else { return nil }
        guard let url = safeFileURL(for: fileName) else { return nil }
        guard fileManager.fileExists(atPath: url.path) else { return nil }
        return UIImage(contentsOfFile: url.path)
    }

    static func isRemote(_ fileName: String) -> Bool {
        fileName.hasPrefix(ApiConst.httpPrefix)
    }

    @discardableResult
    func saveJPEG(_ image: UIImage, fileName: String? = nil) throws -> String {
        let name = fileName ?? "spot_\(UUID().uuidString).jpg"
        guard let url = safeFileURL(for: name) else {
            throw SpotPhotoStoreError.invalidFileName
        }
        let prepared = Self.resized(image, maxDimension: 1600)
        guard let data = prepared.jpegData(compressionQuality: 0.82) else {
            throw SpotPhotoStoreError.encodeFailed
        }
        try data.write(to: url, options: .atomic)
        return name
    }

    func delete(_ fileName: String) {
        guard !Self.isRemote(fileName) else { return }
        guard let url = safeFileURL(for: fileName) else { return }
        try? fileManager.removeItem(at: url)
    }

    func safeFileURL(for fileName: String) -> URL? {
        guard let safe = Self.safeFileName(fileName) else { return nil }
        let root = directory.standardizedFileURL
        let url = root.appendingPathComponent(safe).standardizedFileURL
        guard url.deletingLastPathComponent().path == root.path else { return nil }
        return url
    }

    static func safeFileName(_ fileName: String) -> String? {
        let base = (fileName as NSString).lastPathComponent
        guard base == fileName, !base.isEmpty, base != ".", base != ".." else { return nil }
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "._-"))
        guard base.unicodeScalars.allSatisfy({ allowed.contains($0) }) else { return nil }
        return base
    }

    func deleteAll(_ fileNames: [String]) {
        fileNames.forEach(delete)
    }

    func removeAllStoredPhotos() throws {
        let names = try fileManager.contentsOfDirectory(atPath: directory.path)
        for name in names {
            let url = directory.appendingPathComponent(name)
            try fileManager.removeItem(at: url)
        }
    }

    func deleteThrowing(_ fileName: String) throws {
        guard !Self.isRemote(fileName) else { return }
        guard let url = safeFileURL(for: fileName) else { return }
        guard fileManager.fileExists(atPath: url.path) else { return }
        try fileManager.removeItem(at: url)
    }

    /// 初回デモ起動時だけ、同梱の散歩写真をローカル保存へコピーする。
    func seedDemoPhotosIfNeeded(bundle: Bundle = .main) {
        for resource in Self.demoResourceNames {
            let fileName = "\(resource).jpg"
            guard let destination = safeFileURL(for: fileName) else { continue }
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
    case invalidFileName

    var errorDescription: String? {
        switch self {
        case .encodeFailed: return "写真を保存できませんでした"
        case .invalidFileName: return "写真を保存できませんでした"
        }
    }
}
