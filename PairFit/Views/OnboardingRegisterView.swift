import SwiftUI

struct OnboardingRegisterView: View {
    var onBack: () -> Void

    @EnvironmentObject private var model: AppModel
    @State private var draft = OnboardingDraft.initial
    @State private var showResidencePicker = false
    @State private var legalDocument: LegalDocumentKind?
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case name
        case height
        case weight
        case target
    }

    var body: some View {
        VStack(spacing: 0) {
            header

            ScrollView {
                VStack(alignment: .leading, spacing: DS.Space.md) {
                    formCard
                }
                .padding(.horizontal, DS.Space.screen)
                .padding(.top, DS.Space.md)
                .padding(.bottom, DS.Space.lg)
            }
            .scrollDismissesKeyboard(.interactively)

            VStack(spacing: DS.Space.sm) {
                OnboardingAgreementLinks { kind in
                    legalDocument = kind
                }
                registerButton
            }
            .padding(.horizontal, DS.Space.screen)
            .padding(.bottom, DS.Space.lg)
        }
        .background(DS.ColorToken.canvas.ignoresSafeArea())
        .sheet(isPresented: $showResidencePicker) {
            ResidenceAreaMapPickerSheet(initialArea: draft.residence) { area in
                draft.residence = area.normalized()
            }
        }
        .sheet(item: $legalDocument) { kind in
            LegalDocumentView(kind: kind) {
                legalDocument = nil
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen_onboarding_register")
    }

    private var header: some View {
        HStack(spacing: DS.Space.xs) {
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.japanese(size: 17, weight: .semibold))
                    .foregroundStyle(DS.ColorToken.textPrimary)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("button_onboarding_back")
            .accessibilityLabel("戻る")

            Spacer()

            Text("プロフィール登録")
                .font(DS.FontToken.sectionTitle)
                .foregroundStyle(DS.ColorToken.textPrimary)

            Spacer()

            Color.clear
                .frame(width: 44, height: 44)
        }
        .padding(.horizontal, DS.Space.xs)
    }

    private var formCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            fieldBlock(title: "ユーザー名") {
                TextField("", text: $draft.displayName)
                    .font(DS.FontToken.body)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focusedField, equals: .name)
                    .accessibilityIdentifier("field_onboarding_name")
                    .accessibilityLabel("ユーザー名")
            }

            divider

            fieldBlock(title: "性別") {
                Picker("性別", selection: genderBinding) {
                    ForEach(Gender.allCases) { gender in
                        Text(gender.title).tag(gender)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("picker_onboarding_gender")
                .accessibilityValue(draft.gender.title)
            }

            divider

            VStack(alignment: .leading, spacing: DS.Space.sm) {
                HStack {
                    Text(ImageColorPresentation.heading)
                        .font(DS.FontToken.caption)
                        .foregroundStyle(DS.ColorToken.textTertiary)
                    Spacer()
                    if let name = ImageColorPresentation.visibleName(for: draft.imageColor) {
                        Text(name)
                            .font(DS.FontToken.caption)
                            .foregroundStyle(DS.ColorToken.textSecondary)
                    }
                }
                HStack(spacing: DS.Space.sm) {
                    ForEach(ImageColor.allCases) { color in
                        Button {
                            draft.selectImageColor(color)
                        } label: {
                            onboardingSwatch(color)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("swatch_onboarding_color_\(color.rawValue)")
                        .accessibilityLabel(ImageColorPresentation.voiceOverLabel(for: color))
                        .accessibilityAddTraits(
                            ImageColorPresentation.isSelected(color, selected: draft.imageColor) ? .isSelected : []
                        )
                    }
                }
            }
            .padding(.horizontal, DS.Space.md)
            .padding(.vertical, DS.Space.md)

            divider

            HStack(alignment: .top, spacing: DS.Space.sm) {
                metricField(
                    title: "身長",
                    unit: "cm",
                    text: $draft.heightText,
                    field: .height,
                    id: "field_onboarding_height"
                )
                metricField(
                    title: "現在の体重",
                    unit: "kg",
                    text: $draft.weightText,
                    field: .weight,
                    id: "field_onboarding_weight"
                )
                metricField(
                    title: "目標体重",
                    unit: "kg",
                    text: $draft.targetWeightText,
                    field: .target,
                    id: "field_onboarding_target"
                )
            }
            .padding(.horizontal, DS.Space.md)
            .padding(.vertical, DS.Space.md)

            divider

            Button {
                focusedField = nil
                showResidencePicker = true
            } label: {
                HStack {
                    Text("居住エリア")
                        .font(DS.FontToken.body)
                        .foregroundStyle(DS.ColorToken.textPrimary)
                    Spacer()
                    Text(draft.residence.summaryText)
                        .font(DS.FontToken.body)
                        .foregroundStyle(DS.ColorToken.textSecondary)
                    Image(systemName: "chevron.right")
                        .font(.japanese(size: 12, weight: .semibold))
                        .foregroundStyle(DS.ColorToken.textTertiary)
                }
                .padding(.horizontal, DS.Space.md)
                .padding(.vertical, DS.Space.md)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("row_onboarding_residence")
        }
        .dsHairlineCard(radius: DS.Radius.lg)
    }

    private var registerButton: some View {
        Button {
            guard let input = draft.resolvedInput else { return }
            focusedField = nil
            model.completeOnboarding(input)
        } label: {
            Text("登録してはじめる")
                .font(DS.FontToken.sectionTitle)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(draft.imageColor.color.opacity(draft.canSubmit ? 1 : 0.38))
                .clipShape(DS.continuousRect(DS.Radius.md))
        }
        .buttonStyle(.plain)
        .disabled(!draft.canSubmit)
        .accessibilityIdentifier("button_onboarding_register")
    }

    private var genderBinding: Binding<Gender> {
        Binding(
            get: { draft.gender },
            set: { draft.applyGender($0) }
        )
    }

    private var divider: some View {
        Rectangle()
            .fill(DS.ColorToken.separator)
            .frame(height: 1)
            .padding(.leading, DS.Space.md)
    }

    private func fieldBlock<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.xs) {
            Text(title)
                .font(DS.FontToken.caption)
                .foregroundStyle(DS.ColorToken.textTertiary)
            content()
        }
        .padding(.horizontal, DS.Space.md)
        .padding(.vertical, DS.Space.md)
    }

    private func metricField(
        title: String,
        unit: String,
        text: Binding<String>,
        field: Field,
        id: String
    ) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.xs) {
            Text(title)
                .font(DS.FontToken.caption)
                .foregroundStyle(DS.ColorToken.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                TextField("", text: text)
                    .font(DS.FontToken.sectionTitle)
                    .keyboardType(.decimalPad)
                    .focused($focusedField, equals: field)
                    .accessibilityIdentifier(id)
                    .accessibilityLabel(title)
                Text(unit)
                    .font(DS.FontToken.caption)
                    .foregroundStyle(DS.ColorToken.textTertiary)
            }
            .padding(.horizontal, DS.Space.sm)
            .padding(.vertical, DS.Space.sm)
            .background(DS.ColorToken.groupedFill)
            .clipShape(DS.continuousRect(DS.Radius.sm))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func onboardingSwatch(_ color: ImageColor) -> some View {
        let isSelected = color == draft.imageColor
        return ZStack {
            if isSelected {
                Circle()
                    .stroke(color.color, lineWidth: 2)
                    .frame(width: 36, height: 36)
                Circle()
                    .stroke(Color.white, lineWidth: 2)
                    .frame(width: 30, height: 30)
            }
            Circle()
                .fill(color.color)
                .frame(width: 24, height: 24)
        }
        .frame(width: 36, height: 36)
        .frame(maxWidth: .infinity)
    }
}
