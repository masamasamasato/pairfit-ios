import Foundation

/// 本番想定の CloudKit 実装メモ。
///
/// 設計:
/// 1. 自分用 private DB に `CoupleProfile` / `WeightLog` / `WalkRoute` / `FavoriteSpot` / `CheerStamp` を保存
/// 2. ルートレコード `CoupleShare` を作り `CKShare` を付与
/// 3. `UICloudSharingController` で共有リンクをパートナーへ送る
/// 4. 相手は shared DB から同じレコードを購読（`CKQuerySubscription`）
/// 5. 体重の実数値は PrivacyLevel に応じて共有レコードへ書く前に `PrivacySharing.convert` で落とす
///
/// MVP では iCloud コンテナ未設定でも動くよう、実 I/O は `LocalCoupleSyncService` に委譲する。
final class CloudKitCoupleSyncService: CoupleSyncService {
    private let local: LocalCoupleSyncService
    let containerIdentifier = "iCloud.app.futariwalk.mvp"

    init(local: LocalCoupleSyncService = LocalCoupleSyncService()) {
        self.local = local
    }

    func loadSnapshot() async throws -> CoupleSnapshot {
        try await local.loadSnapshot()
    }

    func clearStoredSnapshot() async throws {
        try await local.clearStoredSnapshot()
    }

    func saveSnapshot(_ snapshot: CoupleSnapshot) async throws {
        try await local.saveSnapshot(snapshot)
    }

    func sendCheer(_ stamp: CheerStamp) async throws {
        try await local.sendCheer(stamp)
    }

    func makeShareURL() async throws -> URL {
        // 本番では CKShare.url を返す。コンテナが無い環境ではローカル招待 URL。
        try await local.makeShareURL()
    }
}
