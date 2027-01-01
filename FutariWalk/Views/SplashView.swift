import SwiftUI

struct SplashView: View {
    var visible: Bool

    var body: some View {
        ZStack {
            DS.ColorToken.canvas
                .ignoresSafeArea()

            VStack(spacing: SplashMarkConst.stackSpacing) {
                PairFitMark()
                Text(AppIdentity.displayName)
                    .font(.japanese(size: SplashMarkConst.titleSize, weight: .bold))
                    .foregroundStyle(DS.ColorToken.textPrimary)
                    .tracking(SplashMarkConst.titleTracking)
            }
            .opacity(visible ? 1 : 0)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen_splash")
    }
}

struct PairFitMark: View {
    var body: some View {
        Image(SplashMarkConst.assetName)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: SplashMarkConst.width, height: SplashMarkConst.height)
            .accessibilityHidden(SplashMarkConst.isDecorative)
    }
}
