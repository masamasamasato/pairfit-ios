import SwiftUI

struct LegalDocumentView: View {
    let kind: LegalDocumentKind
    var onClose: (() -> Void)?

    @Environment(\.dismiss) private var dismiss

    private var blocks: [LegalBlock] {
        LegalDocumentStore.blocks(from: LegalDocumentStore.markdown(for: kind))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Space.md) {
                    dateRow
                    if blocks.isEmpty {
                        Text(LegalDocumentConst.missingBody)
                            .font(DS.FontToken.body)
                            .foregroundStyle(DS.ColorToken.textSecondary)
                    } else {
                        ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                            blockView(block)
                        }
                    }
                }
                .padding(.horizontal, DS.Space.screen)
                .padding(.vertical, DS.Space.md)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(DS.ColorToken.canvas.ignoresSafeArea())
            .navigationTitle(kind.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(LegalDocumentConst.closeTitle) {
                        if let onClose {
                            onClose()
                        } else {
                            dismiss()
                        }
                    }
                    .accessibilityIdentifier("button_legal_close")
                }
            }
        }
        .accessibilityIdentifier(LegalDocumentConst.screenID)
    }

    private var dateRow: some View {
        VStack(alignment: .leading, spacing: DS.Space.xxs) {
            Text("\(LegalDocumentConst.enactedLabel) \(LegalDocumentConst.enactedOn)")
            Text("\(LegalDocumentConst.updatedLabel) \(LegalDocumentConst.updatedOn)")
        }
        .font(DS.FontToken.caption)
        .foregroundStyle(DS.ColorToken.textSecondary)
        .accessibilityIdentifier("label_legal_dates")
    }

    @ViewBuilder
    private func blockView(_ block: LegalBlock) -> some View {
        switch block {
        case .heading(let text):
            Text(text)
                .font(DS.FontToken.sectionTitle)
                .foregroundStyle(DS.ColorToken.textPrimary)
                .padding(.top, DS.Space.xs)
                .accessibilityAddTraits(.isHeader)
        case .paragraph(let text):
            Text(text)
                .font(DS.FontToken.body)
                .foregroundStyle(DS.ColorToken.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        case .bullet(let text):
            HStack(alignment: .top, spacing: DS.Space.xs) {
                Text("・")
                    .font(DS.FontToken.body)
                    .foregroundStyle(DS.ColorToken.textSecondary)
                Text(text)
                    .font(DS.FontToken.body)
                    .foregroundStyle(DS.ColorToken.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct OnboardingAgreementLinks: View {
    var onOpen: (LegalDocumentKind) -> Void

    var body: some View {
        VStack(spacing: DS.Space.xxs) {
            HStack(spacing: 0) {
                Button(LegalDocumentConst.agreementTermsLink) {
                    onOpen(.terms)
                }
                .underline()
                .accessibilityIdentifier(LegalDocumentConst.agreementTermsID)

                Text("と")
                    .foregroundStyle(DS.ColorToken.textSecondary)

                Button(LegalDocumentConst.agreementPrivacyLink) {
                    onOpen(.privacy)
                }
                .underline()
                .accessibilityIdentifier(LegalDocumentConst.agreementPrivacyID)
            }
            Text("に同意してはじめる")
                .foregroundStyle(DS.ColorToken.textSecondary)
        }
        .font(DS.FontToken.caption)
        .buttonStyle(.plain)
        .foregroundStyle(DS.ColorToken.accentPressed)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(LegalDocumentConst.agreementID)
        .accessibilityLabel(LegalDocumentConst.agreementLead)
    }
}
