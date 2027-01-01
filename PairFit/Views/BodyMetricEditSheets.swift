import SwiftUI

struct HeightEditSheet: View {
    let initialCm: Double
    var onSave: (Double) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var draft: BodyMetricDraft

    init(initialCm: Double, onSave: @escaping (Double) -> Void) {
        self.initialCm = initialCm
        self.onSave = onSave
        _draft = State(initialValue: BodyMetricDraft(original: BodyMetrics.clampedHeight(initialCm)))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: DS.Space.lg) {
                DSKPIValue(
                    value: String(format: "%.0f", draft.value),
                    unit: "cm",
                    font: DS.FontToken.displayHero,
                    tint: DS.ColorToken.accent
                )
                .accessibilityIdentifier("label_height_draft")

                Slider(
                    value: Binding(
                        get: { draft.value },
                        set: { draft.value = BodyMetrics.clampedHeight($0) }
                    ),
                    in: BodyMetrics.heightRange,
                    step: BodyMetrics.heightStep
                )
                .tint(DS.ColorToken.accent)
                .accessibilityIdentifier("slider_height_edit")

                HStack {
                    Text("140 cm")
                    Spacer()
                    Text("200 cm")
                }
                .font(DS.FontToken.caption)
                .foregroundStyle(DS.ColorToken.textTertiary)

                Spacer()
            }
            .padding(.horizontal, DS.Space.screen)
            .padding(.vertical, DS.Space.lg)
            .dsScreenCanvas()
            .japaneseNavigationTitle("身長")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") {
                        draft.discard()
                        dismiss()
                    }
                    .accessibilityIdentifier("button_height_cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        onSave(BodyMetrics.clampedHeight(draft.value))
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .accessibilityIdentifier("button_height_save")
                }
            }
        }
        .presentationDetents([.medium])
        .presentationBackground(DS.ColorToken.canvas)
        .accessibilityIdentifier("sheet_height_edit")
    }
}

struct WeightRecordSheet: View {
    let title: String
    let saveTitle: String
    let initialKg: Double
    var onSave: (Double) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var draft: BodyMetricDraft

    init(
        title: String = "体重を記録",
        saveTitle: String = "保存",
        initialKg: Double,
        onSave: @escaping (Double) -> Void
    ) {
        self.title = title
        self.saveTitle = saveTitle
        self.initialKg = initialKg
        self.onSave = onSave
        _draft = State(initialValue: BodyMetricDraft(original: BodyMetrics.clampedWeight(initialKg)))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: DS.Space.lg) {
                DSKPIValue(
                    value: String(format: "%.1f", draft.value),
                    unit: "kg",
                    font: DS.FontToken.displayHero,
                    tint: DS.ColorToken.accent
                )
                .accessibilityIdentifier("label_weight_draft")

                HStack(spacing: DS.Space.md) {
                    Button {
                        draft.value = BodyMetrics.clampedWeight(draft.value - BodyMetrics.weightStep)
                    } label: {
                        Image(systemName: "minus")
                            .font(.japanese(size: 18, weight: .semibold))
                            .foregroundStyle(DS.ColorToken.textPrimary)
                            .frame(width: 56, height: 56)
                            .background(DS.ColorToken.accentTint)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("button_weight_minus")
                    .accessibilityLabel("− 0.1 kg")

                    Text("0.1 kg")
                        .font(DS.FontToken.caption)
                        .foregroundStyle(DS.ColorToken.textTertiary)

                    Button {
                        draft.value = BodyMetrics.clampedWeight(draft.value + BodyMetrics.weightStep)
                    } label: {
                        Image(systemName: "plus")
                            .font(.japanese(size: 18, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 56, height: 56)
                            .background(DS.ColorToken.accent)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("button_weight_plus")
                    .accessibilityLabel("＋ 0.1 kg")
                }

                Spacer()
            }
            .padding(.horizontal, DS.Space.screen)
            .padding(.vertical, DS.Space.lg)
            .dsScreenCanvas()
            .japaneseNavigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") {
                        draft.discard()
                        dismiss()
                    }
                    .accessibilityIdentifier("button_weight_cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(saveTitle) {
                        onSave(BodyMetrics.clampedWeight(draft.value))
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .accessibilityIdentifier("button_weight_save")
                }
            }
        }
        .presentationDetents([.medium])
        .presentationBackground(DS.ColorToken.canvas)
        .accessibilityIdentifier("sheet_weight_edit")
    }
}

struct TargetWeightEditSheet: View {
    let initialKg: Double
    var onSave: (Double) -> Void

    var body: some View {
        WeightRecordSheet(
            title: "目標体重",
            saveTitle: "保存",
            initialKg: initialKg,
            onSave: onSave
        )
        .accessibilityIdentifier("sheet_target_weight_edit")
    }
}
