import Foundation

/// 端末内 JSON 永続化。TestFlight 内部テストですぐ動作確認できる実装。
final class LocalCoupleSyncService: CoupleSyncService {
    private let fileURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    private let queue = DispatchQueue(label: "app.futariwalk.local-sync")

    init(fileURL: URL? = nil) {
        let folder: URL
        if let fileURL {
            self.fileURL = fileURL
            folder = fileURL.deletingLastPathComponent()
        } else {
            let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            folder = support.appendingPathComponent("FutariWalk", isDirectory: true)
            self.fileURL = folder.appendingPathComponent("couple-snapshot.json")
        }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        self.encoder = encoder

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder
    }

    func loadSnapshot() async throws -> CoupleSnapshot {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                do {
                    continuation.resume(returning: try self.readSnapshot())
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    func clearStoredSnapshot() async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            queue.async {
                do {
                    if FileManager.default.fileExists(atPath: self.fileURL.path) {
                        try FileManager.default.removeItem(at: self.fileURL)
                    }
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    func saveSnapshot(_ snapshot: CoupleSnapshot) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            queue.async {
                do {
                    try self.writeSnapshot(snapshot)
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    func sendCheer(_ stamp: CheerStamp) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            queue.async {
                do {
                    var snapshot = try self.readSnapshot()
                    snapshot.stamps.insert(stamp, at: 0)
                    try self.writeSnapshot(snapshot)
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private func readSnapshot() throws -> CoupleSnapshot {
        if FileManager.default.fileExists(atPath: fileURL.path) {
            let data = try Data(contentsOf: fileURL)
            return try decoder.decode(CoupleSnapshot.self, from: data)
        }
        SpotPhotoStore.shared.seedDemoPhotosIfNeeded()
        var demo = CoupleSnapshot.demo
        demo.hasCompletedOnboarding = false
        try writeSnapshot(demo)
        return demo
    }

    private func writeSnapshot(_ snapshot: CoupleSnapshot) throws {
        let data = try encoder.encode(snapshot)
        try data.write(to: fileURL, options: .atomic)
    }

    func makeShareURL() async throws -> URL {
        URL(string: "https://futariwalk.app/invite/local-demo")!
    }
}
