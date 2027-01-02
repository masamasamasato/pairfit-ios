# pairfit-ios

PairFit の iPhone アプリ（Swift / SwiftUI）用リポジトリです。
API の Swift モデルは [pairfit-swagger](https://github.com/masamasamasato/pairfit-swagger) の `openapi/openapi.yaml` から自動生成し、仕様が変わると PR で取り込みます。

## 構成

| パス | 内容 |
| --- | --- |
| `PairFit.xcodeproj` | アプリ本体の Xcode プロジェクト |
| `PairFit/` | SwiftUI の画面、ローカル保存、API クライアント |
| `PairFitTests/` | 単体テスト |
| `Packages/PairFitAPI/Package.swift` | 生成済み `Models.swift` を公開する Swift Package |
| `Packages/PairFitAPI/Sources/PairFitAPI/openapi.yaml` | pairfit-swagger から同期した API 仕様 |
| `Packages/PairFitAPI/Sources/PairFitAPI/openapi-generator-config.yaml` | 型とクライアントを生成する設定 |
| `Packages/PairFitAPI/Sources/PairFitAPI/Generated/Models.swift` | 全スキーマを `Codable` / `Sendable` の Swift 型にした生成物。PR で差分を確認するためにコミットする |
| `scripts/generate_swift_models.py` | `Models.swift` を生成する。Xcode なしの ubuntu でも動く |
| `scripts/sync-openapi.sh` | pairfit-swagger から仕様を取得し、`Models.swift` を再生成する |

## Xcode での使い方

1. Xcode で `PairFit.xcodeproj` を開く。
2. アプリは `Packages/PairFitAPI` をローカルパッケージとして参照する。
3. スキーム `PairFit`、実行先に iPhone Simulator を選んで Run する。
4. ホーム集計の応答は `Generated/Models.swift` の型でデコードする。

プロジェクトを作り直す場合:

```bash
xcodegen generate
open PairFit.xcodeproj
```

`Models.swift` は、PR 上でスキーマ変更の差分を見るためと、アプリが API 応答をデコードするために使います。

## API 接続先

接続先 URL は `PairFit/API/ApiConst.swift` で一元管理します。

| 接続先 | URL |
| --- | --- |
| ローカルモック | `http://localhost:4010`。実機は `Config/Local.xcconfig` の `PAIRFIT_MOCK_HOST` を使う |
| API Gateway モック | 未デプロイのため空 |
| 本番 | 未デプロイのため空。`PAIRFIT_PRODUCTION_URL` で入れる |

Debug ビルドの既定はローカルモック、Release ビルドの既定は本番です。起動引数と保存値での切り替えは Debug だけです。Release で本番 URL が空ならビルドが失敗します。認証は当面ダミートークン `mock-token` を `Authorization` ヘッダーに付けます。

ホーム（S-01）は `getHomeSummary` を呼びます。起動・プロフィール・記録・散歩・スポット・旅チャレンジも、対応する API を呼びます。取得に失敗したときは、これまでのデモ表示に戻します。保存や削除に失敗したときは「保存できませんでした」「削除できませんでした」と出します。ホームとパートナー向けの応答は生体重・BMI を含みません。写真は署名付き URL の取得まで行い、モックでは実アップロードしません。

ローカルモックは pairfit-swagger で起動します。

```bash
npm run mock
```

## 実機で試す

1. Xcode に Apple ID を追加する。
2. `Config/Local.xcconfig.example` を `Config/Local.xcconfig` にコピーし、チーム ID、Bundle ID の接頭辞、Mac のホスト名を書く。
3. pairfit-swagger で `npm run mock -- --host 0.0.0.0` を実行する。
4. iPhone をケーブル接続し、開発者モードをオンにする。
5. 実行先に実機を選んで Run する。
6. iPhone の設定でデベロッパ App を信頼する。
7. 初回起動でローカルネットワークを許可する。

<details>
<summary>補足</summary>

無料チームの署名は 7 日で切れます。切れたら同じ手順で入れ直します。

つながらないときは次を検証します。

- iPhone と Mac が同じ Wi-Fi にある
- Mac のファイアウォールが 4010 番を許可している
- iPhone の設定で PairFit のローカルネットワークが許可されている
- `PAIRFIT_MOCK_HOST` が Mac の Bonjour 名（`<Mac名>.local`）か LAN の IP になっている

HealthKit は無料チームでも使えます。Push、iCloud はこのアプリの署名に含めていません。

</details>

コマンドラインで Simulator 向けビルドと単体テスト:

```bash
xcodebuild -scheme PairFit -destination 'platform=iOS Simulator,name=iPhone 27.2' -sdk iphonesimulator build
xcodebuild -scheme PairFit -destination 'platform=iOS Simulator,name=iPhone 27.2' -sdk iphonesimulator test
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

## TestFlight 配信の下準備

GitHub Actions の `TestFlight` は手動実行だけです。secrets を登録しても、今はまだ配信されません。

<details>
<summary>必要な secrets と設定手順</summary>

リポジトリの Settings → Secrets and variables → Actions に、次の名前だけを登録します。値はここには書きません。

| 名前 | 内容 |
| --- | --- |
| `APP_STORE_CONNECT_API_KEY_ID` | App Store Connect API キーの Key ID |
| `APP_STORE_CONNECT_ISSUER_ID` | App Store Connect の Issuer ID |
| `APP_STORE_CONNECT_API_KEY` | App Store Connect API キーの本文 |
| `APPLE_TEAM_ID` | Apple Developer の Team ID |
| `PAIRFIT_BUNDLE_ID` | アプリの Bundle ID |
| `PAIRFIT_PRODUCTION_URL` | 本番 API の URL。Variables に置く。値は未確定 |

設定手順:

1. Apple Developer に登録する。
2. App ID を登録し、HealthKit と Sign in with Apple を有効にする。
3. App Store Connect でアプリを登録する。
4. API キーは App Manager 以上の権限で作る。
5. 配布用の証明書とプロファイルを用意する。
6. テスターを追加する。
7. 上の名前で GitHub の secrets と variable に登録する。
8. Actions から `TestFlight` を手動実行する。

secrets が1つでも無いときは、ワークフローは配信せず成功で終わります。secrets を登録しても、今は署名なしでアーカイブするだけで、TestFlight へは上げません。ビルド番号は `github.run_number` と `github.run_attempt` を組み合わせます。Sign in with Apple の entitlement は入れてあります。署名付きビルドの前に、App ID で Sign in with Apple を有効にしてください。

`Local.xcconfig` に本番 URL を書くときは、xcconfig の `//` がコメントになるので `https:/$()/` のあとにホストを書きます。GitHub Actions の variable は、この書き方ではなく通常の URL を置きます。

</details>

## 初回起動

初回はスプラッシュのあとウェルカム画面を出し、「はじめる」または招待コードからプロフィール登録へ進みます。登録済みの端末はスプラッシュのあとホームへ進みます。

## 画面構成

| タブ | 内容 |
| --- | --- |
| ホーム | ふたりのアバターと体型ステージ。体重｜距離対決カード。先週比・先月比・スタート比。旅チャレンジのミニマップ |
| 散歩 | 散歩記録と旅チャレンジ |
| 記録 | 現在の体重、グラフと履歴 |
| プロフィール | アバターと設定、データ管理 |
