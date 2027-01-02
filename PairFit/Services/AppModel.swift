import Foundation
import Combine
import UIKit
import PairFitAPI

@MainActor
final class AppModel: ObservableObject {
    @Published var snapshot: CoupleSnapshot = .demo
    @Published var isLoaded = false
    @Published var shareURL: URL?
    @Published var inviteCode: String?
    @Published var inviteExpiresAt: Date?
    @Published var pendingInviteCode: String?
    @Published var shouldOpenPartnerLink = false
    @Published var pairStatus: PairStatus = .none
    @Published var pairStatusReady = false
    @Published var pairStatusFetchFailed = false
    @Published var invitePairStatusConfirmed = false
    var invitePairCheckID = 0
    var invitePairCheckInFlight: [Int: Int] = [:]
    var pairStatusFetchSeq = 0
    @Published var inviteIssueFailed = false
    var inviteIssueID = 0
    @Published var statusMessage: String?
    @Published var accountDeleteStep: AccountDeleteStep = .idle
    @Published private(set) var accountDeleteInFlight = false
    @Published private(set) var accountDeleteServerDone = false
    let inviteDefaults: UserDefaults
    @Published var selectedTab: RootTab = .home
    @Published var weeklyResultTitle: String?
    @Published var weeklyResultDetail: String?
    var weeklyResultSceneActive = true
    private var pendingWeeklyResultWeek: String?
    @Published var notificationSettings = NotificationSettings.default
    private var notificationApplySeq = 0
    private var notificationApplyTask: Task<NotificationApplyResult, Never>?
    @Published var walkShowsJourney = false
    @Published var homeScreen: HomeScreenData?
    var homeBattlePeriod: HomeBattlePeriod = .week

    let healthKit: HealthStore
    let tracker = WalkTrackingService()
    let photoStore: SpotPhotoStore
    var photoStoreDirectoryForTests: URL { photoStore.directory }
    private let sync: CoupleSyncService
    private(set) var api: PairFitClient
    /// Apple ログイン導入後に authorization code を渡す。未実装のあいだは nil。
    var appleAuthorizationCodeProvider: () async -> String? = { nil }
    private var lastAppleAuthorizationCode: String?
    var mapWalkID: [UUID: String] = [:]
    var mapSpotID: [UUID: String] = [:]
    private var cancellables = Set<AnyCancellable>()
    private var homeLoadID = 0
    private(set) var keepsStoredSnapshot = false
    @Published private(set) var deletionResumeBlocked = false
    private var bootstrapInFlight = false
    private var bootstrapWaiters: [CheckedContinuation<Void, Never>] = []
    var creatingWalkIDs = Set<UUID>()
    private var deletedWhileCreating = Set<UUID>()
    var creatingSpotIDs = Set<UUID>()
    private var deletedWhileCreatingSpots = Set<UUID>()
    var deletingWalkIDs = Set<UUID>()
    var deletingSpotIDs = Set<UUID>()
    private var weightSyncTasks: [String: Task<Void, Never>] = [:]
    var pendingWeightDays: [String: Int] = [:]
    var hiddenWeightDays = Set<String>()
    var hiddenWalkRemoteIDs = Set<String>()
    var hiddenSpotRemoteIDs = Set<String>()
    private var pendingDeletionWeightRestores: [PendingDeletionWeightRestore] = []
    private var pendingDeletionWalkRestores: [PendingDeletionWalkRestore] = []
    private var pendingDeletionSpotRestores: [FavoriteSpot] = []
    private(set) var isResetting = false
    private(set) var resetGeneration = 0
    private var resetClearedRecords = false
    private var resetClearedGeneration: Int?
    private var resetAllowsStaleGeneration = false
    private var deletionTrackingGenerations: [Int] = []
    private var remoteDeletionClearTask: Task<Void, Never>?
    /// 端末消去が終わった世代。これより前の ACCOUNT_DELETED では、再登録後のデータを消さない。
    private var lastCompletedAccountDeletionGeneration: Int?
    var courseSelectTask: Task<Void, Never>?
    var profileSaveTask: Task<Void, Never>?
    var profileSavePending = 0
    var profileEditID = 0
    var courseFetchID = 0
    var courseSelectPending = 0
    var walkingUploadPending = 0
    var pairFetchID = 0
    var walkListFetchID = 0
    var spotListFetchID = 0
    var travelFetchID = 0
    var walkChangeID = 0
    var weightDayGeneration: [String: Int] = [:]
    var spotEditGeneration: [UUID: Int] = [:]
    private var lastHealthWeeklyKm: Double?
    private var lastHealthFallback = true
    private var protectedDataObserver: NSObjectProtocol?

    init(
        sync: CoupleSyncService = LocalCoupleSyncService(),
        photoStore: SpotPhotoStore = .shared,
        api: PairFitClient = PairFitClient(),
        inviteDefaults: UserDefaults = .standard,
        healthKit: HealthStore? = nil
    ) {
        self.sync = sync
        self.photoStore = photoStore
        self.api = api
        self.inviteDefaults = inviteDefaults
        self.healthKit = healthKit ?? HealthKitService()
        loadPendingDeletionRestores()
        loadWeightDayGeneration()
        tracker.objectWillChange
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)
    }

    var profile: UserProfile {
        get { snapshot.profile }
        set { snapshot.profile = newValue }
    }

    var myMonthDeltaKg: Double {
        PrivacySharing.roundedTenth(snapshot.profile.weightKg - snapshot.profile.monthStartWeightKg)
    }

    var mySharedWeight: SharedWeightView {
        PrivacySharing.convert(
            currentKg: snapshot.profile.weightKg,
            baselineKg: snapshot.profile.monthStartWeightKg,
            level: snapshot.profile.privacyLevel
        )
    }

    var partnerSharedWeight: SharedWeightView {
        PrivacySharing.convert(
            currentKg: snapshot.partner.currentWeightKg,
            baselineKg: snapshot.partner.monthStartWeightKg,
            level: snapshot.partner.privacyLevel
        )
    }

    func bootstrap() async {
        if bootstrapInFlight {
            await withCheckedContinuation { continuation in
                bootstrapWaiters.append(continuation)
            }
            return
        }
        bootstrapInFlight = true
        await performBootstrap()
        bootstrapInFlight = false
        let waiters = bootstrapWaiters
        bootstrapWaiters.removeAll()
        for waiter in waiters {
            waiter.resume()
        }
    }

    private func performBootstrap() async {
        notificationSettings = NotificationSettingsStore.load(defaults: inviteDefaults)
        accountDeleteServerDone = inviteDefaults.bool(forKey: AccountDeleteConst.serverDoneDefaultsKey)
        let shouldResumeDeletion = AccountDeleteModel.shouldResume(
            receipt: AccountDeleteCredentialStore.receipt(),
            requestKey: AccountDeleteCredentialStore.requestKey(),
            serverDone: accountDeleteServerDone,
            remoteFollow: inviteDefaults.bool(forKey: AccountDeleteConst.remoteFollowDefaultsKey)
        )
        do {
            try await loadStoredSnapshotAndRestore()
        } catch {
            if shouldResumeDeletion {
                keepsStoredSnapshot = true
                invalidateAccountWork()
                accountDeleteStep = .confirm
                await resumeDeletionWork(startedGeneration: resetGeneration)
                noteDeletionResumeAfterLoadFailure()
                noteDeletionResumeLaunchState()
                isLoaded = true
                return
            }
            keepsStoredSnapshot = true
            statusMessage = "保存データを読み込めませんでした"
            isLoaded = true
            return
        }
        if !shouldResumeDeletion, !accountDeleteServerDone {
            await startHealthBackgroundDeliveryIfNeeded()
        }
        if shouldResumeDeletion {
            accountDeleteStep = .confirm
            await resumeDeletionWork(startedGeneration: resetGeneration)
            noteDeletionResumeLaunchState()
            if AccountDeleteModel.shouldStopBootstrapAfterDeletionResume(resumed: true),
               !AccountDeleteModel.shouldContinueBootstrapAfterDeferredDeletion(
                step: accountDeleteStep,
                hasCredentials: hasAccountDeletionCredentials
               ),
               !AccountDeleteModel.shouldContinueBootstrapAfterPendingTimeout(
                isLaunchResume: true,
                step: accountDeleteStep,
                statusMessage: statusMessage
               ) {
                isLoaded = true
                return
            }
        }
        await loadMe()
        isLoaded = true
        if !shouldResumeDeletion, !accountDeleteServerDone {
            await applyStoredNotificationSettings()
            await sendPendingHealthDistanceIfNeeded()
        }
        Task {
            let generation = resetGeneration
            await refreshRest()
            guard generation == resetGeneration, !accountDeleteServerDone else { return }
            await persist()
        }
    }

    private func loadStoredSnapshotAndRestore() async throws {
        snapshot = try await sync.loadSnapshot()
        ApiId.restore(snapshot.remoteUUIDs)
        snapshot.rememberDemoSeedIfNeeded()
        snapshot.journey.finishLegacyHealthKitSplit(routes: snapshot.routes)
        keepsStoredSnapshot = false
        restoreDemoPhotosIfNeeded()
        restoreRemoteIDs()
        loadPendingDeletionRestores()
    }

    func restoreRemoteIDs() {
        for route in snapshot.routes {
            if let remoteID = route.remoteID {
                mapWalkID[route.id] = remoteID
            }
        }
        for spot in snapshot.spots {
            if let remoteID = spot.remoteID {
                mapSpotID[spot.id] = remoteID
            }
        }
    }

    var skipsApi: Bool {
#if DEBUG
        if forcesApiForTests { return false }
#endif
        return ProcessInfo.processInfo.environment[ApiConst.testEnvKey] != nil
    }
#if DEBUG
    /// テストだけが、通常の XCTest でも削除 API を通す。
    var forcesApiForTests = false
#endif

    var isPaired: Bool {
        if pairStatusReady {
            return PartnerLinkPresentation.isPaired(status: pairStatus)
        }
        return PartnerLinkPresentation.isPaired(
            partnerName: snapshot.profile.partnerName,
            partnerDisplayName: snapshot.partner.displayName
        )
    }

    func openInviteURL(_ url: URL) {
        guard let code = InviteCode.parse(url) else { return }
        pendingInviteCode = code
        pairStatusFetchFailed = false
        invitePairCheckID += 1
        invitePairStatusConfirmed = skipsApi
    }

    func clearPendingInviteCode() {
        pendingInviteCode = nil
        pairStatusFetchFailed = false
        invitePairStatusConfirmed = false
        shouldOpenPartnerLink = false
    }

    func applyPairStatus(_ status: PairStatus, inviteCheckID: Int) {
        guard InvitePairStatusPresentation.acceptsPairStatus(
            startedCheckID: inviteCheckID,
            currentCheckID: invitePairCheckID
        ) else { return }
        let wasPaired = isPaired
        pairStatus = status
        pairStatusReady = true
        pairStatusFetchFailed = false
        if wasPaired, !isPaired {
            pairFetchID += 1
            dismissWeeklyResult()
        }
        guard InvitePairStatusPresentation.confirmsInvite(
            startedCheckID: inviteCheckID,
            currentCheckID: invitePairCheckID,
            hasPendingCode: pendingInviteCode != nil
        ) else { return }
        invitePairStatusConfirmed = true
    }

    func markPairStatusFetchFailed(startedCheckID: Int) {
        guard InvitePairStatusPresentation.marksFetchFailed(
            startedCheckID: startedCheckID,
            currentCheckID: invitePairCheckID,
            hasPendingCode: pendingInviteCode != nil,
            inviteCheckConfirmed: invitePairStatusConfirmed,
            inFlightCount: invitePairCheckInFlight[startedCheckID, default: 0]
        ) else { return }
        pairStatusFetchFailed = true
    }

    func issueInvite() async {
        inviteIssueID += 1
        let issueID = inviteIssueID
        clearInviteShareState()
        inviteIssueFailed = false
        if skipsApi {
            applyLocalInvite()
            return
        }
        do {
            let invite = try await api.createPairInvite()
            guard issueID == inviteIssueID else { return }
            guard let code = InviteCode.validated(invite.invite_code) else {
                inviteIssueFailed = true
                statusMessage = InviteConst.issueFailedToast
                return
            }
            inviteCode = code
            inviteExpiresAt = InviteCode.parseExpiry(invite.expires_at)
            shareURL = InviteCode.inviteURL(code: code)
        } catch {
            guard issueID == inviteIssueID else { return }
            if Self.isInviteRequestCancelled(error) { return }
            if Self.isInviteApiUnreachable(error) {
                applyLocalInvite()
                return
            }
            inviteIssueFailed = true
            statusMessage = InviteConst.issueFailedToast
        }
    }

    static func isInviteRequestCancelled(_ error: Swift.Error) -> Bool {
        if error is CancellationError { return true }
        if let urlError = error as? URLError, urlError.code == .cancelled { return true }
        return false
    }

    static func isInviteApiUnreachable(_ error: Swift.Error) -> Bool {
        if isInviteRequestCancelled(error) { return false }
        if error is URLError { return true }
        if let fault = error as? ApiFault, fault == .emptyURL { return true }
        return false
    }

    private func clearInviteShareState() {
        inviteCode = nil
        inviteExpiresAt = nil
        shareURL = nil
    }

    private func applyLocalInvite() {
        inviteIssueFailed = false
        let issued = LocalInviteStore.issue(defaults: inviteDefaults)
        inviteCode = issued.code
        inviteExpiresAt = issued.expiresAt
        shareURL = InviteCode.inviteURL(code: issued.code)
    }

    func loadHomeSummary(period: HomeBattlePeriod) async {
        homeBattlePeriod = period
        if ProcessInfo.processInfo.environment[ApiConst.testEnvKey] != nil {
            return
        }
        homeLoadID += 1
        let loadID = homeLoadID
        let selectionID = courseFetchID
        let pairID = pairFetchID
        let generation = resetGeneration
        do {
            let summary = try await api.getHomeSummary(period: period)
            guard acceptsRemoteFetch(generation) else { return }
            guard acceptsPairFetch(pairID) else { return }
            applyHomeScreen(
                homeScreenKeepingJourney(HomeSummaryMapper.map(summary), startedSelection: selectionID),
                loadID: loadID
            )
        } catch {
            guard acceptsRemoteFetch(generation) else { return }
            guard acceptsPairFetch(pairID) else { return }
            applyHomeScreen(nil, loadID: loadID)
        }
    }

    func applyHomeScreen(_ screen: HomeScreenData?, loadID: Int) {
        guard loadID == homeLoadID else { return }
        homeScreen = screen
    }

    func acceptsPairFetch(_ started: Int) -> Bool {
        pairFetchID == started
    }

    func noteWalkChange() {
        walkChangeID += 1
    }

    func shouldReloadTravel(startedWalkChange: Int) -> Bool {
        walkChangeID != startedWalkChange
    }

    func homeScreenKeepingJourney(_ screen: HomeScreenData, startedSelection: Int) -> HomeScreenData {
        guard courseFetchID != startedSelection, let current = homeScreen else { return screen }
        var kept = screen
        kept.journeyCourseID = current.journeyCourseID
        kept.journeyMyKm = current.journeyMyKm
        kept.journeyPartnerKm = current.journeyPartnerKm
        return kept
    }

    func beginHomeLoad() -> Int {
        homeLoadID += 1
        return homeLoadID
    }

    func prepareWeeklyResult(now: Date = Date()) async {
        let startedWall = Date()
        let currentWeek = WeeklyResult.weekKey(now: now)
        let shown = inviteDefaults.string(forKey: WeeklyResultConst.shownWeekDefaultsKey)
        let hasPartner = weeklyResultHasPartner()
        let pairID = pairFetchID
        let generation = resetGeneration
        guard hasPartner else { return }
        guard shown != currentWeek else { return }
        guard let distances = await lastWeekDistances(now: now, pairID: pairID, generation: generation) else { return }
        guard acceptsRemoteFetch(generation) else { return }
        guard acceptsPairFetch(pairID) else { return }
        let finishedNow = now.addingTimeInterval(Date().timeIntervalSince(startedWall))
        guard WeeklyResult.isSameWeek(started: now, finished: finishedNow) else { return }
        let latestHasPartner = weeklyResultHasPartner()
        guard latestHasPartner else {
            dismissWeeklyResult()
            return
        }
        let latestShown = inviteDefaults.string(forKey: WeeklyResultConst.shownWeekDefaultsKey)
        guard latestShown != currentWeek else { return }
        guard let kind = WeeklyResult.kind(from: distances.weeklyResult) else { return }
        inviteDefaults.set(distances.mine, forKey: WeeklyResultConst.previousMineDefaultsKey)
        inviteDefaults.set(distances.partner, forKey: WeeklyResultConst.previousPartnerDefaultsKey)
        inviteDefaults.set(currentWeek, forKey: WeeklyResultConst.storedWeekDefaultsKey)
        guard WeeklyResult.shouldShow(
            hasPartner: latestHasPartner,
            shownWeek: latestShown,
            currentWeek: currentWeek,
            previousMineKm: distances.mine,
            previousPartnerKm: distances.partner
        ) else { return }
        weeklyResultTitle = WeeklyResult.title(for: kind)
        weeklyResultDetail = WeeklyResult.distanceDetail(mine: distances.mine, partner: distances.partner)
        pendingWeeklyResultWeek = currentWeek
        markWeeklyResultShownIfVisible()
    }

    private func weeklyResultHasPartner() -> Bool {
        if pairStatusReady {
            return isPaired
        }
        return homeScreen?.hasPartner ?? isPaired
    }

    func setWeeklyResultSceneActive(_ active: Bool) {
        weeklyResultSceneActive = active
        markWeeklyResultShownIfVisible()
    }

    func markWeeklyResultShownIfVisible() {
        guard weeklyResultSceneActive else { return }
        guard weeklyResultTitle != nil, let week = pendingWeeklyResultWeek else { return }
        inviteDefaults.set(week, forKey: WeeklyResultConst.shownWeekDefaultsKey)
    }

    private func lastWeekDistances(
        now: Date,
        pairID: Int,
        generation: Int
    ) async -> (mine: Double, partner: Double, weeklyResult: String?)? {
        if skipsApi {
            let start = WeeklyResult.previousWeekStart(now: now)
            let end = WeeklyResult.weekStart(now: now)
            let mine = snapshot.routes
                .filter { $0.startedAt >= start && $0.startedAt < end }
                .reduce(0) { $0 + $1.distanceKm }
            let partner = snapshot.partner.weeklyDistanceKm
            return (mine, partner, WeeklyResult.resultValue(mineKm: mine, partnerKm: partner))
        }
        do {
            let summary = try await api.getHomeSummary(periodRaw: ApiConst.lastWeekPeriod)
            guard acceptsRemoteFetch(generation) else { return nil }
            guard acceptsPairFetch(pairID) else { return nil }
            guard let partnerKm = summary.partner?.distance_km else { return nil }
            return (summary.me.distance_km, partnerKm, summary.weekly_result?.rawValue)
        } catch ApiFault.accountDeleted {
            await clearLocalDataAfterAccountDeleted(expectedGeneration: generation)
            return nil
        } catch {
            return nil
        }
    }

    func dismissWeeklyResult() {
        weeklyResultTitle = nil
        weeklyResultDetail = nil
        pendingWeeklyResultWeek = nil
    }

    func saveNotificationSettings(_ settings: NotificationSettings) async -> NotificationApplyResult {
        guard !accountDeleteServerDone else { return .cancelled }
        let value = settings.normalized()
        notificationApplySeq += 1
        let applyID = notificationApplySeq
        let applied = await enqueueNotificationApply(
            value,
            applyID: applyID,
            requestPermission: true
        )
        guard applyID == notificationApplySeq else { return .cancelled }
        guard !accountDeleteServerDone else { return .cancelled }
        return applied
    }

    private func applyStoredNotificationSettings() async {
        guard !accountDeleteServerDone else { return }
        notificationApplySeq += 1
        let applyID = notificationApplySeq
        let value = notificationSettings.normalized()
        _ = await enqueueNotificationApply(
            value,
            applyID: applyID,
            requestPermission: false
        )
        guard applyID == notificationApplySeq else { return }
        guard !accountDeleteServerDone else { return }
    }

    private func enqueueNotificationApply(
        _ settings: NotificationSettings,
        applyID: Int,
        requestPermission: Bool
    ) async -> NotificationApplyResult {
        let previous = notificationApplyTask
        let task = Task { () -> NotificationApplyResult in
            _ = await previous?.value
            guard applyID == self.notificationApplySeq else { return .cancelled }
            if self.accountDeleteServerDone, settings.mode != .off { return .cancelled }
            let result = await LocalNotificationService.apply(settings, requestPermission: requestPermission)
            guard result == .applied else { return result }
            if self.accountDeleteServerDone, settings.mode != .off { return .cancelled }
            self.notificationSettings = settings
            NotificationSettingsStore.save(settings, defaults: self.inviteDefaults)
            return .applied
        }
        notificationApplyTask = task
        return await task.value
    }

    func prepareHealthBackgroundDeliveryForLaunch() async {
        if !isLoaded {
            do {
                try await loadStoredSnapshotAndRestore()
            } catch {
                return
            }
        }
        await startHealthBackgroundDeliveryIfNeeded()
        await sendPendingHealthDistanceIfNeeded()
    }

    func startHealthBackgroundDeliveryIfNeeded() async {
        guard inviteDefaults.bool(forKey: HealthDistanceConst.authorizedDefaultsKey) else { return }
        guard snapshot.hasCompletedOnboarding, !accountDeleteServerDone else { return }
        observeProtectedDataIfNeeded()
        await healthKit.startBackgroundDelivery { [weak self] in
            await self?.handleHealthBackgroundUpdate()
        }
    }

    func handleHealthBackgroundUpdate() async {
        guard !accountDeleteServerDone, !isResetting else { return }
        guard healthKit.isProtectedDataAvailable else {
            inviteDefaults.set(true, forKey: HealthDistanceConst.backgroundPendingKey)
            return
        }
        let sent = await refreshHealthDistance()
        if sent {
            inviteDefaults.set(false, forKey: HealthDistanceConst.backgroundPendingKey)
            return
        }
        inviteDefaults.set(true, forKey: HealthDistanceConst.backgroundPendingKey)
    }

    func handleProtectedDataDidBecomeAvailable() async {
        await sendPendingHealthDistanceIfNeeded()
    }

    private func observeProtectedDataIfNeeded() {
        guard protectedDataObserver == nil else { return }
        protectedDataObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.protectedDataDidBecomeAvailableNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                await self?.handleProtectedDataDidBecomeAvailable()
            }
        }
    }

    func sendPendingHealthDistanceIfNeeded() async {
        guard inviteDefaults.bool(forKey: HealthDistanceConst.backgroundPendingKey) else { return }
        await handleHealthBackgroundUpdate()
    }

    func stopHealthBackgroundDelivery() async {
        inviteDefaults.set(false, forKey: HealthDistanceConst.backgroundPendingKey)
        await healthKit.stopBackgroundDelivery()
    }

    @discardableResult
    func refreshHealthDistance() async -> Bool {
        guard healthKit.isProtectedDataAvailable else {
            inviteDefaults.set(true, forKey: HealthDistanceConst.backgroundPendingKey)
            return false
        }
        let generation = resetGeneration
        if !skipsApi {
            await loadWalks()
        }
        guard generation == resetGeneration, !accountDeleteServerDone else { return false }
        let health = await importedWeeklyDistance()
        guard generation == resetGeneration, !accountDeleteServerDone else { return false }
        lastHealthWeeklyKm = health.km
        lastHealthFallback = health.usedFallback
        snapshot.myWeeklyDistanceKm = health.km
        snapshot.myMonthlyDistanceKm = max(snapshot.myMonthlyDistanceKm, health.km)
        snapshot.myLifetimeDistanceKm = max(snapshot.myLifetimeDistanceKm, snapshot.myMonthlyDistanceKm)
        snapshot.usedHealthKitFallback = health.usedFallback
        applyHealthKitWalkingDistance(weeklyKm: health.km, usedFallback: health.usedFallback)
        await loadTravel()
        guard generation == resetGeneration, !accountDeleteServerDone else { return false }
        await persist()
        return health.succeeded
    }

    var healthDistanceStatusTitle: String {
        HealthDistanceImport.statusTitle(
            isAvailable: healthKit.isAvailable,
            authorized: inviteDefaults.bool(forKey: HealthDistanceConst.authorizedDefaultsKey),
            readable: inviteDefaults.bool(forKey: HealthDistanceConst.readableDefaultsKey)
        )
    }

    func connectHealthDistance() async {
        let generation = resetGeneration
        let requested = await healthKit.requestReadAuthorization()
        guard generation == resetGeneration, !accountDeleteServerDone else { return }
        inviteDefaults.set(requested, forKey: HealthDistanceConst.authorizedDefaultsKey)
        await startHealthBackgroundDeliveryIfNeeded()
        await refreshHealthDistance()
    }

    var healthDistanceShowsSettings: Bool {
        healthDistanceStatusTitle != HealthDistanceConst.connectedTitle
    }

    func openHealthSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    private func importedWeeklyDistance(upload: Bool = true) async -> (km: Double, usedFallback: Bool, succeeded: Bool) {
        let generation = resetGeneration
        let dayKeys = HealthDistanceImport.recentDayKeys()
        var walkingByDay: [String: Double] = [:]
        let source = WalkingDistanceInput.Source.healthkit
        let authorized = inviteDefaults.bool(forKey: HealthDistanceConst.authorizedDefaultsKey)
        var readFailed = false
        if authorized, healthKit.isAvailable {
            var healthByDay = HealthDistanceStore.load(defaults: inviteDefaults, key: HealthDistanceConst.dailyDefaultsKey)
            var readable = false
            let notBefore = inviteDefaults.object(forKey: HealthDistanceConst.importNotBeforeKey) as? Date
            for key in dayKeys {
                let km: Double?
                do {
                    km = try await healthKit.dailyWalkingDistanceKm(dayKey: key, notBefore: notBefore)
                } catch {
                    readFailed = true
                    guard generation == resetGeneration, !accountDeleteServerDone else {
                        return (0, true, false)
                    }
                    continue
                }
                guard generation == resetGeneration, !accountDeleteServerDone else {
                    return (0, true, false)
                }
                guard let km else {
                    readFailed = true
                    continue
                }
                healthByDay[key] = km
                readable = true
            }
            guard generation == resetGeneration, !accountDeleteServerDone else {
                return (0, true, false)
            }
            inviteDefaults.set(readable, forKey: HealthDistanceConst.readableDefaultsKey)
            if readable {
                walkingByDay = healthByDay
                HealthDistanceStore.save(healthByDay, defaults: inviteDefaults, key: HealthDistanceConst.dailyDefaultsKey)
            }
        }
        let weekKeys = HealthDistanceImport.currentWeekDayKeys(
            weekStart: HealthKitService.currentWeekStart()
        )
        let weekly = HealthDistanceImport.weeklyCreditedKm(
            dayKeys: weekKeys,
            routes: snapshot.routes,
            walkingByDay: walkingByDay
        )
        var uploaded = true
        if upload, !skipsApi {
            uploaded = await enqueueWalkingUpload(dayKeys: dayKeys, walkingByDay: walkingByDay, source: source)
            guard generation == resetGeneration, !accountDeleteServerDone else {
                return (weekly, walkingByDay.isEmpty, false)
            }
            await loadHomeSummary(period: homeBattlePeriod)
        }
        let usedFallback = walkingByDay.isEmpty
        return (weekly, usedFallback, !readFailed && uploaded)
    }

    private var walkingUploadTask: Task<Void, Never>?
    private var walkingUploadSeq = 0

    private func enqueueWalkingUpload(
        dayKeys: [String],
        walkingByDay: [String: Double],
        source: WalkingDistanceInput.Source
    ) async -> Bool {
        walkingUploadSeq += 1
        let seq = walkingUploadSeq
        let previous = walkingUploadTask
        var uploaded = false
        let task = Task { [weak self] in
            await previous?.value
            guard let self, seq == self.walkingUploadSeq else { return }
            uploaded = await self.uploadWalkingDistances(dayKeys: dayKeys, walkingByDay: walkingByDay, source: source)
        }
        walkingUploadTask = task
        await task.value
        return uploaded
    }

    private func uploadWalkingDistances(
        dayKeys: [String],
        walkingByDay: [String: Double],
        source: WalkingDistanceInput.Source
    ) async -> Bool {
        let generation = resetGeneration
        walkingUploadPending += 1
        defer { walkingUploadPending = max(0, walkingUploadPending - 1) }
        for key in dayKeys {
            guard generation == resetGeneration, !accountDeleteServerDone, !isResetting else { return false }
            guard let km = walkingByDay[key] else { continue }
            guard !HealthDistanceImport.closedDays(defaults: inviteDefaults).contains(key) else { continue }
            do {
                _ = try await api.saveWalkingDistance(
                    recordedDate: key,
                    body: WalkingDistanceInput(distance_km: km, source: source)
                )
                guard generation == resetGeneration, !accountDeleteServerDone else { return false }
            } catch {
                if (error as? ApiFault) == .weeklyResultClosed {
                    HealthDistanceImport.rememberClosedDay(key, defaults: inviteDefaults)
                    continue
                }
                if (error as? ApiFault) == .badStatus(ApiConst.badRequestStatus) {
                    continue
                }
                if Self.stopsWalkingUpload(error) {
                    noteRemoteWriteFailure(error, generation: generation)
                    return false
                }
                guard generation == resetGeneration, !accountDeleteServerDone else { return false }
                return false
            }
        }
        return true
    }

    var healthDistanceStatusTitle: String {
        HealthDistanceImport.statusTitle(
            isAvailable: healthKit.isAvailable,
            authorized: inviteDefaults.bool(forKey: HealthDistanceConst.authorizedDefaultsKey),
            readable: inviteDefaults.bool(forKey: HealthDistanceConst.readableDefaultsKey)
        )
    }

    func connectHealthDistance() async {
        let generation = resetGeneration
        let requested = await healthKit.requestReadAuthorization()
        guard generation == resetGeneration, !accountDeleteServerDone else { return }
        inviteDefaults.set(requested, forKey: HealthDistanceConst.authorizedDefaultsKey)
        await refreshHealthDistance()
    }

    var healthDistanceShowsSettings: Bool {
        healthDistanceStatusTitle != HealthDistanceConst.connectedTitle
    }

    func openHealthSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    private func importedWeeklyDistance(upload: Bool = true) async -> (km: Double, usedFallback: Bool) {
        let generation = resetGeneration
        let dayKeys = HealthDistanceImport.recentDayKeys()
        var walkingByDay: [String: Double] = [:]
        let source = WalkingDistanceInput.Source.healthkit
        let authorized = inviteDefaults.bool(forKey: HealthDistanceConst.authorizedDefaultsKey)
        if authorized, healthKit.isAvailable {
            var healthByDay = HealthDistanceStore.load(defaults: inviteDefaults, key: HealthDistanceConst.dailyDefaultsKey)
            var readable = false
            let notBefore = inviteDefaults.object(forKey: HealthDistanceConst.importNotBeforeKey) as? Date
            for key in dayKeys {
                let km = await healthKit.dailyWalkingDistanceKm(dayKey: key, notBefore: notBefore)
                guard generation == resetGeneration, !accountDeleteServerDone else {
                    return (0, true)
                }
                if let km {
                    healthByDay[key] = km
                    readable = true
                }
            }
            inviteDefaults.set(readable, forKey: HealthDistanceConst.readableDefaultsKey)
            if readable {
                walkingByDay = healthByDay
                HealthDistanceStore.save(healthByDay, defaults: inviteDefaults, key: HealthDistanceConst.dailyDefaultsKey)
            }
        }
        let weekKeys = HealthDistanceImport.currentWeekDayKeys(
            weekStart: HealthKitService.currentWeekStart()
        )
        let weekly = HealthDistanceImport.weeklyCreditedKm(
            dayKeys: weekKeys,
            routes: snapshot.routes,
            walkingByDay: walkingByDay
        )
        if upload, !skipsApi {
            await enqueueWalkingUpload(dayKeys: dayKeys, walkingByDay: walkingByDay, source: source)
            guard generation == resetGeneration, !accountDeleteServerDone else {
                return (weekly, walkingByDay.isEmpty)
            }
            await loadHomeSummary(period: homeBattlePeriod)
        }
        let usedFallback = walkingByDay.isEmpty
        return (weekly, usedFallback)
    }

    private var walkingUploadTask: Task<Void, Never>?
    private var walkingUploadSeq = 0

    private func enqueueWalkingUpload(
        dayKeys: [String],
        walkingByDay: [String: Double],
        source: WalkingDistanceInput.Source
    ) async {
        walkingUploadSeq += 1
        let seq = walkingUploadSeq
        let previous = walkingUploadTask
        let task = Task { [weak self] in
            await previous?.value
            guard let self, seq == self.walkingUploadSeq else { return }
            await self.uploadWalkingDistances(dayKeys: dayKeys, walkingByDay: walkingByDay, source: source)
        }
        walkingUploadTask = task
        await task.value
    }

    private func uploadWalkingDistances(
        dayKeys: [String],
        walkingByDay: [String: Double],
        source: WalkingDistanceInput.Source
    ) async {
        let generation = resetGeneration
        walkingUploadPending += 1
        defer { walkingUploadPending = max(0, walkingUploadPending - 1) }
        for key in dayKeys {
            guard generation == resetGeneration, !accountDeleteServerDone, !isResetting else { return }
            guard let km = walkingByDay[key] else { continue }
            guard !HealthDistanceImport.closedDays(defaults: inviteDefaults).contains(key) else { continue }
            do {
                _ = try await api.saveWalkingDistance(
                    recordedDate: key,
                    body: WalkingDistanceInput(distance_km: km, source: source)
                )
                guard generation == resetGeneration, !accountDeleteServerDone else { return }
            } catch {
                if (error as? ApiFault) == .weeklyResultClosed {
                    HealthDistanceImport.rememberClosedDay(key, defaults: inviteDefaults)
                    continue
                }
                if Self.stopsWalkingUpload(error) {
                    noteRemoteWriteFailure(error, generation: generation)
                    return
                }
                guard generation == resetGeneration, !accountDeleteServerDone else { return }
            }
        }
    }

    func completeOnboarding(_ input: OnboardingProfileInput) {
        guard !accountDeleteServerDone else { return }
        snapshot.profile.displayName = ProfileIdentity.normalizedDisplayName(input.displayName)
        snapshot.profile.gender = input.gender
        snapshot.profile.imageColor = input.imageColor
        snapshot.profile.imageColorManuallySet = input.imageColorManuallySet
        snapshot.profile.heightCm = BodyMetrics.clampedHeight(input.heightCm)
        snapshot.profile.weightKg = BodyMetrics.clampedWeight(input.weightKg)
        snapshot.profile.targetWeightKg = BodyMetrics.clampedWeight(input.targetWeightKg)
        snapshot.profile.monthStartWeightKg = snapshot.profile.weightKg
        snapshot.profile.residence = input.residence.normalized()
        snapshot.weightLogs = [WeightLog(weightKg: snapshot.profile.weightKg)]
        snapshot.demoSeedIDs.removeAll { id in
            !snapshot.routes.contains { $0.id.uuidString == id } && !snapshot.spots.contains { $0.id.uuidString == id }
        }
        snapshot.hasCompletedOnboarding = true
        if lastCompletedAccountDeletionGeneration != nil {
            resetGeneration += 1
        }
        selectedTab = .home
        saveProfile(includeCurrentWeight: true)
    }

    /// 削除ジョブが completed になってから端末データを消し、ウェルカムへ戻す。失敗時は何も消さない。
    func deleteAccount() async {
        await performAccountDeletion(injectedSuccess: nil, trackingGeneration: nil)
    }

    /// 削除追跡は、始めた世代のまま receipt を送る。
    private func deleteAccount(trackingGeneration: Int) async {
        await performAccountDeletion(injectedSuccess: nil, trackingGeneration: trackingGeneration)
    }

#if DEBUG
    /// テストだけが、サーバー結果を注入して端末消去を確かめる。
    func deleteAccount(apiSucceeded: Bool?) async {
        await performAccountDeletion(injectedSuccess: apiSucceeded, trackingGeneration: nil)
    }

    /// テストだけが、削除 API の応答を差し替える。
    func replaceAPIForTests(_ client: PairFitClient) {
        api = client
    }
#endif

    private func performAccountDeletion(injectedSuccess: Bool?, trackingGeneration: Int?) async {
        if let trackingGeneration, !isCurrentDeletionTracking(trackingGeneration) { return }
        guard !accountDeleteInFlight else { return }
        guard AccountDeleteModel.shouldStartDelete(
            step: accountDeleteStep,
            inFlight: accountDeleteInFlight,
            serverDone: accountDeleteServerDone
        ) || injectedSuccess != nil
        else { return }
        accountDeleteInFlight = true
        defer { accountDeleteInFlight = false }
        guard let startedGeneration = deletionGenerationToExecute(trackingGeneration: trackingGeneration) else { return }

        let succeeded: Bool
        if accountDeleteServerDone {
            succeeded = true
        } else if let injectedSuccess {
            succeeded = injectedSuccess
        } else if skipsApi {
            succeeded = true
        } else {
            do {
                try await finishServerDeletion(startedGeneration: startedGeneration)
                succeeded = true
            } catch ApiFault.deletionStillPending {
                guard isCurrentDeletionTracking(startedGeneration) else { return }
                accountDeleteStep = .confirm
                statusMessage = AccountDeleteConst.deletingMessage
                return
            } catch ApiFault.accountDeleted {
                await clearLocalDataAfterAccountDeleted(expectedGeneration: startedGeneration)
                return
            } catch is StaleAccountDeletion {
                return
            } catch ApiFault.appleAuthorizationCodeRequired {
                if !AccountDeleteModel.shouldBlockLaunchWhenAppleCodeMissing(
                    isLaunchResume: bootstrapInFlight,
                    codeAvailable: lastAppleAuthorizationCode != nil,
                    keepsStoredSnapshot: keepsStoredSnapshot
                ) {
                    guard isCurrentDeletionTracking(startedGeneration) else { return }
                    accountDeleteStep = .idle
                    deletionResumeBlocked = false
                    restoreRecordsHiddenDuringDeletionFailure()
                    return
                }
                succeeded = false
            } catch ApiFault.appleAuthorizationCodeInvalid, ApiFault.appleSubjectMismatch {
                if AccountDeleteModel.shouldDeferLaunchWhenAppleCodeRejected(
                    isLaunchResume: bootstrapInFlight,
                    keepsStoredSnapshot: keepsStoredSnapshot
                ) {
                    guard isCurrentDeletionTracking(startedGeneration) else { return }
                    accountDeleteStep = .idle
                    deletionResumeBlocked = false
                    restoreRecordsHiddenDuringDeletionFailure()
                    return
                }
                succeeded = false
            } catch {
                succeeded = false
            }
        }
        guard isCurrentDeletionTracking(startedGeneration) else { return }
        guard AccountDeleteModel.shouldClearLocalData(apiSucceeded: succeeded) else {
            accountDeleteStep = AccountDeleteModel.stepAfterAPI(succeeded: false)
            statusMessage = AccountDeleteConst.failedTitle
            restoreRecordsHiddenDuringDeletionFailure()
            return
        }
        await clearLocalDataAfterRemoteDeletion(expectedGeneration: startedGeneration)
    }

    /// 202 で受け付けたあと、GET /v1/account/deletion が completed を返すまで待つ。
    private func finishServerDeletion(startedGeneration: Int) async throws {
        try abandonIfStaleDeletion(startedGeneration)
        var receipt = AccountDeleteCredentialStore.receipt()
        if !receipt.isEmpty, !AccountDeleteModel.isWellFormedDeletionSecret(receipt) {
            AccountDeleteCredentialStore.setReceipt("")
            receipt = ""
        }
        var acceptAttempts = 0
        if receipt.isEmpty {
            do {
                receipt = try await acceptAccountDeletion(startedGeneration: startedGeneration)
                acceptAttempts = 1
            } catch ApiFault.deletionInProgress {
                try abandonIfStaleDeletion(startedGeneration)
                inviteDefaults.set(true, forKey: AccountDeleteConst.remoteFollowDefaultsKey)
                guard let resumed = try await pollDeletionStatusWithJWT(startedGeneration: startedGeneration) else {
                    return
                }
                receipt = resumed
            }
            if receipt.isEmpty {
                guard let resumed = try await pollDeletionStatusWithJWT(startedGeneration: startedGeneration) else {
                    return
                }
                receipt = resumed
            }
        }
        var pollAttempts = 0
        var lastStatus = ""
        while AccountDeleteModel.shouldKeepPolling(attempt: pollAttempts) {
            try abandonIfStaleDeletion(startedGeneration)
            pollAttempts += 1
            let job: AccountDeletionJob
            do {
                job = try await api.getAccountDeletion(receipt: receipt)
            } catch ApiFault.badStatus(ApiConst.notFoundStatus) {
                receipt = try await reacceptAccountDeletion(attempts: &acceptAttempts, startedGeneration: startedGeneration)
                continue
            } catch ApiFault.badStatus(ApiConst.unauthorizedStatus) {
                receipt = try await reacceptAccountDeletion(attempts: &acceptAttempts, startedGeneration: startedGeneration)
                continue
            } catch ApiFault.accountDeleted {
                try abandonIfStaleDeletion(startedGeneration)
                return
            }
            try abandonIfStaleDeletion(startedGeneration)
            if AccountDeleteModel.shouldClearLocalData(deletionStatus: job.status) {
                return
            }
            if AccountDeleteModel.isFailed(deletionStatus: job.status) {
                let resumed = try await resumeFailedAccountDeletion(attempts: &acceptAttempts, startedGeneration: startedGeneration)
                if resumed.receipt.isEmpty {
                    guard let jwtReceipt = try await pollDeletionStatusWithJWT(startedGeneration: startedGeneration) else {
                        return
                    }
                    receipt = jwtReceipt
                } else {
                    receipt = resumed.receipt
                }
                continue
            }
            guard AccountDeleteModel.isPending(deletionStatus: job.status) else {
                throw ApiFault.badBody
            }
            lastStatus = job.status
            try await Task.sleep(nanoseconds: AccountDeleteConst.pollIntervalNanoseconds)
        }
        if AccountDeleteModel.shouldKeepDeletionPendingAfterPollTimeout(deletionStatus: lastStatus) {
            throw ApiFault.deletionStillPending
        }
        throw ApiFault.badBody
    }

    private func reacceptAccountDeletion(attempts: inout Int, startedGeneration: Int) async throws -> String {
        try abandonIfStaleDeletion(startedGeneration)
        guard AccountDeleteModel.shouldReaccept(attempt: attempts) else {
            throw ApiFault.badBody
        }
        attempts += 1
        try await Task.sleep(nanoseconds: AccountDeleteConst.pollIntervalNanoseconds)
        return try await acceptAccountDeletion(startedGeneration: startedGeneration)
    }

    private func acceptAccountDeletion(startedGeneration: Int) async throws -> String {
        try abandonIfStaleDeletion(startedGeneration)
        var requestKey = AccountDeleteCredentialStore.requestKey()
        if requestKey.isEmpty {
            requestKey = UUID().uuidString
            try abandonIfStaleDeletion(startedGeneration)
            guard AccountDeleteCredentialStore.setRequestKey(requestKey) else { throw ApiFault.badBody }
        }
        let job: AccountDeletionJob
        let appleCode = await currentAppleAuthorizationCode()
        try abandonIfStaleDeletion(startedGeneration)
        do {
            job = try await api.requestAccountDeletion(requestKey: requestKey, appleAuthorizationCode: appleCode)
        } catch ApiFault.badStatus(ApiConst.unauthorizedStatus) {
            try abandonIfStaleDeletion(startedGeneration)
            job = try await api.requestAccountDeletion(
                requestKey: requestKey,
                includeAuthorization: false,
                appleAuthorizationCode: appleCode
            )
        }
        try abandonIfStaleDeletion(startedGeneration)
        if AccountDeleteModel.isFailed(deletionStatus: job.status) {
            inviteDefaults.removeObject(forKey: AccountDeleteConst.sawDeletionJobDefaultsKey)
            throw ApiFault.badBody
        }
        guard let receipt = job.deletion_receipt,
              AccountDeleteModel.shouldStoreDeletionReceipt(httpStatus: ApiConst.acceptedStatus, receipt: receipt)
        else { return "" }
        try abandonIfStaleDeletion(startedGeneration)
        guard AccountDeleteCredentialStore.setReceipt(receipt) else { throw ApiFault.badBody }
        if AccountDeleteModel.shouldClearLocalData(deletionStatus: job.status) {
            return receipt
        }
        guard AccountDeleteModel.isPending(deletionStatus: job.status) else {
            throw ApiFault.badBody
        }
        return receipt
    }

    /// 開始後に中断した削除は、同じ再試行キーで DELETE を送り直して再開する。
    private func resumeFailedAccountDeletion(attempts: inout Int, startedGeneration: Int) async throws -> (receipt: String, status: String) {
        try abandonIfStaleDeletion(startedGeneration)
        guard AccountDeleteModel.shouldReaccept(attempt: attempts) else {
            throw ApiFault.badBody
        }
        attempts += 1
        try await Task.sleep(nanoseconds: AccountDeleteConst.pollIntervalNanoseconds)
        try abandonIfStaleDeletion(startedGeneration)
        let requestKey = AccountDeleteCredentialStore.requestKey()
        guard !requestKey.isEmpty else { throw ApiFault.badBody }
        let job: AccountDeletionJob
        let appleCode = await currentAppleAuthorizationCode()
        try abandonIfStaleDeletion(startedGeneration)
        do {
            job = try await api.requestAccountDeletion(requestKey: requestKey, appleAuthorizationCode: appleCode)
        } catch ApiFault.badStatus(ApiConst.unauthorizedStatus) {
            try abandonIfStaleDeletion(startedGeneration)
            job = try await api.requestAccountDeletion(
                requestKey: requestKey,
                includeAuthorization: false,
                appleAuthorizationCode: appleCode
            )
        }
        try abandonIfStaleDeletion(startedGeneration)
        if AccountDeleteModel.isFailed(deletionStatus: job.status) {
            inviteDefaults.removeObject(forKey: AccountDeleteConst.sawDeletionJobDefaultsKey)
            throw ApiFault.badBody
        }
        if let receipt = job.deletion_receipt,
           AccountDeleteModel.shouldStoreDeletionReceipt(httpStatus: ApiConst.acceptedStatus, receipt: receipt) {
            try abandonIfStaleDeletion(startedGeneration)
            guard AccountDeleteCredentialStore.setReceipt(receipt) else { throw ApiFault.badBody }
            return (receipt, job.status)
        }
        let saved = AccountDeleteCredentialStore.receipt()
        guard AccountDeleteModel.isWellFormedDeletionSecret(saved) else { return ("", job.status) }
        return (saved, job.status)
    }

    func noteRemoteWriteFailure(
        _ error: Swift.Error,
        fallback: String = ApiConst.saveFailed,
        generation: Int? = nil
    ) {
        if (error as? ApiFault) == .accountDeleted {
            let startedGeneration = generation ?? resetGeneration
            Task {
                await clearLocalDataAfterAccountDeleted(expectedGeneration: startedGeneration)
                // 再登録後の遅延タスクでは再開状態を触らない。消去失敗で登録状態が残ったときは再試行画面へ進める。
                guard !shouldSkipStaleAccountDeletionClear(startedGeneration) else { return }
                let staleAfterReonboard = startedGeneration != resetGeneration
                    && snapshot.hasCompletedOnboarding
                    && !accountDeleteServerDone
                guard !staleAfterReonboard else { return }
                noteDeletionResumeLaunchState()
            }
            return
        }
        if (error as? ApiFault) == .deletionInProgress {
            let startedGeneration = generation ?? resetGeneration
            if shouldSkipStaleAccountDeletionClear(startedGeneration) { return }
            guard startedGeneration == resetGeneration || resetAllowsStaleGeneration else { return }
            statusMessage = AccountDeleteConst.deletingMessage
            deletionTrackingGenerations.append(startedGeneration)
            Task {
                guard !shouldSkipStaleAccountDeletionClear(startedGeneration),
                      isCurrentDeletionTracking(startedGeneration) else {
                    self.finishDeletionTracking(startedGeneration)
                    return
                }
                await resumeAccountDeletionIfNeeded(startedGeneration: startedGeneration)
                self.finishDeletionTracking(startedGeneration)
                if accountDeleteStep == .confirm || accountDeleteInFlight { return }
                guard isCurrentDeletionTracking(startedGeneration) else { return }
                if !accountDeleteServerDone, snapshot.hasCompletedOnboarding, !isResetting {
                    restoreRecordsHiddenDuringDeletionFailure()
                }
            }
            return
        }
        statusMessage = fallback
    }

    var hasAccountDeletionCredentials: Bool {
        AccountDeleteModel.shouldResume(
            receipt: AccountDeleteCredentialStore.receipt(),
            requestKey: AccountDeleteCredentialStore.requestKey(),
            serverDone: accountDeleteServerDone
        )
    }

    func resumeAccountDeletionIfNeeded(startedGeneration: Int? = nil) async {
        let generation = startedGeneration ?? resetGeneration
        guard isCurrentDeletionTracking(generation) else { return }
        while accountDeleteInFlight {
            guard isCurrentDeletionTracking(generation) else { return }
            try? await Task.sleep(nanoseconds: AccountDeleteConst.pollIntervalNanoseconds)
        }
        guard isCurrentDeletionTracking(generation) else { return }
        guard !accountDeleteInFlight else {
            await resumeAccountDeletionIfNeeded(startedGeneration: generation)
            return
        }
        accountDeleteStep = .confirm
        await resumeDeletionWork(startedGeneration: generation)
    }

    /// receipt がまだない別端末の削除追跡では、再試行キーが残っていても JWT 照会へ進む。
    private func resumeDeletionWork(startedGeneration: Int? = nil) async {
        let generation = startedGeneration ?? resetGeneration
        guard isCurrentDeletionTracking(generation) else { return }
        if accountDeleteServerDone {
            accountDeleteStep = .confirm
            await deleteAccount(trackingGeneration: generation)
            return
        }
        let receipt = AccountDeleteCredentialStore.receipt()
        guard isCurrentDeletionTracking(generation) else { return }
        if AccountDeleteModel.shouldFollowRemoteDeletion(
            remoteFollow: inviteDefaults.bool(forKey: AccountDeleteConst.remoteFollowDefaultsKey),
            receipt: receipt,
            serverDone: accountDeleteServerDone
        ) {
            await followDeletionStartedElsewhere(trackingGeneration: generation)
            return
        }
        if hasAccountDeletionCredentials {
            await deleteAccount(trackingGeneration: generation)
            return
        }
        await followDeletionStartedElsewhere(trackingGeneration: generation)
    }

    /// 削除の再開が終わっていない起動では、ホームへ進まず再試行を出す。
    func noteDeletionResumeLaunchState() {
        if AccountDeleteModel.shouldContinueBootstrapAfterPendingTimeout(
            isLaunchResume: bootstrapInFlight,
            step: accountDeleteStep,
            statusMessage: statusMessage
        ) {
            deletionResumeBlocked = false
            return
        }
        if AccountDeleteModel.shouldBlockLaunchUntilDeletionFinishes(step: accountDeleteStep) {
            deletionResumeBlocked = true
            if statusMessage == nil || statusMessage?.isEmpty == true {
                statusMessage = AccountDeleteConst.failedTitle
            }
            return
        }
        deletionResumeBlocked = false
    }

    /// 保存データを読めず、削除の再開も終わらなかったときは、未読の JSON を上書きしない。
    func noteDeletionResumeAfterLoadFailure() {
        if AccountDeleteModel.shouldProtectUnreadSnapshot(
            deletionFinished: accountDeleteStep == .idle && !accountDeleteServerDone
        ) {
            keepsStoredSnapshot = true
            if accountDeleteStep == .failed {
                statusMessage = AccountDeleteConst.failedTitle
            } else {
                statusMessage = AccountDeleteConst.deletingMessage
            }
            return
        }
        keepsStoredSnapshot = false
    }

    /// 別の端末で始まった削除を、保存済みの receipt がなくても JWT で照会する。
    private func followDeletionStartedElsewhere(trackingGeneration: Int? = nil) async {
        if let trackingGeneration, !isCurrentDeletionTracking(trackingGeneration) { return }
        guard !skipsApi else { return }
        guard !accountDeleteInFlight else { return }
        inviteDefaults.set(true, forKey: AccountDeleteConst.remoteFollowDefaultsKey)
        accountDeleteInFlight = true
        defer { accountDeleteInFlight = false }
        guard let startedGeneration = deletionGenerationToExecute(trackingGeneration: trackingGeneration) else { return }
        accountDeleteStep = .confirm
        do {
            _ = try await acceptAccountDeletion(startedGeneration: startedGeneration)
        } catch ApiFault.accountDeleted {
            await clearLocalDataAfterAccountDeleted(expectedGeneration: startedGeneration)
            return
        } catch is StaleAccountDeletion {
            return
        } catch ApiFault.appleAuthorizationCodeRequired {
            if !AccountDeleteModel.shouldBlockLaunchWhenAppleCodeMissing(
                isLaunchResume: bootstrapInFlight,
                codeAvailable: lastAppleAuthorizationCode != nil,
                keepsStoredSnapshot: keepsStoredSnapshot
            ) {
                guard isCurrentDeletionTracking(startedGeneration) else { return }
                accountDeleteStep = .idle
                deletionResumeBlocked = false
                restoreRecordsHiddenDuringDeletionFailure()
                return
            }
        } catch ApiFault.appleAuthorizationCodeInvalid, ApiFault.appleSubjectMismatch {
            if AccountDeleteModel.shouldDeferLaunchWhenAppleCodeRejected(
                isLaunchResume: bootstrapInFlight,
                keepsStoredSnapshot: keepsStoredSnapshot
            ) {
                guard isCurrentDeletionTracking(startedGeneration) else { return }
                accountDeleteStep = .idle
                deletionResumeBlocked = false
                restoreRecordsHiddenDuringDeletionFailure()
                return
            }
        } catch {
            // receipt を取り戻せないときは、JWT だけで状態を照会する。
        }
        if !(AccountDeleteCredentialStore.receipt()).isEmpty {
            do {
                try await finishServerDeletion(startedGeneration: startedGeneration)
                await clearLocalDataAfterRemoteDeletion(expectedGeneration: startedGeneration)
            } catch ApiFault.deletionStillPending {
                guard isCurrentDeletionTracking(startedGeneration) else { return }
                accountDeleteStep = .confirm
                statusMessage = AccountDeleteConst.deletingMessage
            } catch ApiFault.accountDeleted {
                await clearLocalDataAfterAccountDeleted(expectedGeneration: startedGeneration)
            } catch is StaleAccountDeletion {
                return
            } catch ApiFault.appleAuthorizationCodeInvalid, ApiFault.appleSubjectMismatch {
                guard isCurrentDeletionTracking(startedGeneration) else { return }
                if AccountDeleteModel.shouldDeferLaunchWhenAppleCodeRejected(
                    isLaunchResume: bootstrapInFlight,
                    keepsStoredSnapshot: keepsStoredSnapshot
                ) {
                    accountDeleteStep = .idle
                    deletionResumeBlocked = false
                    restoreRecordsHiddenDuringDeletionFailure()
                    return
                }
                accountDeleteStep = .failed
                statusMessage = AccountDeleteConst.failedTitle
                restoreRecordsHiddenDuringDeletionFailure()
            } catch {
                guard isCurrentDeletionTracking(startedGeneration) else { return }
                accountDeleteStep = .failed
                statusMessage = AccountDeleteConst.failedTitle
                restoreRecordsHiddenDuringDeletionFailure()
            }
            return
        }
        var pollAttempts = 0
        var lastStatus = ""
        var sawDeletionJob = inviteDefaults.bool(forKey: AccountDeleteConst.sawDeletionJobDefaultsKey)
        while AccountDeleteModel.shouldKeepPolling(attempt: pollAttempts) {
            if shouldSkipStaleAccountDeletionClear(startedGeneration) { return }
            pollAttempts += 1
            do {
                let job = try await api.getAccountDeletion(receipt: "")
                if shouldSkipStaleAccountDeletionClear(startedGeneration) { return }
                if AccountDeleteModel.shouldClearLocalData(deletionStatus: job.status) {
                    await clearLocalDataAfterRemoteDeletion(expectedGeneration: startedGeneration)
                    return
                }
                if AccountDeleteModel.isFailed(deletionStatus: job.status) {
                    guard isCurrentDeletionTracking(startedGeneration) else { return }
                    sawDeletionJob = false
                    inviteDefaults.removeObject(forKey: AccountDeleteConst.sawDeletionJobDefaultsKey)
                    accountDeleteStep = .failed
                    statusMessage = AccountDeleteConst.failedTitle
                    restoreRecordsHiddenDuringDeletionFailure()
                    return
                }
                if AccountDeleteModel.isPending(deletionStatus: job.status) {
                    sawDeletionJob = true
                    inviteDefaults.set(true, forKey: AccountDeleteConst.sawDeletionJobDefaultsKey)
                }
                guard AccountDeleteModel.isPending(deletionStatus: job.status) else {
                    guard isCurrentDeletionTracking(startedGeneration) else { return }
                    accountDeleteStep = .failed
                    statusMessage = AccountDeleteConst.failedTitle
                    restoreRecordsHiddenDuringDeletionFailure()
                    return
                }
                lastStatus = job.status
            } catch ApiFault.accountDeleted {
                await clearLocalDataAfterAccountDeleted(expectedGeneration: startedGeneration)
                return
            } catch ApiFault.badStatus(ApiConst.unauthorizedStatus) {
                guard isCurrentDeletionTracking(startedGeneration) else { return }
                accountDeleteStep = .failed
                statusMessage = AccountDeleteConst.failedTitle
                restoreRecordsHiddenDuringDeletionFailure()
                return
            } catch {
                guard isCurrentDeletionTracking(startedGeneration) else { return }
                if AccountDeleteModel.shouldClearLocalDataAfterUnauthorized() {
                    await clearLocalDataAfterRemoteDeletion(expectedGeneration: startedGeneration)
                    return
                }
                accountDeleteStep = .failed
                statusMessage = AccountDeleteConst.failedTitle
                restoreRecordsHiddenDuringDeletionFailure()
                return
            }
            try? await Task.sleep(nanoseconds: AccountDeleteConst.pollIntervalNanoseconds)
        }
        guard isCurrentDeletionTracking(startedGeneration) else { return }
        if AccountDeleteModel.shouldKeepDeletionPendingAfterPollTimeout(deletionStatus: lastStatus) {
            accountDeleteStep = .confirm
            statusMessage = AccountDeleteConst.deletingMessage
            return
        }
        accountDeleteStep = .failed
        statusMessage = AccountDeleteConst.failedTitle
        restoreRecordsHiddenDuringDeletionFailure()
    }

    /// 削除済みアカウントの応答では、端末データを消す。
    func clearLocalDataAfterAccountDeleted(expectedGeneration: Int? = nil) async {
        guard AccountDeleteModel.shouldClearLocalDataAfterAccountDeleted() else { return }
        if shouldSkipStaleAccountDeletionClear(expectedGeneration) { return }
        await clearLocalDataAfterRemoteDeletion(expectedGeneration: expectedGeneration)
    }

    /// 再登録後の古い削除完了では消さない。リセットで世代が変わっても、登録状態が残っていれば消す。
    func shouldSkipStaleAccountDeletionClear(_ expectedGeneration: Int?) -> Bool {
        guard let expectedGeneration, expectedGeneration != resetGeneration else { return false }
        if let cleared = lastCompletedAccountDeletionGeneration,
           expectedGeneration <= cleared,
           snapshot.hasCompletedOnboarding {
            return true
        }
        return !snapshot.hasCompletedOnboarding
    }


    private func clearLocalDataAfterRemoteDeletion(expectedGeneration: Int? = nil) async {
        if let remoteDeletionClearTask {
            await remoteDeletionClearTask.value
            return
        }
        if shouldSkipStaleAccountDeletionClear(expectedGeneration) { return }
        let task = Task { await self.performRemoteDeletionClear() }
        remoteDeletionClearTask = task
        await task.value
        remoteDeletionClearTask = nil
    }

    private func performRemoteDeletionClear() async {
        accountDeleteServerDone = true
        inviteDefaults.set(true, forKey: AccountDeleteConst.serverDoneDefaultsKey)
        invalidateAccountWork()
        let cleared = await clearAccountLocalData()
        guard cleared else {
            accountDeleteStep = .failed
            statusMessage = AccountDeleteConst.failedTitle
            return
        }
        guard AccountDeleteCredentialStore.clear() else {
            accountDeleteStep = .failed
            statusMessage = AccountDeleteConst.failedTitle
            deletionResumeBlocked = true
            return
        }
        inviteDefaults.removeObject(forKey: AccountDeleteConst.serverDoneDefaultsKey)
        inviteDefaults.removeObject(forKey: AccountDeleteConst.remoteFollowDefaultsKey)
        inviteDefaults.removeObject(forKey: AccountDeleteConst.sawDeletionJobDefaultsKey)
        accountDeleteServerDone = false
        deletionResumeBlocked = false
        accountDeleteStep = AccountDeleteModel.stepAfterAPI(succeeded: true)
        resetGeneration += 1
        lastCompletedAccountDeletionGeneration = resetGeneration
        clearPendingDeletionRestores()
        clearWeightDayGeneration()
        lastHealthWeeklyKm = nil
        lastHealthFallback = true
        hiddenWalkRemoteIDs = []
        hiddenSpotRemoteIDs = []
        hiddenWeightDays = []
    }

    private struct StaleAccountDeletion: Swift.Error {}

    private func abandonIfStaleDeletion(_ startedGeneration: Int) throws {
        if shouldSkipStaleAccountDeletionClear(startedGeneration) {
            throw StaleAccountDeletion()
        }
    }

    /// receipt がないときは JWT だけで削除ジョブの完了を待つ。再開で receipt を得たら、その receipt を返す。
    private func pollDeletionStatusWithJWT(startedGeneration: Int) async throws -> String? {
        var pollAttempts = 0
        var lastStatus = ""
        var sawDeletionJob = inviteDefaults.bool(forKey: AccountDeleteConst.sawDeletionJobDefaultsKey)
        while AccountDeleteModel.shouldKeepPolling(attempt: pollAttempts) {
            try abandonIfStaleDeletion(startedGeneration)
            pollAttempts += 1
            let job: AccountDeletionJob
            do {
                job = try await api.getAccountDeletion(receipt: "")
            } catch ApiFault.accountDeleted {
                try abandonIfStaleDeletion(startedGeneration)
                return nil
            } catch ApiFault.badStatus(ApiConst.unauthorizedStatus) {
                throw ApiFault.badStatus(ApiConst.unauthorizedStatus)
            }
            try abandonIfStaleDeletion(startedGeneration)
            if AccountDeleteModel.shouldClearLocalData(deletionStatus: job.status) {
                return nil
            }
            if AccountDeleteModel.isFailed(deletionStatus: job.status) {
                sawDeletionJob = false
                inviteDefaults.removeObject(forKey: AccountDeleteConst.sawDeletionJobDefaultsKey)
                var attempts = 0
                let resumed = try await resumeFailedAccountDeletion(attempts: &attempts, startedGeneration: startedGeneration)
                if resumed.receipt.isEmpty {
                    if AccountDeleteModel.isPending(deletionStatus: resumed.status) {
                        lastStatus = resumed.status
                    }
                    continue
                }
                return resumed.receipt
            }
            if AccountDeleteModel.isPending(deletionStatus: job.status) {
                sawDeletionJob = true
                inviteDefaults.set(true, forKey: AccountDeleteConst.sawDeletionJobDefaultsKey)
            }
            guard AccountDeleteModel.isPending(deletionStatus: job.status) else {
                throw ApiFault.badBody
            }
            lastStatus = job.status
            try await Task.sleep(nanoseconds: AccountDeleteConst.pollIntervalNanoseconds)
        }
        if AccountDeleteModel.shouldKeepDeletionPendingAfterPollTimeout(deletionStatus: lastStatus) {
            throw ApiFault.deletionStillPending
        }
        throw ApiFault.badBody
    }

    private func currentAppleAuthorizationCode() async -> String? {
        let code = (await appleAuthorizationCodeProvider())?.trimmingCharacters(in: .whitespacesAndNewlines)
        lastAppleAuthorizationCode = (code?.isEmpty == false) ? code : nil
        return lastAppleAuthorizationCode
    }

    /// 画面からの削除は実行時の世代を使う。リセット前から続く追跡は、始めた世代のまま送る直前まで確かめる。
    private func deletionGenerationToExecute(trackingGeneration: Int?) -> Int? {
        let generationBefore = resetGeneration
        if let trackingGeneration {
            guard isCurrentDeletionTracking(trackingGeneration) else { return nil }
            if trackingGeneration != generationBefore {
                if !isResetting {
                    invalidateInFlightAccountWork()
                }
                guard isCurrentDeletionTracking(trackingGeneration) else { return nil }
                return trackingGeneration
            }
        }
        if !isResetting {
            invalidateInFlightAccountWork()
        }
        return resetGeneration
    }

    private func invalidateInFlightAccountWork() {
        resetGeneration += 1
        resetAllowsStaleGeneration = false
        isResetting = false
        profileSaveTask?.cancel()
        courseSelectTask?.cancel()
        weightSyncTasks.values.forEach { $0.cancel() }
        weightSyncTasks = [:]
        pendingWeightDays = [:]
    }

    private func invalidateAccountWork() {
        resetGeneration += 1
        resetAllowsStaleGeneration = false
        isResetting = false
        profileEditID += 1
        homeLoadID += 1
        pairFetchID += 1
        walkListFetchID += 1
        spotListFetchID += 1
        travelFetchID += 1
        inviteIssueID += 1
        profileSaveTask?.cancel()
        profileSaveTask = nil
        courseSelectTask?.cancel()
        courseSelectTask = nil
        weightSyncTasks.values.forEach { $0.cancel() }
        weightSyncTasks = [:]
        pendingWeightDays = [:]
        hiddenWeightDays = []
        tracker.discard()
        mapWalkID = [:]
        mapSpotID = [:]
        creatingWalkIDs = []
        creatingSpotIDs = []
        deletingWalkIDs = []
        deletingSpotIDs = []
        deletedWhileCreating = []
        deletedWhileCreatingSpots = []
        ApiId.reset()
    }

    private func clearAccountLocalData() async -> Bool {
        notificationSettings = .off
        NotificationSettingsStore.save(.off, defaults: inviteDefaults)
        notificationApplySeq += 1
        let applyID = notificationApplySeq
        _ = await enqueueNotificationApply(
            .off,
            applyID: applyID,
            requestPermission: false
        )
        do {
            try photoStore.removeAllStoredPhotos()
            LocalInviteStore.clear(defaults: inviteDefaults)
            let fresh = CoupleSnapshot.clearedAfterAccountDeletion
            try await sync.clearStoredSnapshot()
            try await sync.saveSnapshot(fresh)
            pendingInviteCode = nil
            inviteCode = nil
            inviteExpiresAt = nil
            shouldOpenPartnerLink = false
            pairStatus = .none
            pairStatusReady = false
            homeScreen = nil
            shareURL = nil
            snapshot = fresh
            selectedTab = .home
            weeklyResultTitle = nil
            weeklyResultDetail = nil
            inviteDefaults.removeObject(forKey: WeeklyResultConst.shownWeekDefaultsKey)
            pendingWeeklyResultWeek = nil
            inviteDefaults.removeObject(forKey: WeeklyResultConst.previousMineDefaultsKey)
            inviteDefaults.removeObject(forKey: WeeklyResultConst.previousPartnerDefaultsKey)
            inviteDefaults.removeObject(forKey: WeeklyResultConst.storedWeekDefaultsKey)
            HealthDistanceStore.clear(defaults: inviteDefaults)
            await stopHealthBackgroundDelivery()
            inviteDefaults.set(Date(), forKey: HealthDistanceConst.importNotBeforeKey)
            return true
        } catch {
            statusMessage = AccountDeleteConst.failedTitle
            return false
        }
    }

    @discardableResult
    func persist() async -> Bool {
        if keepsStoredSnapshot || accountDeleteServerDone { return false }
        let generation = resetGeneration
        guard generation == resetGeneration else { return false }
        snapshot.remoteUUIDs = ApiId.exported()
        do {
            try await sync.saveSnapshot(snapshot)
            guard AccountDeleteModel.shouldRewriteSnapshot(generationMatches: generation == resetGeneration) else { return false }
            return true
        } catch {
            guard AccountDeleteModel.shouldRewriteSnapshot(generationMatches: generation == resetGeneration) else { return false }
            statusMessage = "保存に失敗しました"
            return false
        }
    }

    func updateDisplayName(_ name: String) {
        guard !keepsStoredSnapshot else { return }
        snapshot.profile.displayName = ProfileIdentity.normalizedDisplayName(name)
        saveProfile()
    }

    func updateResidence(_ area: ResidenceArea) {
        guard !keepsStoredSnapshot else { return }
        snapshot.profile.residence = area.normalized()
        saveProfile()
    }

    func updateGender(_ gender: Gender) {
        guard !keepsStoredSnapshot else { return }
        snapshot.profile.applyGender(gender)
        saveProfile()
    }

    func updateImageColor(_ color: ImageColor) {
        guard !keepsStoredSnapshot else { return }
        snapshot.profile.selectImageColor(color)
        saveProfile()
    }

    func updateHeight(_ cm: Double) {
        guard !keepsStoredSnapshot else { return }
        snapshot.profile.heightCm = BodyMetrics.clampedHeight(cm)
        saveProfile()
    }

    func updateWeight(_ kg: Double) {
        guard !keepsStoredSnapshot else { return }
        snapshot.profile.weightKg = BodyMetrics.clampedWeight(kg)
        saveProfile()
    }

    func updateTargetWeight(_ kg: Double) {
        guard !keepsStoredSnapshot else { return }
        snapshot.profile.targetWeightKg = BodyMetrics.clampedWeight(kg)
        saveProfile()
    }

    func nudgeWeight(_ delta: Double) {
        updateWeight(snapshot.profile.weightKg + delta)
    }

    func recordWeight(_ kg: Double) {
        guard !keepsStoredSnapshot else { return }
        guard !isResetting else {
            statusMessage = ApiConst.saveFailed
            return
        }
        let weight = BodyMetrics.clampedWeight(kg)
        let recordedAt = Date()
        let day = ApiTime.day(recordedAt)
        applyRecordedWeight(weight, at: recordedAt)
        weightDayGeneration[day, default: 0] += 1
        persistWeightDayGeneration()
        if skipsApi { return }
        hiddenWeightDays.remove(day)
        let generation = resetGeneration
        enqueueWeightSync(day) {
            do {
                _ = try await self.api.saveWeight(body: WeightInput(recorded_date: day, weight_kg: weight))
            } catch {
                if (error as? ApiFault) == .accountDeleted {
                    self.noteRemoteWriteFailure(error, generation: generation)
                    return
                }
                guard generation == self.resetGeneration, !self.accountDeleteServerDone, !Task.isCancelled else { return }
                self.noteRemoteWriteFailure(error, generation: generation)
            }
        }
    }

    func deleteWeight(_ log: WeightLog) {
        guard !isResetting else {
            statusMessage = ApiConst.deleteFailed
            return
        }
        if skipsApi {
            snapshot.weightLogs.removeAll { $0.id == log.id }
            refreshWeightFromLogs()
            Task { await persist() }
            return
        }
        let day = ApiTime.day(log.date)
        guard snapshot.weightLogs.contains(where: { $0.id == log.id }) else { return }
        weightDayGeneration[day, default: 0] += 1
        persistWeightDayGeneration()
        let dayGeneration = weightDayGeneration[day, default: 0]
        snapshot.weightLogs.removeAll { $0.id == log.id }
        refreshWeightFromLogs()
        Task { await persist() }
        hiddenWeightDays.insert(day)
        rememberWeightHiddenForDeletion(log, day: day)
        let generation = resetGeneration
        enqueueWeightSync(day) {
            guard self.shouldRestoreFailedDeletion(startedGeneration: generation), !Task.isCancelled else { return }
            do {
                try await self.api.deleteWeight(recordedDate: day)
                self.forgetWeightHiddenForDeletion(day: day, logID: log.id, dayGeneration: dayGeneration)
            } catch {
                if (error as? ApiFault) == .accountDeleted {
                    self.noteRemoteWriteFailure(error, fallback: ApiConst.deleteFailed, generation: generation)
                    return
                }
                if (error as? ApiFault) == .deletionInProgress {
                    self.noteRemoteWriteFailure(error, fallback: ApiConst.deleteFailed, generation: generation)
                    return
                }
                guard self.shouldRestoreFailedDeletion(startedGeneration: generation), !Task.isCancelled else { return }
                self.forgetWeightHiddenForDeletion(day: day, logID: log.id, dayGeneration: dayGeneration)
                self.restoreDeletedWeightIfIdle(log, day: day)
            }
        }
    }

    func restoreDeletedWeightIfIdle(_ log: WeightLog, day: String) {
        guard AccountDeleteModel.shouldRestoreDeletedRecord(
            generationMatches: true,
            serverDone: accountDeleteServerDone
        ) else { return }
        guard (pendingWeightDays[day] ?? 0) <= 1 else { return }
        hiddenWeightDays.remove(day)
        restoreWeightAfterDeleteFailure(log)
    }

    func restoreWeightAfterDeleteFailure(_ log: WeightLog) {
        if let index = snapshot.weightLogs.firstIndex(where: { Calendar.current.isDate($0.date, inSameDayAs: log.date) }) {
            snapshot.weightLogs[index] = log
        } else {
            snapshot.weightLogs.insert(log, at: 0)
        }
        refreshWeightFromLogs()
        statusMessage = ApiConst.deleteFailed
        Task { await persist() }
    }

    private func enqueueWeightSync(_ day: String, _ work: @escaping () async -> Void) {
        pendingWeightDays[day, default: 0] += 1
        let previous = weightSyncTasks[day]
        let generation = resetGeneration
        weightSyncTasks[day] = Task {
            await previous?.value
            if self.shouldSkipStaleAccountDeletionClear(generation) { return }
            guard !Task.isCancelled else { return }
            if !self.accountDeleteServerDone, self.canContinueAfterGenerationChange(generation) {
                await work()
            }
            if self.shouldSkipStaleAccountDeletionClear(generation) { return }
            guard !Task.isCancelled else { return }
            let left = (self.pendingWeightDays[day] ?? 1) - 1
            if left <= 0 {
                self.pendingWeightDays[day] = nil
            } else {
                self.pendingWeightDays[day] = left
            }
        }
    }

    func refreshWeightFromLogs() {
        let ordered = snapshot.weightLogs.sorted { $0.date > $1.date }
        guard let latest = ordered.first else {
            snapshot.profile.monthStartWeightKg = snapshot.profile.weightKg
            return
        }
        snapshot.profile.weightKg = latest.weightKg
        let monthLogs = ordered.filter { Calendar.current.isDate($0.date, equalTo: latest.date, toGranularity: .month) }
        snapshot.profile.monthStartWeightKg = (monthLogs.last ?? latest).weightKg
    }

    func applyRecordedWeight(_ weight: Double, at date: Date = Date()) {
        snapshot.profile.weightKg = weight
        if let index = snapshot.weightLogs.firstIndex(where: { Calendar.current.isDate($0.date, inSameDayAs: date) }) {
            snapshot.weightLogs[index].weightKg = weight
            snapshot.weightLogs[index].date = date
            snapshot.forgetDemoSeed(snapshot.weightLogs[index].id)
        } else {
            snapshot.weightLogs.insert(WeightLog(date: date, weightKg: weight), at: 0)
        }
        statusMessage = "体重 \(PrivacySharing.formatKg(weight)) を記録しました"
        Task { await persist() }
    }

    func logWeightNow() {
        recordWeight(snapshot.profile.weightKg)
    }

    func sendCheer(emoji: String, label: String) {
        let stamp = CheerStamp(emoji: emoji, label: label, fromMe: true)
        snapshot.stamps.insert(stamp, at: 0)
        let generation = resetGeneration
        Task {
            guard generation == self.resetGeneration, !self.accountDeleteServerDone else { return }
            try? await sync.sendCheer(stamp)
            guard generation == self.resetGeneration, !self.accountDeleteServerDone else { return }
            await persist()
        }
    }

    func saveRoute(_ route: WalkRoute) {
        guard !keepsStoredSnapshot else { return }
        guard !isResetting else {
            statusMessage = ApiConst.saveFailed
            return
        }
        if snapshot.routes.contains(where: { $0.id == route.id }) {
            return
        }

        var credited = route
        if credited.spotIDs.isEmpty {
            credited.spotIDs = linkedSpotIDs(for: credited)
        }
        if credited.appliedJourneyCourseID == nil, credited.distanceKm > 0 {
            snapshot.journey.addToActiveCourses(credited.distanceKm)
            credited.appliedJourneyCourseID = snapshot.journey.selectedCourseID
            credited.appliedJourneyCourseIDs = snapshot.journey.activeCourses
        }
        snapshot.routes.insert(credited, at: 0)
        noteWalkChange()
        snapshot.myMonthlyDistanceKm = PrivacySharing.roundedTenth(snapshot.myMonthlyDistanceKm + credited.distanceKm)
        snapshot.myLifetimeDistanceKm = PrivacySharing.roundedTenth(snapshot.myLifetimeDistanceKm + credited.distanceKm)
        if snapshot.usedHealthKitFallback, credited.startedAt >= HealthKitService.currentWeekStart() {
            snapshot.myWeeklyDistanceKm = PrivacySharing.roundedTenth(snapshot.myWeeklyDistanceKm + credited.distanceKm)
        }
        creatingWalkIDs.insert(credited.id)
        let generation = resetGeneration
        Task {
            await persist()
            guard generation == resetGeneration, !accountDeleteServerDone else {
                creatingWalkIDs.remove(credited.id)
                deletedWhileCreating.remove(credited.id)
                return
            }
            guard !skipsApi else {
                creatingWalkIDs.remove(credited.id)
                return
            }
            await waitForSpotCreates(credited.spotIDs)
            guard generation == resetGeneration, !accountDeleteServerDone else {
                creatingWalkIDs.remove(credited.id)
                deletedWhileCreating.remove(credited.id)
                return
            }
            if HealthDistanceImport.closedWalks(defaults: inviteDefaults).contains(credited.id.uuidString) {
                creatingWalkIDs.remove(credited.id)
                return
            }
            let latest = snapshot.routes.first(where: { $0.id == credited.id }) ?? credited
            let spotIDs = latest.spotIDs.compactMap { spotRemoteID(for: $0) }
            let body = ApiScreenMapper.walkInput(from: latest, spotIDs: spotIDs)
            do {
                let detail = try await api.createWalk(body: body)
                guard generation == resetGeneration, !accountDeleteServerDone else {
                    creatingWalkIDs.remove(credited.id)
                    if deletedWhileCreating.contains(credited.id) {
                        rememberWalkHiddenForDeletion(credited, walkId: detail.walk_id)
                    }
                    deletedWhileCreating.remove(credited.id)
                    return
                }
                if deletedWhileCreating.contains(credited.id) {
                    deletedWhileCreating.remove(credited.id)
                    hiddenWalkRemoteIDs.insert(detail.walk_id)
                    rememberWalkHiddenForDeletion(credited, walkId: detail.walk_id)
                    do {
                        try await api.deleteWalk(walkId: detail.walk_id)
                        forgetWalkHiddenForDeletion(credited.id)
                        guard generation == resetGeneration, !accountDeleteServerDone else {
                            creatingWalkIDs.remove(credited.id)
                            return
                        }
                    } catch {
                        if (error as? ApiFault) == .accountDeleted {
                            noteRemoteWriteFailure(error, fallback: ApiConst.deleteFailed, generation: generation)
                            creatingWalkIDs.remove(credited.id)
                            return
                        }
                        if (error as? ApiFault) == .deletionInProgress {
                            noteRemoteWriteFailure(error, fallback: ApiConst.deleteFailed, generation: generation)
                            creatingWalkIDs.remove(credited.id)
                            return
                        }
                        guard shouldRestoreFailedDeletion(startedGeneration: generation) else {
                            creatingWalkIDs.remove(credited.id)
                            deletedWhileCreating.remove(credited.id)
                            return
                        }
                        forgetWalkHiddenForDeletion(credited.id)
                        hiddenWalkRemoteIDs.remove(detail.walk_id)
                        restoreWalkAfterDeleteFailure(credited, walkId: detail.walk_id)
                    }
                    creatingWalkIDs.remove(credited.id)
                    await persist()
                    return
                }
                creatingWalkIDs.remove(credited.id)
                mapWalkID[credited.id] = detail.walk_id
                if let index = snapshot.routes.firstIndex(where: { $0.id == credited.id }) {
                    snapshot.routes[index].remoteID = detail.walk_id
                    snapshot.journey.noteRestoredWalk(snapshot.routes[index])
                    noteWalkChange()
                }
                absorbListedWalk(remoteID: detail.walk_id, localID: credited.id)
                await persist()
            } catch {
                creatingWalkIDs.remove(credited.id)
                deletedWhileCreating.remove(credited.id)
                if (error as? ApiFault) == .weeklyResultClosed {
                    HealthDistanceImport.rememberClosedWalk(credited.id, defaults: inviteDefaults)
                    return
                }
                if (error as? ApiFault) == .accountDeleted {
                    noteRemoteWriteFailure(error, generation: generation)
                    return
                }
                guard generation == resetGeneration, !accountDeleteServerDone else { return }
                noteRemoteWriteFailure(error, generation: generation)
                await persist()
            }
        }
    }

    func deleteRoute(id: UUID) {
        guard !keepsStoredSnapshot else { return }
        guard !isResetting else {
            statusMessage = ApiConst.deleteFailed
            return
        }
        guard let route = snapshot.routes.first(where: { $0.id == id }) else { return }
        if skipsApi {
            snapshot.routes.removeAll { $0.id == id }
            reverseRouteCredit(route)
            snapshot.journey.noteDeletedWalk(route)
            snapshot.journey.holdDeletedWalkForHealthKit(route, weekStart: HealthKitService.currentWeekStart())
            noteWalkChange()
            Task { await persist() }
            return
        }
        if creatingWalkIDs.contains(id) {
            deletedWhileCreating.insert(id)
            rememberWalkHiddenForDeletion(route, walkId: mapWalkID[id] ?? route.remoteID)
            snapshot.routes.removeAll { $0.id == id }
            reverseRouteCredit(route)
            snapshot.journey.noteDeletedWalk(route)
            snapshot.journey.holdDeletedWalkForHealthKit(route, weekStart: HealthKitService.currentWeekStart())
            noteWalkChange()
            Task { await persist() }
            return
        }
        guard !deletingWalkIDs.contains(id) else { return }
        beginWalkDelete(route)
        snapshot.routes.removeAll { $0.id == id }
        reverseRouteCredit(route)
        snapshot.journey.noteDeletedWalk(route)
        snapshot.journey.holdDeletedWalkForHealthKit(route, weekStart: HealthKitService.currentWeekStart())
        noteWalkChange()
        rememberWalkHiddenForDeletion(route, walkId: mapWalkID[id] ?? route.remoteID)
        Task { await persist() }
        let generation = resetGeneration
        Task {
            do {
                if let walkId = mapWalkID[id] ?? route.remoteID {
                    try await api.deleteWalk(walkId: walkId)
                    hiddenWalkRemoteIDs.insert(walkId)
                }
                forgetWalkHiddenForDeletion(id)
                deletingWalkIDs.remove(id)
                if snapshot.routes.contains(where: { $0.id == id }) {
                    snapshot.routes.removeAll { $0.id == id }
                    reverseRouteCredit(route)
                    snapshot.journey.noteDeletedWalk(route)
                    noteWalkChange()
                }
                guard generation == resetGeneration, !accountDeleteServerDone else {
                    await persist()
                    return
                }
                mapWalkID[id] = nil
                dropHiddenRecords()
                await loadTravel()
                await persist()
            } catch {
                deletingWalkIDs.remove(id)
                if (error as? ApiFault) == .accountDeleted {
                    noteRemoteWriteFailure(error, fallback: ApiConst.deleteFailed, generation: generation)
                    return
                }
                if (error as? ApiFault) == .deletionInProgress {
                    noteRemoteWriteFailure(error, fallback: ApiConst.deleteFailed, generation: generation)
                    return
                }
                guard shouldRestoreFailedDeletion(startedGeneration: generation) else { return }
                forgetWalkHiddenForDeletion(id)
                if let walkId = mapWalkID[id] ?? route.remoteID {
                    hiddenWalkRemoteIDs.remove(walkId)
                }
                restoreWalkAfterDeleteFailure(route, walkId: mapWalkID[id] ?? route.remoteID)
                await persist()
            }
        }
    }

    func restoreSpotAfterDeleteFailure(_ spot: FavoriteSpot) {
        statusMessage = ApiConst.deleteFailed
        if let remoteID = spot.remoteID, !remoteID.isEmpty {
            mapSpotID[spot.id] = remoteID
        }
        guard !snapshot.spots.contains(where: { $0.id == spot.id }) else { return }
        snapshot.spots.insert(spot, at: 0)
    }

    func restoreWalkAfterDeleteFailure(_ route: WalkRoute, walkId: String?) {
        statusMessage = ApiConst.deleteFailed
        var restored = route
        if let walkId, !walkId.isEmpty {
            restored.remoteID = walkId
            mapWalkID[route.id] = walkId
        }
        guard !snapshot.routes.contains(where: { $0.id == route.id }) else { return }
        snapshot.routes.insert(restored, at: 0)
        snapshot.journey.noteRestoredWalk(restored)
        noteWalkChange()
        snapshot.journey.releaseHeldWalkForHealthKit(restored)
        let courseIDs = route.appliedJourneyCourseIDs.isEmpty
            ? [route.appliedJourneyCourseID].compactMap { $0 }
            : route.appliedJourneyCourseIDs
        guard !courseIDs.isEmpty else { return }
        snapshot.myMonthlyDistanceKm = PrivacySharing.roundedTenth(snapshot.myMonthlyDistanceKm + route.distanceKm)
        snapshot.myLifetimeDistanceKm = PrivacySharing.roundedTenth(snapshot.myLifetimeDistanceKm + route.distanceKm)
        if snapshot.usedHealthKitFallback, route.startedAt >= HealthKitService.currentWeekStart() {
            snapshot.myWeeklyDistanceKm = PrivacySharing.roundedTenth(snapshot.myWeeklyDistanceKm + route.distanceKm)
        }
        let remaining = snapshot.journey.coursesStillCrediting(route, courseIDs: courseIDs)
        for id in remaining {
            snapshot.journey.add(route.distanceKm, to: id)
        }
    }

    private func restoreRecordsHiddenDuringDeletionFailure() {
        guard snapshot.hasCompletedOnboarding else { return }
        guard !hasActiveDeletionTracking else { return }
        guard accountDeleteStep != .confirm else { return }
        var restoredWeights: [PendingDeletionWeightRestore] = []
        for item in pendingDeletionWeightRestores {
            let currentGeneration = weightDayGeneration[item.day, default: 0]
            guard currentGeneration == item.dayGeneration else { continue }
            hiddenWeightDays.remove(item.day)
            restoreWeightAfterDeleteFailure(item.log)
            restoredWeights.append(item)
        }
        var restoredWalkIDs = Set<UUID>()
        for item in pendingDeletionWalkRestores {
            if deletingWalkIDs.contains(item.route.id) || creatingWalkIDs.contains(item.route.id) { continue }
            if let walkId = item.walkId, !walkId.isEmpty {
                hiddenWalkRemoteIDs.remove(walkId)
            }
            restoreWalkAfterDeleteFailure(item.route, walkId: item.walkId)
            restoredWalkIDs.insert(item.route.id)
        }
        var restoredSpotIDs = Set<UUID>()
        for spot in pendingDeletionSpotRestores {
            if deletingSpotIDs.contains(spot.id) || creatingSpotIDs.contains(spot.id) { continue }
            if let spotId = spot.remoteID, !spotId.isEmpty {
                hiddenSpotRemoteIDs.remove(spotId)
            }
            restoreSpotAfterDeleteFailure(spot)
            restoredSpotIDs.insert(spot.id)
        }
        Task {
            guard await persist() else { return }
            pendingDeletionWeightRestores.removeAll { item in
                restoredWeights.contains { $0.log.id == item.log.id && $0.dayGeneration == item.dayGeneration }
                    || weightDayGeneration[item.day, default: 0] != item.dayGeneration
            }
            pendingDeletionWalkRestores.removeAll { restoredWalkIDs.contains($0.route.id) }
            pendingDeletionSpotRestores.removeAll { restoredSpotIDs.contains($0.id) }
            persistPendingDeletionRestores()
        }
    }

    private func isCurrentDeletionTracking(_ startedGeneration: Int) -> Bool {
        if startedGeneration == resetGeneration { return true }
        if shouldSkipStaleAccountDeletionClear(startedGeneration) { return false }
        return snapshot.hasCompletedOnboarding
    }

    private func canContinueAfterGenerationChange(_ startedGeneration: Int) -> Bool {
        if startedGeneration == resetGeneration { return true }
        return resetAllowsStaleGeneration && !resetClearedRecords
    }

    private var hasActiveDeletionTracking: Bool {
        deletionTrackingGenerations.contains { isCurrentDeletionTracking($0) }
    }

    private func finishDeletionTracking(_ startedGeneration: Int) {
        guard let index = deletionTrackingGenerations.firstIndex(of: startedGeneration) else { return }
        deletionTrackingGenerations.remove(at: index)
    }

    private func shouldRestoreFailedDeletion(startedGeneration: Int) -> Bool {
        guard !hasActiveDeletionTracking else { return false }
        guard accountDeleteStep != .confirm else { return false }
        if shouldSkipStaleAccountDeletionClear(startedGeneration) { return false }
        if let cleared = lastCompletedAccountDeletionGeneration, startedGeneration <= cleared {
            return false
        }
        let startedAfterResetClear = resetClearedGeneration.map { startedGeneration > $0 } ?? false
        return AccountDeleteModel.shouldRestoreDeletedRecord(
            generationMatches: canContinueAfterGenerationChange(startedGeneration) || startedAfterResetClear,
            serverDone: accountDeleteServerDone,
            resetClearedRecords: resetClearedRecords
        )
    }

    private func rememberWeightHiddenForDeletion(_ log: WeightLog, day: String) {
        pendingDeletionWeightRestores.removeAll { $0.day == day }
        pendingDeletionWeightRestores.append(
            PendingDeletionWeightRestore(log: log, day: day, dayGeneration: weightDayGeneration[day, default: 0])
        )
        persistPendingDeletionRestores()
    }

    private func forgetWeightHiddenForDeletion(day: String, logID: UUID, dayGeneration: Int) {
        pendingDeletionWeightRestores.removeAll {
            $0.day == day && $0.log.id == logID && $0.dayGeneration == dayGeneration
        }
        persistPendingDeletionRestores()
    }

    private func persistWeightDayGeneration() {
        inviteDefaults.set(weightDayGeneration, forKey: AccountDeleteConst.weightDayGenerationDefaultsKey)
    }

    private func clearWeightDayGeneration() {
        weightDayGeneration = [:]
        inviteDefaults.removeObject(forKey: AccountDeleteConst.weightDayGenerationDefaultsKey)
    }

    private func loadWeightDayGeneration() {
        guard let stored = inviteDefaults.dictionary(forKey: AccountDeleteConst.weightDayGenerationDefaultsKey) else { return }
        weightDayGeneration = stored.compactMapValues { $0 as? Int }
    }

    private func rememberWalkHiddenForDeletion(_ route: WalkRoute, walkId: String?) {
        pendingDeletionWalkRestores.removeAll { $0.route.id == route.id }
        pendingDeletionWalkRestores.append(PendingDeletionWalkRestore(route: route, walkId: walkId))
        persistPendingDeletionRestores()
    }

    private func forgetWalkHiddenForDeletion(_ id: UUID) {
        pendingDeletionWalkRestores.removeAll { $0.route.id == id }
        persistPendingDeletionRestores()
    }

    private func rememberSpotHiddenForDeletion(_ spot: FavoriteSpot) {
        pendingDeletionSpotRestores.removeAll { $0.id == spot.id }
        pendingDeletionSpotRestores.append(spot)
        persistPendingDeletionRestores()
    }

    private func forgetSpotHiddenForDeletion(_ id: UUID) {
        pendingDeletionSpotRestores.removeAll { $0.id == id }
        persistPendingDeletionRestores()
    }

    private func persistPendingDeletionRestores() {
        let payload = PendingDeletionRestores(
            weights: pendingDeletionWeightRestores,
            walks: pendingDeletionWalkRestores,
            spots: pendingDeletionSpotRestores
        )
        if payload.weights.isEmpty, payload.walks.isEmpty, payload.spots.isEmpty {
            inviteDefaults.removeObject(forKey: AccountDeleteConst.pendingRestoresDefaultsKey)
            return
        }
        if let data = try? JSONEncoder().encode(payload) {
            inviteDefaults.set(data, forKey: AccountDeleteConst.pendingRestoresDefaultsKey)
        }
    }

    private func loadPendingDeletionRestores() {
        guard let data = inviteDefaults.data(forKey: AccountDeleteConst.pendingRestoresDefaultsKey),
              let payload = try? JSONDecoder().decode(PendingDeletionRestores.self, from: data)
        else { return }
        pendingDeletionWeightRestores = payload.weights
        pendingDeletionWalkRestores = payload.walks
        pendingDeletionSpotRestores = payload.spots
    }

    private func clearPendingDeletionRestores() {
        pendingDeletionWeightRestores = []
        pendingDeletionWalkRestores = []
        pendingDeletionSpotRestores = []
        inviteDefaults.removeObject(forKey: AccountDeleteConst.pendingRestoresDefaultsKey)
    }

    private func reverseRouteCredit(_ route: WalkRoute) {
        let listCourseIDs = route.appliedJourneyCourseIDs.isEmpty
            ? [route.appliedJourneyCourseID].compactMap { $0 }
            : route.appliedJourneyCourseIDs
        guard !listCourseIDs.isEmpty else { return }
        snapshot.myMonthlyDistanceKm = PrivacySharing.roundedTenth(max(0, snapshot.myMonthlyDistanceKm - route.distanceKm))
        snapshot.myLifetimeDistanceKm = PrivacySharing.roundedTenth(max(0, snapshot.myLifetimeDistanceKm - route.distanceKm))
        if snapshot.usedHealthKitFallback, route.startedAt >= HealthKitService.currentWeekStart() {
            snapshot.myWeeklyDistanceKm = PrivacySharing.roundedTenth(max(0, snapshot.myWeeklyDistanceKm - route.distanceKm))
        }
        let remaining = snapshot.journey.coursesStillCrediting(route, courseIDs: listCourseIDs)
        snapshot.journey.subtractFromCourses(route.distanceKm, courseIDs: remaining)
    }

    func finishWalk() -> WalkSummary? {
        guard !keepsStoredSnapshot else { return nil }
        guard !isResetting else {
            statusMessage = ApiConst.saveFailed
            return nil
        }
        guard let route = tracker.stop() else { return nil }
        saveRoute(route)
        let saved = snapshot.routes.first { $0.id == route.id } ?? route
        return WalkSummary(route: saved, spots: spots(for: saved))
    }

    private func linkedSpotIDs(for route: WalkRoute) -> [UUID] {
        snapshot.spots.compactMap { spot in
            let createdDuringWalk = spot.createdAt >= route.startedAt
                && spot.createdAt <= route.endedAt.addingTimeInterval(1)
            let nearRoute = route.points.contains {
                WalkTrackingService.haversineKm(from: $0, to: spot.point) <= 0.12
            }
            return createdDuringWalk || nearRoute ? spot.id : nil
        }
    }

    func spots(for route: WalkRoute) -> [FavoriteSpot] {
        let linked = Set(route.spotIDs)
        return snapshot.spots.filter { linked.contains($0.id) }
    }

    func historySpotCount(for route: WalkRoute) -> Int {
        let local = spots(for: route).count
        if local > 0 { return local }
        return route.listSpotCount ?? 0
    }

    func thumbnailFileName(for route: WalkRoute) -> String? {
        spots(for: route).first(where: \.hasPhotos)?.photoFileNames.first ?? route.listThumbnailURL
    }

    func applyHealthKitWalkingDistance(weeklyKm: Double, usedFallback: Bool, now: Date = Date()) {
        let weekStart = HealthKitService.currentWeekStart(now: now)
        let walkKmThisWeek = snapshot.routes
            .filter { $0.startedAt >= weekStart }
            .reduce(0) { $0 + $1.distanceKm }
        snapshot.journey.applyHealthKitWalkingDistance(
            weeklyKm: weeklyKm,
            usedFallback: usedFallback,
            weekStart: weekStart,
            walkKmThisWeek: walkKmThisWeek
        )
        Task { await persist() }
    }

    func openJourneyChallenge() {
        walkShowsJourney = true
        selectedTab = .walk
    }

    func selectJourneyCourse(_ id: JourneyCourseID) {
        selectCourse(id, displayed: false)
    }

    func selectDisplayedJourneyCourse(_ id: JourneyCourseID) {
        selectCourse(id, displayed: true)
    }

    func resetJourneyCourse(_ id: JourneyCourseID) {
        guard !keepsStoredSnapshot else { return }
        snapshot.journey.reset(id, unsyncedKm: unsyncedDistance(for: id))
        noteWalkChange()
        Task { await persist() }
    }

    func unsyncedDistance(for id: JourneyCourseID) -> Double {
        snapshot.routes.reduce(0) { sum, route in
            guard route.remoteID == nil else { return sum }
            let courseIDs = route.appliedJourneyCourseIDs.isEmpty
                ? [route.appliedJourneyCourseID].compactMap { $0 }
                : route.appliedJourneyCourseIDs
            let remaining = snapshot.journey.coursesStillCrediting(route, courseIDs: courseIDs)
            guard remaining.contains(id) else { return sum }
            return sum + route.distanceKm
        }
    }

    func resetAllJourneyCourses() {
        guard !isResetting else { return }
        isResetting = true
        homeLoadID += 1
        resetGeneration += 1
        resetAllowsStaleGeneration = true
        resetClearedRecords = false
        Task { await stopHealthBackgroundDelivery() }
        if skipsApi, !hasPendingSaves {
            clearResetRecords()
            commitReset()
            Task {
                await stopHealthBackgroundDelivery()
                await startHealthBackgroundDeliveryIfNeeded()
                await persist()
            }
            return
        }
        Task { await finishReset() }
    }

    var hasPendingSaves: Bool {
        !creatingWalkIDs.isEmpty
            || !creatingSpotIDs.isEmpty
            || !pendingWeightDays.isEmpty
            || !deletingWalkIDs.isEmpty
            || !deletingSpotIDs.isEmpty
            || profileSavePending > 0
            || courseSelectPending > 0
            || walkingUploadPending > 0
    }

    func commitReset() {
        resetGeneration += 1
        resetAllowsStaleGeneration = false
        isResetting = false
    }

    func beginWalkDelete(_ route: WalkRoute) {
        deletingWalkIDs.insert(route.id)
        if let walkId = mapWalkID[route.id] ?? route.remoteID {
            hiddenWalkRemoteIDs.insert(walkId)
        }
    }

    func beginSpotDelete(_ spot: FavoriteSpot) {
        deletingSpotIDs.insert(spot.id)
        if let spotId = mapSpotID[spot.id] ?? spot.remoteID {
            hiddenSpotRemoteIDs.insert(spotId)
        }
    }

    func dropHiddenRecords() {
        snapshot.routes.removeAll { route in
            guard let remoteID = route.remoteID else { return false }
            return hiddenWalkRemoteIDs.contains(remoteID)
        }
        snapshot.spots.removeAll { spot in
            guard let remoteID = spot.remoteID else { return false }
            return hiddenSpotRemoteIDs.contains(remoteID)
        }
    }

    func rememberHealthKit(weeklyKm: Double, usedFallback: Bool) {
        lastHealthWeeklyKm = weeklyKm
        lastHealthFallback = usedFallback
    }

    func reapplyHealthKitIfNeeded() {
        guard let weeklyKm = lastHealthWeeklyKm else { return }
        applyHealthKitWalkingDistance(weeklyKm: weeklyKm, usedFallback: lastHealthFallback)
    }

    func absorbListedWalk(remoteID: String, localID: UUID) {
        let listedID = ApiId.uuid(from: remoteID)
        snapshot.routes.removeAll { route in
            route.id != localID && (route.remoteID == remoteID || route.id == listedID)
        }
        mapWalkID = mapWalkID.filter { $0.value != remoteID || $0.key == localID }
        mapWalkID[localID] = remoteID
        reapplyHealthKitIfNeeded()
    }

    func absorbListedSpot(remoteID: String, localID: UUID) {
        let listedID = ApiId.uuid(from: remoteID)
        snapshot.spots.removeAll { spot in
            spot.id != localID && (spot.remoteID == remoteID || spot.id == listedID)
        }
        for index in snapshot.routes.indices {
            snapshot.routes[index].spotIDs = snapshot.routes[index].spotIDs.map { $0 == listedID ? localID : $0 }
        }
        mapSpotID = mapSpotID.filter { $0.value != remoteID || $0.key == localID }
        mapSpotID[localID] = remoteID
    }

    func noteSpotEdit(_ id: UUID) {
        spotEditGeneration[id, default: 0] += 1
    }

    func spotRemoteID(for id: UUID) -> String? {
        mapSpotID[id] ?? snapshot.spots.first(where: { $0.id == id })?.remoteID
    }

    func spotNeedsServerCreate(_ spot: FavoriteSpot) -> Bool {
        spotRemoteID(for: spot.id) == nil && !creatingSpotIDs.contains(spot.id)
    }

    func waitForSpotCreates(_ spotIDs: [UUID]) async {
        while spotIDs.contains(where: { creatingSpotIDs.contains($0) }) {
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
    }

    func acceptsRemoteFetch(_ generation: Int) -> Bool {
        !isResetting && generation == resetGeneration
    }

    private func finishReset() async {
        let generation = resetGeneration
        await waitForPendingSaves()
        guard generation == resetGeneration, !accountDeleteServerDone else {
            isResetting = false
            resetAllowsStaleGeneration = false
            return
        }
        if skipsApi {
            clearResetRecords()
            await stopHealthBackgroundDelivery()
            commitReset()
            await startHealthBackgroundDeliveryIfNeeded()
            await persist()
            return
        }
        do {
            _ = try await api.resetMyData()
            guard generation == resetGeneration, !accountDeleteServerDone else {
                isResetting = false
                resetAllowsStaleGeneration = false
                return
            }
            let health = await importedWeeklyDistance(upload: false)
            guard generation == resetGeneration, !accountDeleteServerDone else {
                isResetting = false
                resetAllowsStaleGeneration = false
                return
            }
            clearResetRecords(healthKitWeeklyKm: health.km)
            await stopHealthBackgroundDelivery()
            await startHealthBackgroundDeliveryIfNeeded()
            rememberHealthKit(weeklyKm: health.km, usedFallback: health.usedFallback)
            snapshot.myWeeklyDistanceKm = health.km
            snapshot.usedHealthKitFallback = health.usedFallback
            commitReset()
            let afterCommit = resetGeneration
            await loadTravel()
            guard afterCommit == resetGeneration, !accountDeleteServerDone else { return }
            await persist()
        } catch {
            if (error as? ApiFault) == .accountDeleted {
                guard !shouldSkipStaleAccountDeletionClear(generation) else { return }
                isResetting = false
                resetAllowsStaleGeneration = false
                noteRemoteWriteFailure(error, fallback: ApiConst.deleteFailed, generation: generation)
                return
            }
            guard generation == resetGeneration, !accountDeleteServerDone else {
                isResetting = false
                resetAllowsStaleGeneration = false
                return
            }
            isResetting = false
            if (error as? ApiFault) == .deletionInProgress {
                resetAllowsStaleGeneration = false
                noteRemoteWriteFailure(error, fallback: ApiConst.deleteFailed, generation: generation)
                return
            }
            restoreRecordsHiddenDuringDeletionFailure()
            resetAllowsStaleGeneration = false
            noteRemoteWriteFailure(error, fallback: ApiConst.deleteFailed, generation: generation)
        }
    }

    private func waitForPendingSaves() async {
        while hasPendingSaves {
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
    }

    func clearResetRecords(healthKitWeeklyKm: Double = 0) {
        snapshot.journey.resetAll()
        snapshot.journey.healthKitCreditedKm = healthKitWeeklyKm
        snapshot.journey.healthKitWeekStart = HealthKitService.currentWeekStart()
        snapshot.weightLogs = []
        snapshot.routes = []
        snapshot.myWeeklyDistanceKm = 0
        snapshot.myMonthlyDistanceKm = 0
        snapshot.myLifetimeDistanceKm = 0
        mapWalkID = [:]
        creatingWalkIDs = []
        creatingSpotIDs = []
        deletingWalkIDs = []
        deletingSpotIDs = []
        deletedWhileCreating = []
        deletedWhileCreatingSpots = []
        weightDayGeneration = [:]
        persistWeightDayGeneration()
        clearPendingDeletionRestores()
        HealthDistanceStore.clear(defaults: inviteDefaults, keepAuthorization: true)
        inviteDefaults.set(Date(), forKey: HealthDistanceConst.importNotBeforeKey)
        resetClearedRecords = true
        resetClearedGeneration = resetGeneration
        refreshWeightFromLogs()
    }

    func addSpot(name: String, memo: String, point: GeoPoint, photoFileNames: [String] = []) {
        guard !keepsStoredSnapshot else { return }
        guard !isResetting else {
            statusMessage = ApiConst.saveFailed
            return
        }
        let spot = FavoriteSpot(name: name, memo: memo, point: point, photoFileNames: photoFileNames)
        snapshot.spots.insert(spot, at: 0)
        creatingSpotIDs.insert(spot.id)
        let generation = resetGeneration
        Task {
            await persist()
            guard generation == resetGeneration, !accountDeleteServerDone else {
                creatingSpotIDs.remove(spot.id)
                deletedWhileCreatingSpots.remove(spot.id)
                return
            }
            guard !skipsApi else {
                creatingSpotIDs.remove(spot.id)
                return
            }
            do {
                let current = snapshot.spots.first(where: { $0.id == spot.id }) ?? spot
                let created = try await api.createSpot(
                    body: SpotInput(name: current.name, lat: point.latitude, lng: point.longitude, memo: current.memo)
                )
                guard generation == resetGeneration, !accountDeleteServerDone else {
                    creatingSpotIDs.remove(spot.id)
                    if deletedWhileCreatingSpots.contains(spot.id) {
                        var pending = current
                        pending.remoteID = created.spot_id
                        rememberSpotHiddenForDeletion(pending)
                    }
                    deletedWhileCreatingSpots.remove(spot.id)
                    return
                }
                if deletedWhileCreatingSpots.contains(spot.id) {
                    deletedWhileCreatingSpots.remove(spot.id)
                    hiddenSpotRemoteIDs.insert(created.spot_id)
                    var pending = current
                    pending.remoteID = created.spot_id
                    rememberSpotHiddenForDeletion(pending)
                    do {
                        try await api.deleteSpot(spotId: created.spot_id)
                        forgetSpotHiddenForDeletion(spot.id)
                        guard generation == resetGeneration, !accountDeleteServerDone else {
                            creatingSpotIDs.remove(spot.id)
                            return
                        }
                        photoStore.deleteAll(current.photoFileNames)
                    } catch {
                        if (error as? ApiFault) == .accountDeleted {
                            noteRemoteWriteFailure(error, fallback: ApiConst.deleteFailed, generation: generation)
                            creatingSpotIDs.remove(spot.id)
                            return
                        }
                        if (error as? ApiFault) == .deletionInProgress {
                            noteRemoteWriteFailure(error, fallback: ApiConst.deleteFailed, generation: generation)
                            creatingSpotIDs.remove(spot.id)
                            return
                        }
                        guard shouldRestoreFailedDeletion(startedGeneration: generation) else {
                            creatingSpotIDs.remove(spot.id)
                            deletedWhileCreatingSpots.remove(spot.id)
                            return
                        }
                        forgetSpotHiddenForDeletion(spot.id)
                        hiddenSpotRemoteIDs.remove(created.spot_id)
                        var restored = current
                        restored.remoteID = created.spot_id
                        restoreSpotAfterDeleteFailure(restored)
                    }
                    creatingSpotIDs.remove(spot.id)
                    await persist()
                    return
                }
                creatingSpotIDs.remove(spot.id)
                mapSpotID[spot.id] = created.spot_id
                if let index = snapshot.spots.firstIndex(where: { $0.id == spot.id }) {
                    snapshot.spots[index].remoteID = created.spot_id
                    absorbListedSpot(remoteID: created.spot_id, localID: spot.id)
                    let latest = snapshot.spots.first(where: { $0.id == spot.id }) ?? snapshot.spots[index]
                    if latest.name != current.name || latest.memo != current.memo {
                        do {
                            _ = try await api.updateSpot(
                                spotId: created.spot_id,
                                body: SpotUpdate(name: latest.name, memo: latest.memo, photo_s3_keys: nil)
                            )
                        } catch {
                            if (error as? ApiFault) == .accountDeleted {
                                noteRemoteWriteFailure(error, generation: generation)
                                return
                            }
                            guard generation == resetGeneration, !accountDeleteServerDone else { return }
                            noteRemoteWriteFailure(error, generation: generation)
                        }
                    }
                }
                await persist()
            } catch {
                creatingSpotIDs.remove(spot.id)
                deletedWhileCreatingSpots.remove(spot.id)
                if (error as? ApiFault) == .accountDeleted {
                    noteRemoteWriteFailure(error, generation: generation)
                    return
                }
                guard generation == resetGeneration, !accountDeleteServerDone else { return }
                noteRemoteWriteFailure(error, generation: generation)
                await persist()
            }
        }
    }

    func pinSpot(at point: GeoPoint) {
        addSpot(name: FavoriteSpot.defaultName, memo: "", point: point)
    }

    func updateSpot(_ spot: FavoriteSpot) {
        guard !keepsStoredSnapshot else { return }
        if skipsApi {
            _ = applySpotLocally(spot)
            return
        }
        Task { _ = await updateSpotAndWait(spot) }
    }

    func updateSpotAndWait(_ spot: FavoriteSpot) async -> Bool {
        guard !keepsStoredSnapshot else { return false }
        guard !isResetting else {
            statusMessage = ApiConst.saveFailed
            return false
        }
        guard snapshot.spots.contains(where: { $0.id == spot.id }) else { return false }
        if skipsApi {
            return applySpotLocally(spot)
        }
        guard let previous = snapshot.spots.first(where: { $0.id == spot.id }) else { return false }
        let saved = preparedSpot(spot, previous: previous)
        let generation = resetGeneration
        do {
            if creatingSpotIDs.contains(spot.id) {
                return applySpotLocally(saved)
            }
            if let spotId = mapSpotID[spot.id] ?? previous.remoteID {
                let keys = previous.photoKeys == saved.photoKeys
                    ? nil
                    : saved.photoKeys
                _ = try await api.updateSpot(
                    spotId: spotId,
                    body: SpotUpdate(name: spot.name, memo: spot.memo, photo_s3_keys: keys)
                )
            } else {
                let created = try await api.createSpot(
                    body: SpotInput(name: saved.name, lat: saved.point.latitude, lng: saved.point.longitude, memo: saved.memo)
                )
                guard AccountDeleteModel.shouldApplySpotUpdate(
                    generationMatches: generation == resetGeneration,
                    serverDone: accountDeleteServerDone
                ) else { return false }
                mapSpotID[spot.id] = created.spot_id
                var synced = saved
                synced.remoteID = created.spot_id
                return applySpotLocally(synced)
            }
            guard AccountDeleteModel.shouldApplySpotUpdate(
                generationMatches: generation == resetGeneration,
                serverDone: accountDeleteServerDone
            ) else { return false }
            return applySpotLocally(saved)
        } catch {
            if (error as? ApiFault) == .accountDeleted {
                noteRemoteWriteFailure(error, generation: generation)
                return false
            }
            guard AccountDeleteModel.shouldApplySpotUpdate(
                generationMatches: generation == resetGeneration,
                serverDone: accountDeleteServerDone
            ) else { return false }
            noteRemoteWriteFailure(error, generation: generation)
            return false
        }
    }

    @discardableResult
    private func applySpotLocally(_ spot: FavoriteSpot) -> Bool {
        guard let index = snapshot.spots.firstIndex(where: { $0.id == spot.id }) else { return false }
        let previous = snapshot.spots[index]
        let saved = preparedSpot(spot, previous: previous)
        let removed = Set(previous.photoFileNames).subtracting(saved.photoFileNames)
        photoStore.deleteAll(Array(removed))
        snapshot.spots[index] = saved
        noteSpotEdit(saved.id)
        Task { await persist() }
        return true
    }

    private func preparedSpot(_ spot: FavoriteSpot, previous: FavoriteSpot) -> FavoriteSpot {
        var saved = spot
        let draftKeys = spot.photoKeys.filter { !$0.isEmpty }
        let previousKeys = previous.photoKeys.filter { !$0.isEmpty }
        if !draftKeys.isEmpty, draftKeys != previousKeys || spot.photoFileNames.count >= previous.photoFileNames.count {
            saved.photoKeys = previous.photoKeys.filter { draftKeys.contains($0) }
        } else {
            saved.photoKeys = previous.remainingPhotoKeys(keeping: spot.photoFileNames)
        }
        saved.photoFileNames = previous.photoFileNames(matching: saved.photoKeys, fallback: spot.photoFileNames)
        saved.remoteID = previous.remoteID ?? spot.remoteID
        return saved
    }

    func deleteSpot(id: UUID) {
        guard !keepsStoredSnapshot else { return }
        guard !isResetting else {
            statusMessage = ApiConst.deleteFailed
            return
        }
        guard let spot = snapshot.spots.first(where: { $0.id == id }) else { return }
        if skipsApi {
            photoStore.deleteAll(spot.photoFileNames)
            snapshot.spots.removeAll { $0.id == id }
            Task { await persist() }
            return
        }
        if creatingSpotIDs.contains(id) {
            deletedWhileCreatingSpots.insert(id)
            rememberSpotHiddenForDeletion(spot)
            snapshot.spots.removeAll { $0.id == id }
            Task { await persist() }
            return
        }
        guard !deletingSpotIDs.contains(id) else { return }
        beginSpotDelete(spot)
        snapshot.spots.removeAll { $0.id == id }
        rememberSpotHiddenForDeletion(spot)
        Task { await persist() }
        let generation = resetGeneration
        Task {
            do {
                if let spotId = mapSpotID[id] ?? spot.remoteID {
                    try await api.deleteSpot(spotId: spotId)
                    hiddenSpotRemoteIDs.insert(spotId)
                }
                forgetSpotHiddenForDeletion(id)
                deletingSpotIDs.remove(id)
                if snapshot.spots.contains(where: { $0.id == id }) {
                    snapshot.spots.removeAll { $0.id == id }
                }
                guard generation == resetGeneration, !accountDeleteServerDone else {
                    await persist()
                    return
                }
                photoStore.deleteAll(spot.photoFileNames)
                mapSpotID[id] = nil
                dropHiddenRecords()
                await persist()
            } catch {
                deletingSpotIDs.remove(id)
                if (error as? ApiFault) == .accountDeleted {
                    noteRemoteWriteFailure(error, fallback: ApiConst.deleteFailed, generation: generation)
                    return
                }
                if (error as? ApiFault) == .deletionInProgress {
                    noteRemoteWriteFailure(error, fallback: ApiConst.deleteFailed, generation: generation)
                    return
                }
                guard shouldRestoreFailedDeletion(startedGeneration: generation) else { return }
                forgetSpotHiddenForDeletion(id)
                if let spotId = mapSpotID[id] ?? spot.remoteID {
                    hiddenSpotRemoteIDs.remove(spotId)
                }
                restoreSpotAfterDeleteFailure(spot)
                await persist()
            }
        }
    }

    func saveSpotPhoto(_ image: UIImage) throws -> String {
        try photoStore.saveJPEG(image)
    }

    func discardSpotPhotos(_ fileNames: [String]) {
        photoStore.deleteAll(fileNames)
    }

    private func restoreDemoPhotosIfNeeded() {
        let usesDemoPhotos = snapshot.spots.contains { spot in
            spot.photoFileNames.contains { FavoriteSpot.demoPhotoFileNames.contains($0) }
        }
        guard usesDemoPhotos else { return }
        photoStore.seedDemoPhotosIfNeeded()
    }

    func prepareShare() async {
        await issueInvite()
    }

    /// 歩行距離の送信を止め、削除追跡へ進める応答かどうか。
    static func stopsWalkingUpload(_ error: Swift.Error) -> Bool {
        let fault = error as? ApiFault
        return fault == .accountDeleted || fault == .deletionInProgress
    }
}

private struct PendingDeletionWeightRestore: Codable {
    var log: WeightLog
    var day: String
    var dayGeneration: Int
}

private struct PendingDeletionWalkRestore: Codable {
    var route: WalkRoute
    var walkId: String?
}

private struct PendingDeletionRestores: Codable {
    var weights: [PendingDeletionWeightRestore]
    var walks: [PendingDeletionWalkRestore]
    var spots: [FavoriteSpot]
}
