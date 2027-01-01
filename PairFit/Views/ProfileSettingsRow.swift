import SwiftUI

struct ProfileSettingsRow: View {
    let title: String
    let valueText: String
    let icon: String
    let tint: Color
    let id: String
    var destructive: Bool = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: DS.Space.sm) {
                Image(systemName: icon)
                    .font(.japanese(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(tint)
                    .clipShape(DS.continuousRect(DS.Radius.sm))
                Text(title)
                    .font(DS.FontToken.cardTitle)
                    .foregroundStyle(destructive ? Color(hex: 0xC2410C) : DS.ColorToken.textPrimary)
                Spacer()
                if !valueText.isEmpty {
                    Text(valueText)
                        .font(DS.FontToken.cardTitle)
                        .monospacedDigit()
                        .foregroundStyle(DS.ColorToken.textSecondary)
                        .lineLimit(1)
                }
                Image(systemName: "chevron.right")
                    .font(.japanese(size: 12, weight: .semibold))
                    .foregroundStyle(DS.ColorToken.textTertiary)
            }
            .padding(.horizontal, DS.Space.md)
            .padding(.vertical, DS.Space.sm)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}

struct ProfileSettingsDivider: View {
    var body: some View {
        Rectangle()
            .fill(DS.ColorToken.hairline)
            .frame(height: DS.Stroke.hairline)
            .padding(.leading, 56)
    }
}

struct ProfileSettingsGroup<Content: View>: View {
    var fill: Color = DS.ColorToken.surface
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            content
        }
        .background(fill)
        .clipShape(DS.continuousRect(DS.Radius.lg))
        .overlay(
            DS.continuousRect(DS.Radius.lg)
                .stroke(DS.ColorToken.hairlineBorder, lineWidth: DS.Stroke.card)
        )
    }
}
