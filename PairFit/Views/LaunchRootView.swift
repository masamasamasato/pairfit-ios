import SwiftUI

struct LaunchRootView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.scenePhase) private var scenePhase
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
            #if DEBUG
            if LoadingDemoLaunch.isEnabled() {
                PairFitLoadingDemoView(prefersDark: LoadingDemoLaunch.prefersDark())
            } else {
                launchContent
            }
            #else
            launchContent
            #endif
        }
        .animation(.easeInOut(duration: 0.28), value: destination)
        .animation(.easeInOut(duration: 0.22), value: showRegister)
        .fullScreenCover(isPresented: pairStatusRetryPresented) {
            pairStatusRetry
        }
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
        .onChange(of: model.snapshot.hasCompletedOnboarding) { _, completed in
            if !completed {
                showRegister = false
            }
        }
        .onChange(of: model.pendingInviteCode) { _, _ in
            presentPendingInviteIfNeeded()
        }
        .onChange(of: model.invitePairStatusConfirmed) { _, _ in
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
            let generation = model.resetGeneration
            await model.refreshPairStatus()
            guard generation == model.resetGeneration, !model.accountDeleteServerDone else { return }
            presentPendingInviteIfNeeded()
        }
    }

    @ViewBuilder
    private var launchContent: some View {
        if model.keepsStoredSnapshot || model.deletionResumeBlocked {
            VStack(spacing: 16) {
                Text(model.statusMessage ?? (model.deletionResumeBlocked ? AccountDeleteConst.failedTitle : "保存データを読み込めませんでした"))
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
                    .accessibilityHidden(showsPairStatusRetry)
                    .task {
                        await model.startHealthBackgroundDeliveryIfNeeded()
                        await model.sendPendingHealthDistanceIfNeeded()
                        await model.refreshPairStatus()
                        await model.prepareWeeklyResult()
                        await model.refreshHealthDistance()
                    }
                    .onChange(of: model.pairStatus) { _, _ in
                        Task { await model.prepareWeeklyResult() }
                    }
                    .onChange(of: model.pairStatusReady) { _, ready in
                        guard ready else { return }
                        Task { await model.prepareWeeklyResult() }
                    }
                    .onChange(of: scenePhase) { _, phase in
                        model.setWeeklyResultSceneActive(phase == .active)
                        guard phase == .active else { return }
                        Task {
                            await model.rescheduleNotificationsAfterBecomingActive()
                            await model.refreshPairStatus()
                            await model.prepareWeeklyResult()
                        }
                    }
                    .onAppear {
                        model.setWeeklyResultSceneActive(scenePhase == .active)
                    }
                    .alert(model.weeklyResultTitle ?? "", isPresented: weeklyResultPresented) {
                        Button(WeeklyResultConst.closeTitle) {
                            model.dismissWeeklyResult()
                        }
                    } message: {
                        Text(model.weeklyResultDetail ?? "")
                    }
            }
        }
    }

    private var weeklyResultPresented: Binding<Bool> {
        Binding(
            get: { model.weeklyResultTitle != nil },
            set: { presented in
                if !presented {
                    model.dismissWeeklyResult()
                }
            }
        )
    }

    private var showsPairStatusRetry: Bool {
        InvitePairStatusPresentation.showsRetry(
            hasPendingCode: model.pendingInviteCode != nil,
            isHome: destination == .home,
            inviteCheckConfirmed: model.invitePairStatusConfirmed,
            fetchFailed: model.pairStatusFetchFailed
        )
    }

    private var pairStatusRetryPresented: Binding<Bool> {
        Binding(
            get: { showsPairStatusRetry },
            set: { presented in
                if !presented {
                    model.clearPendingInviteCode()
                }
            }
        )
    }

    private var pairStatusRetry: some View {
        VStack(spacing: DS.Space.md) {
            Text(InviteConst.pairStatusFailedMessage)
                .font(DS.FontToken.sectionTitle)
                .foregroundStyle(DS.ColorToken.textPrimary)
            Button(InviteConst.pairStatusRetryTitle) {
                model.pairStatusFetchFailed = false
                Task {
                    await model.refreshPairStatus()
                    presentPendingInviteIfNeeded()
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .accessibilityIdentifier("button_invite_pair_status_retry")

            Button(InviteConst.pairStatusCancelTitle) {
                model.clearPendingInviteCode()
            }
            .buttonStyle(SecondaryButtonStyle())
            .accessibilityIdentifier("button_invite_pair_status_cancel")
        }
        .padding(.horizontal, DS.Space.screen)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dsScreenCanvas()
        .accessibilityAddTraits(.isModal)
        .accessibilityIdentifier("view_invite_pair_status_retry")
    }

    private func presentPendingInviteIfNeeded() {
        if InvitePairStatusPresentation.shouldWaitForFreshStatus(
            hasPendingCode: model.pendingInviteCode != nil,
            isHome: destination == .home,
            skipsApi: model.skipsApi,
            inviteCheckConfirmed: model.invitePairStatusConfirmed
        ) {
            guard !model.pairStatusFetchFailed else { return }
            Task {
                let refreshed = await model.refreshPairStatus()
                guard refreshed else { return }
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
