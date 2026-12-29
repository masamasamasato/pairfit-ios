import Foundation
import Combine
import UIKit

@MainActor
final class AppModel: ObservableObject {
    @Published var snapshot: CoupleSnapshot = .demo
    @Published var isLoaded = false
    @Published var shareURL: URL?
    @Published var statusMessage: String?
    @Published var selectedTab: RootTab = .home
    @Published var walkShowsJourney = false
    @Published var homeScreen: HomeScreenData?

    let healthKit = HealthKitService()
    let tracker = WalkTrackingService()
    let photoStore: SpotPhotoStore
    private let sync: CoupleSyncService
    private let api: PairFitClient
    private var cancellables = Set<AnyCancellable>()
    private var homeLoadID = 0
    private(set) var keepsStoredSnapshot = false

    init(
        sync: CoupleSyncService = LocalCoupleSyncService(),
        photoStore: SpotPhotoStore = .shared,
        api: PairFitClient = PairFitClient()
    ) {
        self.sync = sync
        self.photoStore = photoStore
        self.api = api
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
        do {
            snapshot = try await sync.loadSnapshot()
            keepsStoredSnapshot = false
        } catch {
            keepsStoredSnapshot = true
            statusMessage = "保存データを読み込めませんでした"
            isLoaded = true
            return
        }
        restoreDemoPhotosIfNeeded()
        isLoaded = true
        await persist()
    }

    func loadHomeSummary(period: HomeBattlePeriod) async {
        if ProcessInfo.processInfo.environment[ApiConst.testEnvKey] != nil {
            return
        }
        homeLoadID += 1
        let loadID = homeLoadID
        do {
            let summary = try await api.getHomeSummary(period: period)
            applyHomeScreen(HomeSummaryMapper.map(summary), loadID: loadID)
        } catch {
            applyHomeScreen(nil, loadID: loadID)
        }
    }

    func applyHomeScreen(_ screen: HomeScreenData?, loadID: Int) {
        guard loadID == homeLoadID else { return }
        homeScreen = screen
    }

    func beginHomeLoad() -> Int {
        homeLoadID += 1
        return homeLoadID
    }

    func refreshHealthDistance() async {
        let health = await healthKit.weeklyWalkingDistanceKm()
        snapshot.myWeeklyDistanceKm = health.km
        snapshot.myMonthlyDistanceKm = max(snapshot.myMonthlyDistanceKm, health.km)
        snapshot.myLifetimeDistanceKm = max(snapshot.myLifetimeDistanceKm, snapshot.myMonthlyDistanceKm)
        snapshot.usedHealthKitFallback = health.usedFallback
        applyHealthKitWalkingDistance(weeklyKm: health.km, usedFallback: health.usedFallback)
        await persist()
    }

    func completeOnboarding(_ input: OnboardingProfileInput) {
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
        snapshot.hasCompletedOnboarding = true
        selectedTab = .home
        Task { await persist() }
    }

    func persist() async {
        if keepsStoredSnapshot { return }
        do {
            try await sync.saveSnapshot(snapshot)
        } catch {
            statusMessage = "保存に失敗しました"
        }
    }

    func updateDisplayName(_ name: String) {
        guard !keepsStoredSnapshot else { return }
        snapshot.profile.displayName = ProfileIdentity.normalizedDisplayName(name)
        Task { await persist() }
    }

    func updateResidence(_ area: ResidenceArea) {
        snapshot.profile.residence = area.normalized()
        Task { await persist() }
    }

    func updateGender(_ gender: Gender) {
        snapshot.profile.applyGender(gender)
        Task { await persist() }
    }

    func updateImageColor(_ color: ImageColor) {
        snapshot.profile.selectImageColor(color)
        Task { await persist() }
    }

    func updateHeight(_ cm: Double) {
        snapshot.profile.heightCm = BodyMetrics.clampedHeight(cm)
        Task { await persist() }
    }

    func updateWeight(_ kg: Double) {
        snapshot.profile.weightKg = BodyMetrics.clampedWeight(kg)
        Task { await persist() }
    }

    func updateTargetWeight(_ kg: Double) {
        snapshot.profile.targetWeightKg = BodyMetrics.clampedWeight(kg)
        Task { await persist() }
    }

    func nudgeWeight(_ delta: Double) {
        updateWeight(snapshot.profile.weightKg + delta)
    }

    func recordWeight(_ kg: Double) {
        guard !keepsStoredSnapshot else { return }
        snapshot.profile.weightKg = BodyMetrics.clampedWeight(kg)
        let log = WeightLog(weightKg: snapshot.profile.weightKg)
        snapshot.weightLogs.insert(log, at: 0)
        statusMessage = "体重 \(PrivacySharing.formatKg(log.weightKg)) を記録しました"
        Task { await persist() }
    }

    func logWeightNow() {
        recordWeight(snapshot.profile.weightKg)
    }

    func sendCheer(emoji: String, label: String) {
        let stamp = CheerStamp(emoji: emoji, label: label, fromMe: true)
        snapshot.stamps.insert(stamp, at: 0)
        Task {
            try? await sync.sendCheer(stamp)
            await persist()
        }
    }

    func saveRoute(_ route: WalkRoute) {
        guard !keepsStoredSnapshot else { return }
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
        snapshot.myMonthlyDistanceKm = PrivacySharing.roundedTenth(snapshot.myMonthlyDistanceKm + credited.distanceKm)
        snapshot.myLifetimeDistanceKm = PrivacySharing.roundedTenth(snapshot.myLifetimeDistanceKm + credited.distanceKm)
        if snapshot.usedHealthKitFallback, credited.startedAt >= HealthKitService.currentWeekStart() {
            snapshot.myWeeklyDistanceKm = PrivacySharing.roundedTenth(snapshot.myWeeklyDistanceKm + credited.distanceKm)
        }
        Task { await persist() }
    }

    func deleteRoute(id: UUID) {
        guard !keepsStoredSnapshot else { return }
        guard let route = snapshot.routes.first(where: { $0.id == id }) else { return }
        snapshot.routes.removeAll { $0.id == id }
        reverseRouteCredit(route)
        snapshot.journey.holdDeletedWalkForHealthKit(route, weekStart: HealthKitService.currentWeekStart())
        Task { await persist() }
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

    func thumbnailFileName(for route: WalkRoute) -> String? {
        spots(for: route).first(where: \.hasPhotos)?.photoFileNames.first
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
        snapshot.journey.select(id)
        Task { await persist() }
    }

    func selectDisplayedJourneyCourse(_ id: JourneyCourseID) {
        snapshot.journey.selectDisplayedCourse(id)
        Task { await persist() }
    }

    func resetJourneyCourse(_ id: JourneyCourseID) {
        guard !keepsStoredSnapshot else { return }
        snapshot.journey.reset(id)
        Task { await persist() }
    }

    func resetAllJourneyCourses() {
        snapshot.journey.resetAll()
        Task { await persist() }
    }

    func addSpot(name: String, memo: String, point: GeoPoint, photoFileNames: [String] = []) {
        guard !keepsStoredSnapshot else { return }
        let spot = FavoriteSpot(name: name, memo: memo, point: point, photoFileNames: photoFileNames)
        snapshot.spots.insert(spot, at: 0)
        Task { await persist() }
    }

    func pinSpot(at point: GeoPoint) {
        addSpot(name: FavoriteSpot.defaultName, memo: "", point: point)
    }

    func updateSpot(_ spot: FavoriteSpot) {
        guard !keepsStoredSnapshot else { return }
        guard let index = snapshot.spots.firstIndex(where: { $0.id == spot.id }) else { return }
        let previous = snapshot.spots[index]
        let removed = Set(previous.photoFileNames).subtracting(spot.photoFileNames)
        photoStore.deleteAll(Array(removed))
        snapshot.spots[index] = spot
        Task { await persist() }
    }

    func deleteSpot(id: UUID) {
        guard !keepsStoredSnapshot else { return }
        guard let spot = snapshot.spots.first(where: { $0.id == id }) else { return }
        photoStore.deleteAll(spot.photoFileNames)
        snapshot.spots.removeAll { $0.id == id }
        Task { await persist() }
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
        shareURL = try? await sync.makeShareURL()
    }
}
