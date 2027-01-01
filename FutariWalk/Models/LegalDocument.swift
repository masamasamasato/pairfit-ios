import Foundation

enum LegalDocumentKind: String, CaseIterable, Identifiable, Equatable {
    case terms
    case privacy
    case licenses

    var id: String { rawValue }

    var title: String {
        switch self {
        case .terms: return LegalDocumentConst.termsTitle
        case .privacy: return LegalDocumentConst.privacyTitle
        case .licenses: return LegalDocumentConst.licensesTitle
        }
    }

    var fileName: String {
        switch self {
        case .terms: return LegalDocumentConst.termsFileName
        case .privacy: return LegalDocumentConst.privacyFileName
        case .licenses: return LegalDocumentConst.licensesFileName
        }
    }

    var rowID: String {
        switch self {
        case .terms: return LegalDocumentConst.termsRowID
        case .privacy: return LegalDocumentConst.privacyRowID
        case .licenses: return LegalDocumentConst.licensesRowID
        }
    }

    var icon: String {
        switch self {
        case .terms: return LegalDocumentConst.termsIcon
        case .privacy: return LegalDocumentConst.privacyIcon
        case .licenses: return LegalDocumentConst.licensesIcon
        }
    }
}

enum LegalBlock: Equatable {
    case heading(String)
    case paragraph(String)
    case bullet(String)
}

enum LegalDocumentStore {
    static func markdown(
        for kind: LegalDocumentKind,
        bundle: Bundle = Bundle(for: LegalDocumentBundle.self)
    ) -> String {
        if let url = bundle.url(
            forResource: kind.fileName,
            withExtension: LegalDocumentConst.markdownExtension,
            subdirectory: LegalDocumentConst.markdownSubdirectory
        ), let text = try? String(contentsOf: url, encoding: .utf8) {
            return text
        }
        if let url = bundle.url(
            forResource: kind.fileName,
            withExtension: LegalDocumentConst.markdownExtension
        ), let text = try? String(contentsOf: url, encoding: .utf8) {
            return text
        }
        return ""
    }

    static func blocks(from markdown: String) -> [LegalBlock] {
        var blocks: [LegalBlock] = []
        var paragraphLines: [String] = []

        func flushParagraph() {
            let text = paragraphLines.joined(separator: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            paragraphLines = []
            guard !text.isEmpty else { return }
            blocks.append(.paragraph(text))
        }

        for rawLine in markdown.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty {
                flushParagraph()
                continue
            }
            if line.hasPrefix("#") {
                flushParagraph()
                let heading = line.drop(while: { $0 == "#" || $0 == " " })
                let text = String(heading).trimmingCharacters(in: .whitespaces)
                guard !text.isEmpty else { continue }
                blocks.append(.heading(text))
                continue
            }
            if line.hasPrefix("- ") {
                flushParagraph()
                let text = String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                guard !text.isEmpty else { continue }
                blocks.append(.bullet(text))
                continue
            }
            paragraphLines.append(line)
        }
        flushParagraph()
        return blocks
    }
}

/// アプリ本体バンドルをテストからも指すための目印。
final class LegalDocumentBundle {}

enum ProfileLegalMenu {
    static let items: [LegalDocumentKind] = LegalDocumentKind.allCases
}
