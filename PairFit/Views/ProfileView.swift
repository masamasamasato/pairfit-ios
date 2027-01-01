import SwiftUI

private enum ProfileEditor: Identifiable {
    case weight
    case targetWeight
    case partner

    var id: String {
        switch self {
        case .weight: return "weight"
        case .targetWeight: return "targetWeight"
        case .partner: return "partner"
        }
    }
}

struct ProfileView: View {
    @EnvironmentObject private var model: AppModel
    @State private var editor: ProfileEditor?
    @State private var showDataManagement = false
    @State private var showNotificationSettings = false
    @State private var legalDocument: LegalDocumentKind?
    @State private var sheetDetent: ProfileSheetDetent = .peek
    @State private var dragTranslation: CGFloat = 0

    private var avatarStage: AvatarStage {
        AvatarStage.currentBodyStage(bmi: model.snapshot.profile.bmi)
    }

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                let peekHeight = ProfileSheetLayout.peekHeight(
                    showingIdentity: model.snapshot.profile.hasProfileIdentity
                )
                let expandedHeight = ProfileSheetLayout.expandedHeight(availableHeight: geo.size.height)
                let sheetHeight = ProfileSheetLayout.liveHeight(
                    detent: sheetDetent,
                    dragTranslation: dragTranslation,
                    peekHeight: peekHeight,
                    expandedHeight: expandedHeight
                )
                let progress = ProfileSheetLayout.progress(
                    height: sheetHeight,
                    peekHeight: peekHeight,
                    expandedHeight: expandedHeight
                )
                let avatarSide = ProfileSheetLayout.avatarSide(
                    screenHeight: geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom,
                    stageWidth: geo.size.width,
                    stageHeight: geo.size.height,
                    peekHeight: peekHeight
                )

                ZStack(alignment: .bottom) {
                    DS.ColorToken.avatarSurface
                        .ignoresSafeArea()

                    avatarStageView(side: avatarSide, stageWidth: geo.size.width, progress: progress)
                        .padding(.bottom, peekHeight)

                    if progress > 0.01 {
                        Color.black.opacity(0.16 * progress)
                            .ignoresSafeArea()
                            .onTapGesture {
                                collapseSheet()
                            }
                            .accessibilityIdentifier("profile_sheet_dimmer")
                    }

                    bottomSheet(height: sheetHeight, expandedHeight: expandedHeight)
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .clipped()
            }
            .japaneseNavigationTitle("プロフィール")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(DS.ColorToken.avatarSurface, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .onChange(of: model.shouldOpenPartnerLink, initial: true) { _, shouldOpen in
                openPartnerLinkIfNeeded(shouldOpen)
            }
            .onChange(of: editor) { _, newValue in
                guard newValue == nil else { return }
                openPartnerLinkIfNeeded(model.shouldOpenPartnerLink)
            }
            .sheet(item: $editor) { item in
                switch item {
                case .weight:
                    WeightRecordSheet(initialKg: model.snapshot.profile.weightKg) { kg in
                        model.recordWeight(kg)
                    }
                case .targetWeight:
                    TargetWeightEditSheet(initialKg: model.snapshot.profile.targetWeightKg) { kg in
                        model.updateTargetWeight(kg)
                    }
                case .partner:
                    PartnerLinkSheet()
                }
            }
            .sheet(isPresented: $showDataManagement, onDismiss: {
                openPartnerLinkIfNeeded(model.shouldOpenPartnerLink)
            }) {
                DataManagementView()
            }
            .sheet(isPresented: $showNotificationSettings, onDismiss: {
                openPartnerLinkIfNeeded(model.shouldOpenPartnerLink)
            }) {
                NotificationSettingsView()
            }
            .sheet(item: $legalDocument, onDismiss: {
                openPartnerLinkIfNeeded(model.shouldOpenPartnerLink)
            }) { kind in
                LegalDocumentView(kind: kind) {
                    legalDocument = nil
                }
            }
        }
        .task {
            await model.refreshRemote()
        }
        .accessibilityIdentifier("screen_profile")
    }

    private func openPartnerLinkIfNeeded(_ shouldOpen: Bool) {
        guard shouldOpen else { return }
        if editor != nil, editor != .partner { return }
        if showDataManagement { return }
        if showNotificationSettings { return }
        if legalDocument != nil { return }
        editor = .partner
        model.shouldOpenPartnerLink = false
    }

    private func avatarStageView(side: CGFloat, stageWidth: CGFloat, progress: CGFloat) -> some View {
        AvatarStillView(
            gender: model.snapshot.profile.gender,
            stage: avatarStage,
            fadeBackground: DS.ColorToken.avatarSurface
        )
            .frame(width: side, height: side)
            .frame(width: stageWidth, height: side)
            .clipped()
            .scaleEffect(1 - (0.04 * progress))
            .frame(width: stageWidth)
            .frame(maxHeight: .infinity)
            .accessibilityIdentifier("avatar_view")
    }

    private func bottomSheet(height: CGFloat, expandedHeight: CGFloat) -> some View {
        VStack(spacing: 0) {
            sheetHandle
            peekSummary
                .padding(.bottom, DS.Space.sm)

            if sheetDetent == .expanded || dragTranslation < -ProfileSheetLayout.handleTapSlop {
                ScrollView {
                    settingsGroup
                        .padding(.horizontal, DS.Space.screen)
                        .padding(.bottom, DS.Space.lg)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height, alignment: .top)
        .clipped()
        .background(DS.ColorToken.surface)
        .clipShape(
            UnevenRoundedRectangle(
                topLeadingRadius: 24,
                bottomLeadingRadius: 0,
                bottomTrailingRadius: 0,
                topTrailingRadius: 24,
                style: .continuous
            )
        )
        .overlay(alignment: .top) {
            UnevenRoundedRectangle(
                topLeadingRadius: 24,
                bottomLeadingRadius: 0,
                bottomTrailingRadius: 0,
                topTrailingRadius: 24,
                style: .continuous
            )
            .stroke(DS.ColorToken.border, lineWidth: DS.Stroke.hairline)
        }
        .shadow(
            color: Color(hex: 0x141416).opacity(0.08),
            radius: 16,
            y: -2
        )
        .accessibilityIdentifier("profile_sheet")
    }

    private var sheetHandle: some View {
        VStack(spacing: DS.Space.xs) {
            Capsule()
                .fill(DS.ColorToken.hairline)
                .frame(width: 36, height: 4)
                .padding(.top, DS.Space.sm)
            Color.clear.frame(height: DS.Space.xxs)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .onTapGesture {
            toggleSheet()
        }
        .gesture(sheetDrag)
        .accessibilityIdentifier("profile_sheet_handle")
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(sheetDetent == .peek ? "設定を開く" : "設定を閉じる")
    }

    private var peekSummary: some View {
        VStack(spacing: DS.Space.xs) {
            if let identity = model.snapshot.profile.identitySummary {
                Text(identity)
                    .font(DS.FontToken.caption)
                    .foregroundStyle(DS.ColorToken.textTertiary)
                    .lineLimit(1)
                    .accessibilityIdentifier("label_profile_identity")
            }
            HStack(spacing: DS.Space.xs) {
                metricPill(title: "BMI", value: String(format: "%.1f", model.snapshot.profile.bmi), id: "label_bmi")
                metricPill(title: "体型", value: "Stage \(avatarStage.rawValue)", id: "label_stage")
            }
        }
        .padding(.horizontal, DS.Space.screen)
        .contentShape(Rectangle())
        .onTapGesture {
            if sheetDetent == .peek {
                expandSheet()
            }
        }
        .gesture(sheetDrag)
    }

    private func metricPill(title: String, value: String, id: String) -> some View {
        HStack(spacing: DS.Space.xxs) {
            Text(title)
                .font(DS.FontToken.caption)
                .foregroundStyle(DS.ColorToken.textTertiary)
            Text(value)
                .font(DS.FontToken.cardTitle)
                .monospacedDigit()
                .foregroundStyle(DS.ColorToken.textPrimary)
                .accessibilityIdentifier(id)
        }
        .padding(.horizontal, DS.Space.sm)
        .padding(.vertical, DS.Space.xs)
        .background(DS.ColorToken.groupedFill)
        .clipShape(Capsule())
    }

    private var settingsGroup: some View {
        VStack(spacing: 0) {
        ProfileSettingsGroup(fill: DS.ColorToken.surface) {
            ProfileSettingsRow(
                title: ProfileSheetItem.weight.title,
                valueText: PrivacySharing.formatKg(model.snapshot.profile.weightKg),
                icon: "scalemass",
                tint: DS.ColorToken.sage,
                id: "row_profile_weight"
            ) {
                editor = .weight
            }
            ProfileSettingsDivider()
            ProfileSettingsRow(
                title: ProfileSheetItem.targetWeight.title,
                valueText: PrivacySharing.formatKg(model.snapshot.profile.targetWeightKg),
                icon: "flag",
                tint: DS.ColorToken.accent,
                id: "row_profile_target_weight"
            ) {
                editor = .targetWeight
            }
            ProfileSettingsDivider()
            ProfileSettingsRow(
                title: ProfileSheetItem.partner.title,
                valueText: model.snapshot.profile.resolvedPartnerName,
                icon: "person.2",
                tint: DS.ColorToken.slate,
                id: "row_profile_partner"
            ) {
                editor = .partner
            }
            ProfileSettingsDivider()
            ProfileSettingsRow(
                title: NotificationConst.rowTitle,
                valueText: model.notificationSettings.summary,
                icon: "bell",
                tint: DS.ColorToken.slate,
                id: "row_profile_notification"
            ) {
                showNotificationSettings = true
            }
            ProfileSettingsDivider()
            ProfileSettingsRow(
                title: ProfileSheetItem.dataManagement.title,
                valueText: ProfileMenu.dataManagementSummary,
                icon: "slider.horizontal.3",
                tint: DS.ColorToken.slate,
                id: "row_profile_data_management"
            ) {
                showDataManagement = true
            }
        }

        ProfileSettingsGroup(fill: DS.ColorToken.surface) {
            ForEach(Array(ProfileLegalMenu.items.enumerated()), id: \.element.id) { index, item in
                if index > 0 {
                    ProfileSettingsDivider()
                }
                ProfileSettingsRow(
                    title: item.title,
                    valueText: "",
                    icon: item.icon,
                    tint: DS.ColorToken.slate,
                    id: item.rowID
                ) {
                    legalDocument = item
                }
            }
        }
        .padding(.top, DS.Space.md)
        }
    }

    private var sheetDrag: some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { value in
                dragTranslation = value.translation.height
            }
            .onEnded { value in
                let next = ProfileSheetLayout.snap(
                    from: sheetDetent,
                    translation: value.translation.height,
                    predictedTranslation: value.predictedEndTranslation.height
                )
                withAnimation(DS.Motion.spring) {
                    sheetDetent = next
                    dragTranslation = 0
                }
            }
    }

    private func toggleSheet() {
        withAnimation(DS.Motion.spring) {
            sheetDetent = ProfileSheetLayout.toggled(sheetDetent)
            dragTranslation = 0
        }
    }

    private func expandSheet() {
        withAnimation(DS.Motion.spring) {
            sheetDetent = .expanded
            dragTranslation = 0
        }
    }

    private func collapseSheet() {
        withAnimation(DS.Motion.spring) {
            sheetDetent = .peek
            dragTranslation = 0
        }
    }
}
