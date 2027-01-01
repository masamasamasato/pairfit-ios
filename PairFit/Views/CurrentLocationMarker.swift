import SwiftUI

struct CurrentLocationMarker: View {
    @State private var pulsing = false

    var body: some View {
        ZStack {
            Circle()
                .fill(Color(hex: 0x0A84FF).opacity(pulsing ? 0.08 : 0.24))
                .frame(width: pulsing ? 46 : 28, height: pulsing ? 46 : 28)
            Circle()
                .fill(Color.white)
                .frame(width: 22, height: 22)
                .shadow(color: Color(hex: 0x141416).opacity(0.18), radius: 3, y: 1)
            Circle()
                .fill(Color(hex: 0x0A84FF))
                .frame(width: 14, height: 14)
        }
        .frame(width: 48, height: 48)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                pulsing = true
            }
        }
        .accessibilityLabel("現在地")
        .accessibilityIdentifier("marker_current_location")
    }
}

struct RecenterLocationButton: View {
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "location.fill")
                .font(.japanese(size: 15, weight: .semibold))
                .foregroundStyle(DS.ColorToken.textPrimary)
                .frame(width: 40, height: 40)
                .background(Color.white)
                .clipShape(Circle())
                .shadow(color: Color(hex: 0x141416).opacity(0.14), radius: 6, y: 2)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("現在地へ戻る")
        .accessibilityIdentifier("button_recenter_location")
    }
}
