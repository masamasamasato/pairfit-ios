import Foundation

/// カップル間同期の抽象。本番は CloudKit CKShare、MVP はローカル永続化で同じ API を使う。
protocol CoupleSyncService: AnyObject {
    func loadSnapshot() async throws -> CoupleSnapshot
    func clearStoredSnapshot() async throws
    func saveSnapshot(_ snapshot: CoupleSnapshot) async throws
    func sendCheer(_ stamp: CheerStamp) async throws
    /// CKShare 共有リンク。ローカル実装ではデモ URL を返す。
    func makeShareURL() async throws -> URL
}

enum CoupleSyncError: LocalizedError {
    case persistenceFailed
    case cloudKitUnavailable

    var errorDescription: String? {
        switch self {
        case .persistenceFailed: return "データの保存に失敗しました"
        case .cloudKitUnavailable: return "iCloud 同期はまだ準備中です"
        }
    }
}
