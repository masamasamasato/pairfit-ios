import SwiftUI

struct LaunchRootView: View {
    @EnvironmentObject private var model: AppModel
    @State private var splashFinished = false
    @State private var logoVisible = false
    @State private var showRegister = false
    @State private var showInvite = false

    private var destination: LaunchDestination {
        LaunchRouter.destination(
            isLoaded: model.isLoaded,
            splashFinished: splashFinished,
            hasCompletedOnboarding: model.snapshot.hasCompletedOnboarding
        )
    }

    var body: some View {
        Group {
            switch destination {
            case .splash:
                SplashView(visible: logoVisible)
            case .welcome:
                if showRegister {
                    OnboardingRegisterView {
                        showRegister = false
                    }
                } else {
                    WelcomeView(
                        onStart: { showRegister = true },
                        onInvite: { showInvite = true }
                    )
                }
            case .home:
                RootTabView()
                    .task {
                        await model.refreshHealthDistance()
                    }
            }
        }
        .animation(.easeInOut(duration: 0.28), value: destination)
        .animation(.easeInOut(duration: 0.22), value: showRegister)
        .sheet(isPresented: $showInvite) {
            InviteCodeSheet {
                showInvite = false
                showRegister = true
            }
        }
        .task {
            withAnimation(.easeOut(duration: 0.36)) {
                logoVisible = true
            }
            let started = Date()
            await model.bootstrap()
            let remaining = LaunchRouter.splashDuration - Date().timeIntervalSince(started)
            if remaining > 0 {
                try? await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000))
            }
            splashFinished = true
        }
    }
}
