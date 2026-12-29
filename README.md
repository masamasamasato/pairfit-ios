# pairfit-ios

PairFit の iPhone アプリ（Swift / SwiftUI）用リポジトリです。
API の Swift モデルは [pairfit-swagger](https://github.com/masamasamasato/pairfit-swagger) の `openapi/openapi.yaml` から自動生成し、仕様が変わると PR で取り込みます。

## 構成

| パス | 内容 |
| --- | --- |
| `FutariWalk.xcodeproj` | アプリ本体の Xcode プロジェクト。内部名は互換のため `FutariWalk` |
| `FutariWalk/` | SwiftUI の画面、ローカル保存、API クライアント |
| `FutariWalkTests/` | 単体テスト |
| `Packages/PairFitAPI/Package.swift` | 生成済み `Models.swift` を公開する Swift Package |
| `Packages/PairFitAPI/Sources/PairFitAPI/openapi.yaml` | pairfit-swagger から同期した API 仕様 |
| `Packages/PairFitAPI/Sources/PairFitAPI/openapi-generator-config.yaml` | 型とクライアントを生成する設定 |
| `Packages/PairFitAPI/Sources/PairFitAPI/Generated/Models.swift` | 全スキーマを `Codable` / `Sendable` の Swift 型にした生成物。PR で差分を確認するためにコミットする |
| `scripts/generate_swift_models.py` | `Models.swift` を生成する。Xcode なしの ubuntu でも動く |
| `scripts/sync-openapi.sh` | pairfit-swagger から仕様を取得し、`Models.swift` を再生成する |

## Xcode での使い方

1. Xcode で `FutariWalk.xcodeproj` を開く。
2. アプリは `Packages/PairFitAPI` をローカルパッケージとして参照する。
3. スキーム `FutariWalk`、実行先に iPhone Simulator を選んで Run する。
4. ホーム集計の応答は `Generated/Models.swift` の型でデコードする。

プロジェクトを作り直す場合:

```bash
xcodegen generate
open FutariWalk.xcodeproj
```

`Models.swift` は、PR 上でスキーマ変更の差分を見るためと、アプリが API 応答をデコードするために使います。

## API 接続先

接続先 URL は `FutariWalk/API/ApiConst.swift` で一元管理します。

| 接続先 | URL |
| --- | --- |
| ローカルモック | `http://localhost:4010` |
| API Gateway モック | 未デプロイのため空 |
| 本番 | 未デプロイのため空 |

Debug ビルドの既定はローカルモック、Release ビルドの既定は本番です。起動引数 `-PairFitAPIEnv localMock` / `apiGatewayMock` / `production` でも切り替えられます。認証は当面ダミートークン `mock-token` を `Authorization` ヘッダーに付けます。

ホーム（S-01）は `getHomeSummary` を呼びます。起動・プロフィール・記録・散歩・スポット・旅チャレンジも、対応する API を呼びます。取得に失敗したときは、これまでのデモ表示に戻します。保存や削除に失敗したときは「保存できませんでした」「削除できませんでした」と出します。ホームとパートナー向けの応答は生体重・BMI を含みません。写真は署名付き URL の取得まで行い、モックでは実アップロードしません。

ローカルモックは pairfit-swagger で起動します。

```bash
npm run mock
```

コマンドラインで Simulator 向けビルドと単体テスト:

```bash
xcodebuild -scheme FutariWalk -destination 'platform=iOS Simulator,name=iPhone 27.2' -sdk iphonesimulator build
xcodebuild -scheme FutariWalk -destination 'platform=iOS Simulator,name=iPhone 27.2' -sdk iphonesimulator test
```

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

## 初回起動

初回はスプラッシュのあとウェルカム画面を出し、「はじめる」または招待コードからプロフィール登録へ進みます。登録済みの端末はスプラッシュのあとホームへ進みます。

## 画面構成

| タブ | 内容 |
| --- | --- |
| ホーム | ふたりのアバターと体型ステージ。体重｜距離対決カード。先週比・先月比・スタート比。旅チャレンジのミニマップ |
| 散歩 | 散歩記録と旅チャレンジ |
| 記録 | 現在の体重、グラフと履歴 |
| プロフィール | アバターと設定、データ管理 |
