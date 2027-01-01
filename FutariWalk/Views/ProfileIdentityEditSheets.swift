import SwiftUI

struct DisplayNameEditSheet: View {
    let initialName: String
    var onSave: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var draft: String
    @FocusState private var isFocused: Bool

    init(initialName: String, onSave: @escaping (String) -> Void) {
        self.initialName = initialName
        self.onSave = onSave
        _draft = State(initialValue: ProfileIdentity.normalizedDisplayName(initialName))
    }

    private var trimmedDraft: String {
        ProfileIdentity.normalizedDisplayName(draft)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: DS.Space.lg) {
                TextField("ユーザー名", text: $draft)
                    .font(DS.FontToken.sectionTitle)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(.horizontal, DS.Space.md)
                    .padding(.vertical, DS.Space.sm)
                    .background(DS.ColorToken.groupedFill)
                    .clipShape(DS.continuousRect(DS.Radius.md))
                    .overlay(
                        DS.continuousRect(DS.Radius.md)
                            .stroke(DS.ColorToken.border, lineWidth: DS.Stroke.hairline)
                    )
                    .focused($isFocused)
                    .accessibilityIdentifier("field_display_name")

                Spacer()
            }
            .padding(.horizontal, DS.Space.screen)
            .padding(.vertical, DS.Space.lg)
            .dsScreenCanvas()
            .japaneseNavigationTitle("ユーザー名")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                        .accessibilityIdentifier("button_display_name_cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        onSave(trimmedDraft)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(trimmedDraft == ProfileIdentity.normalizedDisplayName(initialName))
                    .accessibilityIdentifier("button_display_name_save")
                }
            }
            .onAppear { isFocused = true }
        }
        .presentationDetents([.medium])
        .presentationBackground(DS.ColorToken.canvas)
        .accessibilityIdentifier("sheet_display_name_edit")
    }
}

