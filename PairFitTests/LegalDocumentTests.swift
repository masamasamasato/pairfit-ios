import XCTest
@testable import PairFit

final class LegalDocumentTests: XCTestCase {
    func testケース1_規約の種類が3つでタイトルが指定どおりであることを確認する() {
        let inputData1 = LegalDocumentKind.allCases
        XCTAssertEqual(inputData1, [.terms, .privacy, .licenses])
        XCTAssertEqual(LegalDocumentKind.terms.title, "利用規約")
        XCTAssertEqual(LegalDocumentKind.privacy.title, "プライバシーポリシー")
        XCTAssertEqual(LegalDocumentKind.licenses.title, "著作権・ライセンス")
    }

    func testケース2_プロフィールの規約行が3つであることを確認する() {
        let inputData2 = ProfileLegalMenu.items
        XCTAssertEqual(inputData2.map(\.title), ["利用規約", "プライバシーポリシー", "著作権・ライセンス"])
        XCTAssertEqual(ProfileMenu.sheetItems, [.weight, .targetWeight, .partner, .dataManagement])
    }

    func testケース3_同梱Markdownが読めて空でないことを確認する() {
        for kind in LegalDocumentKind.allCases {
            let inputData3 = LegalDocumentStore.markdown(for: kind)
            XCTAssertFalse(inputData3.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, kind.title)
        }
    }

    func testケース4_制定日と最終更新日が定数で持つことを確認する() {
        let inputData4Enacted = LegalDocumentConst.enactedOn
        let inputData4Updated = LegalDocumentConst.updatedOn
        XCTAssertEqual(LegalDocumentConst.enactedLabel, "制定日")
        XCTAssertEqual(LegalDocumentConst.updatedLabel, "最終更新日")
        XCTAssertFalse(inputData4Enacted.isEmpty)
        XCTAssertFalse(inputData4Updated.isEmpty)
    }

    func testケース5_利用規約に必要な項目が含まれることを確認する() {
        let inputData5 = LegalDocumentStore.markdown(for: .terms)
        for heading in ["適用", "アカウント", "禁止事項", "サービスの変更・停止", "免責", "知的財産権", "規約の変更", "準拠法"] {
            XCTAssertTrue(inputData5.contains(heading), heading)
        }
        XCTAssertTrue(inputData5.contains("健康や医療の助言ではありません"))
        XCTAssertTrue(inputData5.contains("散歩中の事故"))
        XCTAssertTrue(inputData5.contains("運営者の故意または重大な過失による場合を除き、"))
        XCTAssertTrue(inputData5.contains("運営者は責任を負いません"))
        XCTAssertTrue(inputData5.contains("日本法"))
        XCTAssertTrue(inputData5.contains(LegalDocumentConst.operatorPlaceholder))
    }

    func testケース6_プライバシーポリシーに取得情報と必要な項目が含まれることを確認する() {
        let inputData6 = LegalDocumentStore.markdown(for: .privacy)
        for item in ["ユーザー名", "性別", "身長", "体重", "目標体重", "居住エリア", "位置情報", "ルート", "写真", "メモ", "ヘルスケアの歩行距離"] {
            XCTAssertTrue(inputData6.contains(item), item)
        }
        for heading in ["利用目的", "パートナーへの共有範囲", "保存先と保存期間", "第三者提供", "アカウント削除", "問い合わせ先", "改定"] {
            XCTAssertTrue(inputData6.contains(heading), heading)
        }
        XCTAssertTrue(inputData6.contains("AWS"))
        XCTAssertTrue(inputData6.contains("記録リセット"))
        XCTAssertTrue(inputData6.contains("プロフィール、スポット、写真、パートナー連携は残ります"))
        XCTAssertTrue(inputData6.contains("広告や第三者のために使いません"))
        XCTAssertTrue(inputData6.contains(LegalDocumentConst.contactPlaceholder))
        XCTAssertTrue(inputData6.contains("アカウントを削除するまで保存し、削除したときに消去します。"))
        XCTAssertFalse(inputData6.contains("（保存期間）"))
    }

    func testケース7_著作権表示と地図の扱いがライセンス文面にあることを確認する() {
        let inputData7 = LegalDocumentStore.markdown(for: .licenses)
        XCTAssertTrue(inputData7.contains(LegalDocumentConst.copyrightNotice))
        XCTAssertTrue(inputData7.contains("オープンソースライブラリを組み込んでいません"))
        XCTAssertTrue(inputData7.contains("Apple マップ"))
        XCTAssertTrue(inputData7.contains("標準フォント"))
    }

    func testケース8_差し替え箇所以外にメールアドレスを含まないことを確認する() {
        let inputData8 = LegalDocumentKind.allCases.map { LegalDocumentStore.markdown(for: $0) }.joined()
        XCTAssertFalse(inputData8.contains("@"))
        XCTAssertTrue(inputData8.contains(LegalDocumentConst.operatorPlaceholder))
        XCTAssertTrue(inputData8.contains(LegalDocumentConst.contactPlaceholder))
    }

    func testケース9_見出しと箇条書きと段落に分けられることを確認する() {
        let inputData9 = """
        # 適用

        本文です。

        - 項目A
        - 項目B
        """
        XCTAssertEqual(
            LegalDocumentStore.blocks(from: inputData9),
            [
                .heading("適用"),
                .paragraph("本文です。"),
                .bullet("項目A"),
                .bullet("項目B")
            ]
        )
    }

    func testケース10_空のMarkdownはブロックが空であることを確認する() {
        let inputData10 = "   \n\n"
        XCTAssertTrue(LegalDocumentStore.blocks(from: inputData10).isEmpty)
    }

    func testケース11_同意の導線文言が指定どおりであることを確認する() {
        let inputData11 = LegalDocumentConst.agreementLead
        XCTAssertEqual(inputData11, "利用規約とプライバシーポリシーに同意してはじめる")
        XCTAssertEqual(LegalDocumentConst.agreementTermsLink, "利用規約")
        XCTAssertEqual(LegalDocumentConst.agreementPrivacyLink, "プライバシーポリシー")
    }

    func testケース12_存在しないファイル名の本文は空であることを確認する() {
        let inputData12 = Bundle(for: LegalDocumentTests.self)
        XCTAssertEqual(LegalDocumentStore.markdown(for: .terms, bundle: inputData12), "")
    }

    func testケース13_見出し記号だけの行は無視することを確認する() {
        let inputData13 = "#\n# 適用"
        XCTAssertEqual(LegalDocumentStore.blocks(from: inputData13), [.heading("適用")])
    }

    func testケース14_通知設定は端末内に保存しサーバーへ送らないと書いてあることを確認する() {
        let inputData14 = LegalDocumentStore.markdown(for: .privacy)
        XCTAssertTrue(inputData14.contains("通知設定は端末内に保存し、サーバーへは送りません"))
    }
}
