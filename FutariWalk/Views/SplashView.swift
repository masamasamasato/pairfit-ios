import SwiftUI

struct SplashView: View {
    var visible: Bool

    var body: some View {
        ZStack {
            DS.ColorToken.canvas
                .ignoresSafeArea()

            VStack(spacing: DS.Space.md) {
                PairFitMark()
                Text(AppIdentity.displayName)
                    .font(.japanese(size: 34, weight: .bold))
                    .foregroundStyle(DS.ColorToken.textPrimary)
                    .tracking(-0.6)
            }
            .opacity(visible ? 1 : 0)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen_splash")
    }
}

struct PairFitMark: View {
    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(DS.ColorToken.imageTerracotta)
                .frame(width: 8, height: 8)
            Capsule()
                .fill(DS.ColorToken.hairlineBorder)
                .frame(width: 18, height: 1)
            Circle()
                .fill(DS.ColorToken.imageSlateBlue)
                .frame(width: 8, height: 8)
        }
        .accessibilityHidden(true)
    }
}
