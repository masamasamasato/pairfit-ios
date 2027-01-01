import SwiftUI

private enum DataManagementEditor: Identifiable {
    case displayName
    case residence
    case gender
    case height

    var id: String {
        switch self {
        case .displayName: return "displayName"
        case .residence: return "residence"
        case .gender: return "gender"
        case .height: return "height"
        }
    }
}

struct DataManagementView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var editor: DataManagementEditor?
    @State private var showJourneyResetDialog = false
    @State private var showAccountDeleteExplain = false
    @State private var showAccountDeleteConfirm = false
    @State private var showAccountDeleteFailed = false
    @State private var showManualDistance = false
    @State private var manualDistanceText = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Space.lg) {
                    section(title: "基本情報") {
                        ProfileSettingsRow(
                            title: "ユーザー名",
                            valueText: model.snapshot.profile.managementDisplayName,
                            icon: "person.text.rectangle",
                            tint: DS.ColorToken.accent,
                            id: "row_data_display_name"
                        ) {
                            editor = .displayName
                        }
                        ProfileSettingsDivider()
                        ProfileSettingsRow(
                            title: "居住エリア",
                            valueText: model.snapshot.profile.residence.summaryText,
                            icon: "mappin.and.ellipse",
                            tint: DS.ColorToken.sage,
                            id: "row_data_residence"
                        ) {
                            editor = .residence
                        }
                        ProfileSettingsDivider()
                        ProfileSettingsRow(
                            title: "性別",
                            valueText: model.snapshot.profile.gender.title,
                            icon: "person",
                            tint: DS.ColorToken.slate,
                            id: "row_data_gender"
                        ) {
                            editor = .gender
                        }
                        ProfileSettingsDivider()
                        ProfileSettingsRow(
                            title: "身長",
                            valueText: String(format: "%.0f cm", model.snapshot.profile.heightCm),
                            icon: "ruler",
                            tint: DS.ColorToken.accent,
                            id: "row_profile_height"
                        ) {
                            editor = .height
                        }
                        ProfileSettingsDivider()
                        ImageColorPicker(
                            selected: model.snapshot.profile.imageColor
                        ) { color in
                            model.updateImageColor(color)
                        }
                    }

                    section(title: HealthDistanceConst.sectionTitle) {
                        ProfileSettingsRow(
                            title: HealthDistanceConst.healthRowTitle,
                            valueText: model.healthDistanceStatusTitle,
                            icon: "heart",
                            tint: DS.ColorToken.sage,
                            id: "row_data_health"
                        ) {
                            Task { await model.connectHealthDistance() }
                        }
                        ProfileSettingsDivider()
                        ProfileSettingsRow(
                            title: HealthDistanceConst.manualRowTitle,
                            valueText: HealthDistanceConst.manualHint,
                            icon: "figure.walk",
                            tint: DS.ColorToken.accent,
                            id: "row_data_manual_distance"
                        ) {
                            showManualDistance = true
                        }
                    }

                    section(title: "データリセット") {
                        ProfileSettingsRow(
                            title: "旅チャレンジの記録",
                            valueText: "リセット",
                            icon: "arrow.counterclockwise",
                            tint: Color(hex: 0xC2410C),
                            id: "button_journey_reset",
                            destructive: true
                        ) {
                            showJourneyResetDialog = true
                        }
                        ProfileSettingsDivider()
                        ProfileSettingsRow(
                            title: AccountDeleteConst.rowTitle,
                            valueText: "",
                            icon: "trash",
                            tint: Color(hex: 0xC2410C),
                            id: "button_account_delete",
                            destructive: true
                        ) {
                            guard !model.accountDeleteInFlight else { return }
                            model.accountDeleteStep = AccountDeleteModel.stepAfterTapDelete()
                            showAccountDeleteExplain = true
                        }
                    }
                }
                .padding(.horizontal, DS.Space.screen)
                .padding(.vertical, DS.Space.lg)
            }
            .disabled(model.accountDeleteInFlight)
            .dsScreenCanvas()
            .japaneseNavigationTitle("データ管理")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }
                        .disabled(model.accountDeleteInFlight)
                        .accessibilityIdentifier("button_data_management_close")
                }
            }
            .alert(HealthDistanceConst.manualRowTitle, isPresented: $showManualDistance) {
                TextField(HealthDistanceConst.unitKm, text: $manualDistanceText)
                    .keyboardType(.decimalPad)
                Button(HealthDistanceConst.saveTitle) {
                    let km = Double(manualDistanceText.replacingOccurrences(of: ",", with: ".")) ?? -1
                    Task { await model.saveManualWalkingDistance(km: km) }
                }
                Button(HealthDistanceConst.cancelTitle, role: .cancel) {}
            } message: {
                Text(HealthDistanceConst.manualHint)
            }
            .sheet(item: $editor) { item in }
                switch item {
                case .displayName:
                    DisplayNameEditSheet(initialName: model.snapshot.profile.displayName) { name in
                        model.updateDisplayName(name)
                    }
                case .residence:
                    ResidenceAreaMapPickerSheet(initialArea: model.snapshot.profile.residence) { area in
                        model.updateResidence(area)
                    }
                case .gender:
                    GenderEditSheet(initialGender: model.snapshot.profile.gender) { gender in
                        model.updateGender(gender)
                    }
                case .height:
                    HeightEditSheet(initialCm: model.snapshot.profile.heightCm) { cm in
                        model.updateHeight(cm)
                    }
                }
            }
            .alert("旅チャレンジの記録をリセット", isPresented: $showJourneyResetDialog) {
                Button("関東一周をリセット", role: .destructive) {
                    model.resetJourneyCourse(.kanto)
                }
                Button("日本一周をリセット", role: .destructive) {
                    model.resetJourneyCourse(.japan)
                }
                Button("世界一周をリセット", role: .destructive) {
                    model.resetJourneyCourse(.world)
                }
                Button("全コースをリセット", role: .destructive) {
                    model.resetAllJourneyCourses()
                }
                Button("キャンセル", role: .cancel) {}
            } message: {
                Text("個別のコースは距離だけ消えます。全コースをリセットすると、体重と散歩の記録も消えます。")
            }
            .alert(AccountDeleteConst.firstTitle, isPresented: $showAccountDeleteExplain) {
                Button(AccountDeleteConst.firstContinue) {
                    model.accountDeleteStep = AccountDeleteModel.stepAfterExplainContinue()
                    showAccountDeleteConfirm = true
                }
                Button(AccountDeleteConst.cancel, role: .cancel) {
                    model.accountDeleteStep = AccountDeleteModel.stepAfterCancel()
                }
            } message: {
                Text(AccountDeleteConst.firstMessage)
            }
            .alert(AccountDeleteConst.secondTitle, isPresented: $showAccountDeleteConfirm) {
                Button(AccountDeleteConst.secondConfirm, role: .destructive) {
                    Task {
                        await model.deleteAccount()
                        if model.accountDeleteStep == .failed {
                            showAccountDeleteFailed = true
                        } else if !model.snapshot.hasCompletedOnboarding {
                            dismiss()
                        }
                    }
                }
                Button(AccountDeleteConst.cancel, role: .cancel) {
                    model.accountDeleteStep = AccountDeleteModel.stepAfterCancel()
                }
            } message: {
                Text(AccountDeleteConst.secondMessage)
            }
            .alert(AccountDeleteConst.failedTitle, isPresented: $showAccountDeleteFailed) {
                Button(AccountDeleteConst.retry) {
                    model.accountDeleteStep = .confirm
                    Task {
                        await model.deleteAccount()
                        if model.accountDeleteStep == .failed {
                            showAccountDeleteFailed = true
                        } else if !model.snapshot.hasCompletedOnboarding {
                            dismiss()
                        }
                    }
                }
                Button(AccountDeleteConst.cancel, role: .cancel) {
                    model.accountDeleteStep = AccountDeleteModel.stepAfterCancel()
                }
            }
        }
        .accessibilityHidden(model.accountDeleteInFlight)
        .presentationDetents([.large])
        .presentationBackground(DS.ColorToken.canvas)
        .interactiveDismissDisabled(model.accountDeleteInFlight)
        .overlay {
            if model.accountDeleteInFlight {
                PairFitLoadingOverlay(message: AccountDeleteConst.deletingMessage)
            }
        }
        .statusToast()
        .accessibilityIdentifier("screen_data_management")
    }

    private func section<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.sm) {
            Text(title)
                .font(DS.FontToken.caption)
                .foregroundStyle(DS.ColorToken.textTertiary)
                .padding(.horizontal, DS.Space.xxs)
            ProfileSettingsGroup {
                content()
            }
        }
    }
}

struct ImageColorPicker: View {
    var selected: ImageColor
    var onSelect: (ImageColor) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.sm) {
            HStack(spacing: DS.Space.sm) {
                Image(systemName: "paintpalette")
                    .font(.japanese(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(selected.color)
                    .clipShape(DS.continuousRect(DS.Radius.sm))
                Text(ImageColorPresentation.heading)
                    .font(DS.FontToken.cardTitle)
                    .foregroundStyle(DS.ColorToken.textPrimary)
                Spacer()
                if let name = ImageColorPresentation.visibleName(for: selected) {
                    Text(name)
                        .font(DS.FontToken.cardTitle)
                        .foregroundStyle(DS.ColorToken.textSecondary)
                }
            }

            HStack(spacing: DS.Space.sm) {
                ForEach(ImageColor.allCases) { color in
                    Button {
                        onSelect(color)
                    } label: {
                        swatch(color)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("swatch_image_color_\(color.rawValue)")
                    .accessibilityLabel(ImageColorPresentation.voiceOverLabel(for: color))
                    .accessibilityAddTraits(
                        ImageColorPresentation.isSelected(color, selected: selected) ? .isSelected : []
                    )
                }
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, DS.Space.md)
        .padding(.vertical, DS.Space.sm)
        .accessibilityIdentifier("row_data_image_color")
    }

    private func swatch(_ color: ImageColor) -> some View {
        let isSelected = color == selected
        return ZStack {
            if isSelected {
                Circle()
                    .stroke(color.color, lineWidth: 2)
                    .frame(width: 40, height: 40)
                Circle()
                    .stroke(Color.white, lineWidth: 2)
                    .frame(width: 34, height: 34)
            }
            Circle()
                .fill(color.color)
                .frame(width: 28, height: 28)
            if isSelected {
                Image(systemName: "checkmark")
                    .font(.japanese(size: 11, weight: .bold))
                    .foregroundStyle(.white)
            }
        }
        .frame(width: 40, height: 40)
        .frame(maxWidth: .infinity)
    }
}

struct GenderEditSheet: View {
    let initialGender: Gender
    var onSave: (Gender) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var draft: GenderDraft

    init(initialGender: Gender, onSave: @escaping (Gender) -> Void) {
        self.initialGender = initialGender
        self.onSave = onSave
        _draft = State(initialValue: GenderDraft(original: initialGender))
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: DS.Space.lg) {
                Picker("性別", selection: $draft.value) {
                    ForEach(Gender.allCases) { gender in
                        Text(gender.title).tag(gender)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("picker_gender")
                .accessibilityValue(draft.value.title)

                Spacer()
            }
            .padding(.horizontal, DS.Space.screen)
            .padding(.vertical, DS.Space.lg)
            .dsScreenCanvas()
            .japaneseNavigationTitle("性別")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") {
                        draft.discard()
                        dismiss()
                    }
                    .accessibilityIdentifier("button_gender_cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        onSave(draft.value)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(!draft.hasChanges)
                    .accessibilityIdentifier("button_gender_save")
                }
            }
        }
        .presentationDetents([.medium])
        .presentationBackground(DS.ColorToken.canvas)
        .accessibilityIdentifier("sheet_gender_edit")
    }
}
