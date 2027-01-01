import SwiftUI

struct WelcomeView: View {
    var onStart: () -> Void
    var onInvite: () -> Void

    private let welcomeStage = AvatarStage.stage7

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: DS.Space.lg)

            welcomeAvatars
                .padding(.horizontal, DS.Space.screen)

            VStack(spacing: DS.Space.xs) {
                Text(AppIdentity.displayName)
                    .font(.japanese(size: 32, weight: .bold))
                    .foregroundStyle(DS.ColorToken.textPrimary)
                    .tracking(-0.5)
                Text("二人で続けて、二人で変わる。")
                    .font(DS.FontToken.body)
                    .foregroundStyle(DS.ColorToken.textSecondary)
            }
            .padding(.top, DS.Space.lg)

            Spacer(minLength: DS.Space.lg)

            VStack(spacing: DS.Space.sm) {
                Button(action: onStart) {
                    Text("はじめる")
                        .font(DS.FontToken.sectionTitle)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(DS.ColorToken.imageTerracotta)
                        .clipShape(DS.continuousRect(DS.Radius.md))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("button_welcome_start")

                Button(action: onInvite) {
                    Text("招待コードで連携")
                        .font(DS.FontToken.sectionTitle)
                        .foregroundStyle(DS.ColorToken.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(DS.ColorToken.canvas)
                        .clipShape(DS.continuousRect(DS.Radius.md))
                        .overlay(
                            DS.continuousRect(DS.Radius.md)
                                .stroke(DS.ColorToken.hairlineBorder, lineWidth: DS.Stroke.card)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("button_welcome_invite")
            }
            .padding(.horizontal, DS.Space.screen)
            .padding(.bottom, DS.Space.xl)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DS.ColorToken.canvas.ignoresSafeArea())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen_welcome")
    }

    private var welcomeAvatars: some View {
        GeometryReader { geo in
            let side = min((geo.size.width - HomePairLayout.pairSpacing) / 2, 210)
            HStack(alignment: .bottom, spacing: HomePairLayout.pairSpacing) {
                welcomeAvatar(gender: .female, side: side, id: "welcome_avatar_female")
                welcomeAvatar(gender: .male, side: side, id: "welcome_avatar_male")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
        .frame(height: 320)
        .accessibilityIdentifier("welcome_pair_avatars")
    }

    private func welcomeAvatar(gender: Gender, side: CGFloat, id: String) -> some View {
        let canvas = HomePairLayout.figureCanvasSide(columnWidth: side)
        let visibleHeight = HomePairLayout.figureVisibleHeight(columnWidth: side)
        return AvatarStillView(
            gender: gender,
            stage: welcomeStage,
            fadeBackground: DS.ColorToken.canvas
        )
            .frame(width: canvas, height: canvas)
            .offset(y: -canvas * HomePairLayout.figureTopCropRatio)
            .frame(width: side, height: visibleHeight, alignment: .top)
            .clipped()
            .accessibilityIdentifier(id)
    }
}

struct InviteCodeSheet: View {
    var initialCode: String = ""
    var onContinue: () -> Void

    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var code = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: DS.Space.lg) {
                TextField("招待コード", text: $code)
                    .font(DS.FontToken.sectionTitle)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .padding(.horizontal, DS.Space.md)
                    .padding(.vertical, DS.Space.sm)
                    .background(DS.ColorToken.groupedFill)
                    .clipShape(DS.continuousRect(DS.Radius.md))
                    .focused($isFocused)
                    .accessibilityIdentifier("field_invite_code")

                Button {
                    Task {
                        let joined = await model.joinPair(code: code)
                        guard joined else { return }
                        onContinue()
                        dismiss()
                    }
                } label: {
                    Text("続ける")
                        .font(DS.FontToken.sectionTitle)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(DS.ColorToken.imageTerracotta)
                        .clipShape(DS.continuousRect(DS.Radius.md))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("button_invite_continue")

                Spacer()
            }
            .padding(.horizontal, DS.Space.screen)
            .padding(.vertical, DS.Space.lg)
            .dsScreenCanvas()
            .japaneseNavigationTitle("招待コード")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }
                        .accessibilityIdentifier("button_invite_close")
                }
            }
            .onAppear {
                applyInitialCode(initialCode)
                isFocused = true
            }
            .onChange(of: initialCode) { _, newValue in
                applyInitialCode(newValue)
            }
            .onChange(of: model.pendingInviteCode) { _, newValue in
                applyInitialCode(newValue ?? "")
            }
        }
        .presentationDetents([.medium])
        .presentationBackground(DS.ColorToken.canvas)
        .statusToast()
        .accessibilityIdentifier("sheet_invite_code")
    }

    private func applyInitialCode(_ raw: String) {
        guard let valid = InviteCode.validated(raw) else { return }
        code = valid
    }
}
