# pairfit-ios

PairFit の iPhone アプリ（Swift / SwiftUI）用リポジトリです。
API の Swift モデルは [pairfit-swagger](https://github.com/masamasamasato/pairfit-swagger) の `openapi/openapi.yaml` から自動生成し、仕様が変わると PR で取り込みます。

## 構成

| パス | 内容 |
| --- | --- |
| `Packages/PairFitAPI/Package.swift` | Apple 公式 swift-openapi-generator を使う Swift Package |
| `Packages/PairFitAPI/Sources/PairFitAPI/openapi.yaml` | pairfit-swagger から同期した API 仕様 |
| `Packages/PairFitAPI/Sources/PairFitAPI/openapi-generator-config.yaml` | 型とクライアントを生成する設定 |
| `Packages/PairFitAPI/Sources/PairFitAPI/Generated/Models.swift` | 全スキーマを `Codable` / `Sendable` の Swift 型にした生成物。PR で差分を確認するためにコミットする |
| `scripts/generate_swift_models.py` | `Models.swift` を生成する。Xcode なしの ubuntu でも動く |
| `scripts/sync-openapi.sh` | pairfit-swagger から仕様を取得し、`Models.swift` を再生成する |

## Xcode での使い方

1. Xcode で `Packages/PairFitAPI` をローカルパッケージとしてアプリのプロジェクトに追加する。
2. ビルドすると、swift-openapi-generator が `openapi.yaml` から型とクライアントを自動生成する。
3. 生成されたクライアントは `OpenAPIRuntime` と `OpenAPIURLSession` を使って API を呼ぶ。

`Models.swift` は、PR 上でスキーマ変更の差分を見るためのものです。アプリ本体の通信は、Xcode がビルド時に生成するクライアントを使います。

## 自動同期の仕組み

pairfit-swagger の `main` で `openapi/openapi.yaml` が更新されると、このリポジトリへ `openapi-updated` が届きます。
ワークフローが最新の仕様を取得して `Models.swift` を再生成し、差分があれば `chore/sync-openapi-<short-sha>` ブランチで PR を作ります。同じ内容の PR がすでにある場合は作り直しません。

手元で同期する場合は次を実行します。

```bash
pip install pyyaml
bash scripts/sync-openapi.sh
python3 scripts/check_models.py
```

通知を受け取るには、pairfit-swagger 側に `DISPATCH_TOKEN` の登録が必要です。手順は [pairfit-swagger の README](https://github.com/masamasamasato/pairfit-swagger#アプリバックエンドへの自動連携) を参照してください。
