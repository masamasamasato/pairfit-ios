import SwiftUI
import UIKit

struct PartnerLinkSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var joinCode = ""
    @State private var showInviteIssue = false

    private var isPaired: Bool {
        model.isPaired
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: DS.Space.lg) {
                partnerHeader

                if PartnerLinkPresentation.showsInvite(isPaired: isPaired) {
                    Button(InviteConst.inviteTitle) {
                        showInviteIssue = true
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityIdentifier("button_partner_invite")
                }

                if PartnerLinkPresentation.showsJoinField(isPaired: isPaired) {
                    joinFields
                }

                if PartnerLinkPresentation.showsUnlink(isPaired: isPaired) {
                    Button("連携を解除") {
                        model.unlinkPair()
                        dismiss()
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityIdentifier("button_partner_unlink")
                }

                Spacer()
            }
            .padding(.horizontal, DS.Space.screen)
            .padding(.vertical, DS.Space.lg)
            .dsScreenCanvas()
            .japaneseNavigationTitle(InviteConst.partnerTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
            .navigationDestination(isPresented: $showInviteIssue) {
                InviteIssueView()
            }
            .onAppear {
                fillPendingCode()
            }
            .onChange(of: model.pendingInviteCode) { _, _ in
                fillPendingCode()
            }
            .onChange(of: model.invitePairStatusConfirmed) { _, _ in
                fillPendingCode()
            }
            .task {
                await model.refreshPairStatus()
            }
        }
        .presentationDetents([.large])
        .presentationBackground(DS.ColorToken.canvas)
        .statusToast()
        .onDisappear {
            model.clearPendingInviteCode()
        }
        .accessibilityIdentifier("sheet_partner_link")
    }

    private var partnerHeader: some View {
        HStack {
            Text(isPaired ? model.snapshot.profile.resolvedPartnerName : InviteConst.unpairedLabel)
                .font(DS.FontToken.sectionTitle)
                .foregroundStyle(DS.ColorToken.textPrimary)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer()
        }
        .accessibilityIdentifier("label_partner_link_status")
    }

    private var joinFields: some View {
        VStack(alignment: .leading, spacing: DS.Space.md) {
            TextField(InviteConst.codePlaceholder, text: $joinCode)
                .font(DS.FontToken.sectionTitle)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .padding(.horizontal, DS.Space.md)
                .padding(.vertical, DS.Space.sm)
                .background(DS.ColorToken.groupedFill)
                .clipShape(DS.continuousRect(DS.Radius.md))
                .accessibilityIdentifier("field_partner_invite_code")

            Button {
                Task {
                    guard canSubmitJoin else { return }
                    let joined = await model.joinPair(code: joinCode)
                    guard joined else { return }
                    model.pendingInviteCode = nil
                    dismiss()
                }
            } label: {
                Text(InviteConst.joinTitle)
                    .font(DS.FontToken.sectionTitle)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: InviteConst.actionHeight)
                    .background(DS.ColorToken.imageTerracotta)
                    .clipShape(DS.continuousRect(DS.Radius.md))
            }
            .buttonStyle(.plain)
            .disabled(!canSubmitJoin)
            .accessibilityIdentifier("button_partner_invite_continue")
        }
    }

    private var canSubmitJoin: Bool {
        guard model.pendingInviteCode != nil else { return true }
        return InvitePairStatusPresentation.canFillPendingInvite(
            inviteCheckConfirmed: model.invitePairStatusConfirmed,
            skipsApi: model.skipsApi
        )
    }

    private func fillPendingCode() {
        guard InvitePairStatusPresentation.canFillPendingInvite(
            inviteCheckConfirmed: model.invitePairStatusConfirmed,
            skipsApi: model.skipsApi
        ) else { return }
        guard let code = model.pendingInviteCode else { return }
        showInviteIssue = false
        joinCode = code
    }
}

struct InviteIssueView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.lg) {
            if let code = model.inviteCode {
                Text(code)
                    .font(.japanese(size: InviteConst.codeFontSize, weight: .bold))
                    .foregroundStyle(DS.ColorToken.textPrimary)
                    .monospaced()
                    .accessibilityIdentifier("label_invite_code")

                if let expiresAt = model.inviteExpiresAt {
                    Text(InviteCode.expiryCaption(expiresAt: expiresAt))
                        .font(DS.FontToken.caption)
                        .foregroundStyle(DS.ColorToken.textTertiary)
                        .accessibilityIdentifier("label_invite_expiry")
                }

                if let shareText = InviteCode.shareText(
                    inviterName: model.snapshot.profile.displayName,
                    code: code
                ) {
                    ShareLink(item: shareText) {
                        Text(InviteConst.sendTitle)
                            .font(DS.FontToken.sectionTitle)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: InviteConst.actionHeight)
                            .background(DS.ColorToken.imageTerracotta)
                            .clipShape(DS.continuousRect(DS.Radius.md))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("button_invite_send")
                }

                Button(InviteConst.copyTitle) {
                    UIPasteboard.general.string = code
                    model.statusMessage = InviteConst.copiedToast
                }
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier("button_invite_copy")
            } else if model.inviteIssueFailed {
                Text(InviteConst.issueFailedToast)
                    .font(DS.FontToken.body)
                    .foregroundStyle(DS.ColorToken.textPrimary)
                Button(InviteConst.issueRetryTitle) {
                    Task { await model.issueInvite() }
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("button_invite_reissue")
            } else {
                PairFitLoadingView(size: .medium)
                    .accessibilityIdentifier("progress_invite_issue")
            }

            Spacer()
        }
        .padding(.horizontal, DS.Space.screen)
        .padding(.vertical, DS.Space.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .dsScreenCanvas()
        .japaneseNavigationTitle(InviteConst.inviteTitle)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await model.issueInvite()
        }
        .accessibilityIdentifier("screen_invite_issue")
    }
}
