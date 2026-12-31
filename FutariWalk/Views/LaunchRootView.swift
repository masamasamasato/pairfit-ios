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
            if model.keepsStoredSnapshot {
                VStack(spacing: 16) {
                    Text(model.statusMessage ?? "保存データを読み込めませんでした")
                    Button("再試行") {
                        Task { await model.bootstrap() }
                    }
                }
            } else {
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
        }
        .animation(.easeInOut(duration: 0.28), value: destination)
        .animation(.easeInOut(duration: 0.22), value: showRegister)
        .sheet(isPresented: $showInvite, onDismiss: {
            model.clearPendingInviteCode()
        }) {
            InviteCodeSheet(initialCode: model.pendingInviteCode ?? "") {
                showInvite = false
                showRegister = true
                model.clearPendingInviteCode()
            }
        }
        .onOpenURL { url in
            model.openInviteURL(url)
            Task {
                await model.refreshPairStatus()
                presentPendingInviteIfNeeded()
            }
        }
        .onChange(of: destination) { _, _ in
            presentPendingInviteIfNeeded()
        }
        .onChange(of: model.pendingInviteCode) { _, _ in
            presentPendingInviteIfNeeded()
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
            await model.refreshPairStatus()
            presentPendingInviteIfNeeded()
        }
    }

    private func presentPendingInviteIfNeeded() {
        if destination == .home, !model.skipsApi, !model.pairStatusReady {
            Task {
                let refreshed = await model.refreshPairStatus()
                guard refreshed || model.pairStatusReady else { return }
                presentPendingInviteIfNeeded()
            }
            return
        }
        let route = InviteOpenRouter.route(
            code: model.pendingInviteCode,
            hasCompletedOnboarding: model.snapshot.hasCompletedOnboarding,
            isPaired: model.isPaired
        )
        switch route {
        case .ignore:
            return
        case .welcomeEntry:
            guard destination == .welcome else { return }
            showInvite = true
        case .partnerEntry:
            guard destination == .home else { return }
            model.selectedTab = .profile
            model.shouldOpenPartnerLink = true
        case .alreadyPaired:
            model.clearPendingInviteCode()
        }
    }
}
