import Foundation
import CoreLocation

enum Gender: String, Codable, CaseIterable, Identifiable {
    case female
    case male
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .female: return "女性"
        case .male: return "男性"
        case .other: return "その他"
        }
    }

    /// 線画アバターは男女の素材だけなので、その他は女性側の素材を使う。
    var avatarGender: Gender {
        self == .male ? .male : .female
    }
}

struct UserProfile: Codable, Equatable, ImageColorOwning {
    var displayName: String
    var partnerName: String
    var gender: Gender
    var imageColor: ImageColor
    var imageColorManuallySet: Bool
    var heightCm: Double
    var weightKg: Double
    var targetWeightKg: Double
    var privacyLevel: PrivacyLevel
    var monthStartWeightKg: Double
    var residence: ResidenceArea

    var bmi: Double {
        BMICalculator.bmi(weightKg: weightKg, heightCm: heightCm)
    }

    var bmiStage: BMIStage {
        BMICalculator.stage(for: bmi)
    }

    static let demo = UserProfile(
        displayName: "",
        partnerName: "",
        gender: .female,
        imageColor: .terracotta,
        imageColorManuallySet: false,
        heightCm: 165,
        weightKg: 77.3,
        targetWeightKg: 58.0,
        privacyLevel: .deltaOnly,
        monthStartWeightKg: 78.7,
        residence: .unset
    )

    enum CodingKeys: String, CodingKey {
        case displayName, partnerName, gender, imageColor, imageColorManuallySet
        case heightCm, weightKg
        case targetWeightKg, privacyLevel, monthStartWeightKg, residence
    }

    init(
        displayName: String,
        partnerName: String,
        gender: Gender,
        imageColor: ImageColor? = nil,
        imageColorManuallySet: Bool = false,
        heightCm: Double,
        weightKg: Double,
        targetWeightKg: Double,
        privacyLevel: PrivacyLevel,
        monthStartWeightKg: Double,
        residence: ResidenceArea = .unset
    ) {
        self.displayName = displayName
        self.partnerName = partnerName
        self.gender = gender
        self.imageColor = imageColor ?? ImageColor.defaultColor(for: gender)
        self.imageColorManuallySet = imageColorManuallySet
        self.heightCm = heightCm
        self.weightKg = weightKg
        self.targetWeightKg = targetWeightKg
        self.privacyLevel = privacyLevel
        self.monthStartWeightKg = monthStartWeightKg
        self.residence = residence
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        displayName = try container.decode(String.self, forKey: .displayName)
        partnerName = try container.decode(String.self, forKey: .partnerName)
        gender = try container.decode(Gender.self, forKey: .gender)
        imageColor = try container.decodeIfPresent(ImageColor.self, forKey: .imageColor)
            ?? ImageColor.defaultColor(for: gender)
        imageColorManuallySet = try container.decodeIfPresent(Bool.self, forKey: .imageColorManuallySet) ?? false
        heightCm = try container.decode(Double.self, forKey: .heightCm)
        weightKg = try container.decode(Double.self, forKey: .weightKg)
        privacyLevel = try container.decode(PrivacyLevel.self, forKey: .privacyLevel)
        monthStartWeightKg = try container.decode(Double.self, forKey: .monthStartWeightKg)
        targetWeightKg = try container.decodeIfPresent(Double.self, forKey: .targetWeightKg) ?? monthStartWeightKg
        residence = try container.decodeIfPresent(ResidenceArea.self, forKey: .residence) ?? .unset
    }
}

struct WeightLog: Codable, Equatable, Identifiable {
    var id: UUID
    var date: Date
    var weightKg: Double

    init(id: UUID = UUID(), date: Date = Date(), weightKg: Double) {
        self.id = id
        self.date = date
        self.weightKg = PrivacySharing.roundedTenth(weightKg)
    }
}

struct CheerStamp: Codable, Equatable, Identifiable {
    var id: UUID
    var emoji: String
    var label: String
    var sentAt: Date
    var fromMe: Bool

    init(id: UUID = UUID(), emoji: String, label: String, sentAt: Date = Date(), fromMe: Bool = true) {
        self.id = id
        self.emoji = emoji
        self.label = label
        self.sentAt = sentAt
        self.fromMe = fromMe
    }

    static let catalog: [(emoji: String, label: String)] = [
        ("💪", "がんばれ"),
        ("👏", "いいね"),
        ("🔥", "ファイト"),
        ("✨", "すごい"),
        ("🥰", "だいすき"),
        ("🚶", "あるこう")
    ]
}

struct GeoPoint: Codable, Equatable, Hashable {
    var latitude: Double
    var longitude: Double

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }

    init(_ coordinate: CLLocationCoordinate2D) {
        self.latitude = coordinate.latitude
        self.longitude = coordinate.longitude
    }
}

struct WalkRoute: Codable, Equatable, Identifiable {
    var id: UUID
    var name: String
    var startedAt: Date
    var endedAt: Date
    var points: [GeoPoint]
    var distanceKm: Double
    /// 旅チャレンジへ反映したコース。未反映なら nil。
    var appliedJourneyCourseID: JourneyCourseID?
    /// 保存時に距離を足した挑戦中コース。削除時に戻す。
    var appliedJourneyCourseIDs: [JourneyCourseID]
    /// この散歩に紐づくスポット。
    var spotIDs: [UUID]
    /// サーバー上の散歩 ID。未送信なら nil。
    var remoteID: String?
    /// 一覧応答のスポット件数。詳細未取得でも履歴に出す。
    var listSpotCount: Int?
    /// 一覧応答のサムネイル URL。
    var listThumbnailURL: String?

    var durationSeconds: TimeInterval {
        max(0, endedAt.timeIntervalSince(startedAt))
    }

    init(
        id: UUID = UUID(),
        name: String,
        startedAt: Date,
        endedAt: Date = Date(),
        points: [GeoPoint],
        distanceKm: Double,
        appliedJourneyCourseID: JourneyCourseID? = nil,
        appliedJourneyCourseIDs: [JourneyCourseID] = [],
        spotIDs: [UUID] = [],
        remoteID: String? = nil,
        listSpotCount: Int? = nil,
        listThumbnailURL: String? = nil
    ) {
        self.id = id
        self.name = name
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.points = points
        self.distanceKm = distanceKm
        self.appliedJourneyCourseID = appliedJourneyCourseID
        self.appliedJourneyCourseIDs = appliedJourneyCourseIDs
        self.spotIDs = spotIDs
        self.remoteID = remoteID
        self.listSpotCount = listSpotCount
        self.listThumbnailURL = listThumbnailURL
    }

    enum CodingKeys: String, CodingKey {
        case id, name, startedAt, endedAt, points, distanceKm
        case appliedJourneyCourseID, appliedJourneyCourseIDs, spotIDs, remoteID
        case listSpotCount, listThumbnailURL
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        startedAt = try container.decode(Date.self, forKey: .startedAt)
        endedAt = try container.decode(Date.self, forKey: .endedAt)
        points = try container.decode([GeoPoint].self, forKey: .points)
        distanceKm = try container.decode(Double.self, forKey: .distanceKm)
        appliedJourneyCourseID = try container.decodeIfPresent(JourneyCourseID.self, forKey: .appliedJourneyCourseID)
        appliedJourneyCourseIDs = try container.decodeIfPresent([JourneyCourseID].self, forKey: .appliedJourneyCourseIDs) ?? []
        spotIDs = try container.decodeIfPresent([UUID].self, forKey: .spotIDs) ?? []
        remoteID = try container.decodeIfPresent(String.self, forKey: .remoteID)
        listSpotCount = try container.decodeIfPresent(Int.self, forKey: .listSpotCount)
        listThumbnailURL = try container.decodeIfPresent(String.self, forKey: .listThumbnailURL)
    }
}

enum WalkRouteFormatting {
    static func distanceText(_ km: Double) -> String {
        String(format: "%.2f km", km)
    }

    static func durationText(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded()))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        if hours > 0 {
            return "\(hours)時間\(minutes)分"
        }
        if minutes > 0 {
            return "\(minutes)分"
        }
        return "\(total)秒"
    }

    static func elapsedClock(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%02d:%02d", minutes, secs)
    }

    static func dateText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ja_JP")
        formatter.dateFormat = "M月d日"
        return formatter.string(from: date)
    }

    static func paceText(distanceKm: Double, durationSeconds: TimeInterval) -> String {
        guard distanceKm > 0.01, durationSeconds > 0 else { return "—" }
        let minutesPerKm = (durationSeconds / 60) / distanceKm
        let minutes = Int(minutesPerKm)
        let seconds = Int(((minutesPerKm - Double(minutes)) * 60).rounded())
        if seconds == 60 {
            return "\(minutes + 1)分00秒/km"
        }
        return String(format: "%d分%02d秒/km", minutes, seconds)
    }
}

struct WalkStartCountdown: Equatable {
    private(set) var remaining: Int?

    var isActive: Bool { remaining != nil }

    mutating func begin() {
        remaining = 3
    }

    /// 1秒進める。`1` の次で記録開始なら true。
    mutating func advance() -> Bool {
        guard let remaining else { return false }
        if remaining <= 1 {
            self.remaining = nil
            return true
        }
        self.remaining = remaining - 1
        return false
    }

    mutating func cancel() {
        remaining = nil
    }
}

struct WalkSummary: Equatable, Identifiable {
    var route: WalkRoute
    var spots: [FavoriteSpot]

    var id: UUID { route.id }

    var paceText: String {
        WalkRouteFormatting.paceText(
            distanceKm: route.distanceKm,
            durationSeconds: route.durationSeconds
        )
    }
}

struct FavoriteSpot: Codable, Equatable, Identifiable {
    var id: UUID
    var name: String
    var memo: String
    var point: GeoPoint
    var createdAt: Date
    var photoFileNames: [String]
    /// 写真に対応する S3 キー。ローカル写真は空。
    var photoKeys: [String]
    /// サーバー上のスポット ID。未送信なら nil。
    var remoteID: String?

    static let defaultName = "お気に入りスポット"
    static let demoMemo = "夕焼けがきれいだった川沿いのベンチ。今度コーヒー持ってまた来たい"
    static let demoPhotoFileNames = [
        "demo_riverside_bench.jpg",
        "demo_riverside_path.jpg"
    ]

    var hasPhotos: Bool { !photoFileNames.isEmpty }
    var hasMemo: Bool { !memo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    init(
        id: UUID = UUID(),
        name: String,
        memo: String,
        point: GeoPoint,
        createdAt: Date = Date(),
        photoFileNames: [String] = [],
        photoKeys: [String] = [],
        remoteID: String? = nil
    ) {
        self.id = id
        self.name = name
        self.memo = memo
        self.point = point
        self.createdAt = createdAt
        self.photoFileNames = photoFileNames
        self.photoKeys = photoKeys
        self.remoteID = remoteID
    }

    enum CodingKeys: String, CodingKey {
        case id, name, memo, point, createdAt, photoFileNames, photoKeys, remoteID
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        memo = try container.decodeIfPresent(String.self, forKey: .memo) ?? ""
        point = try container.decode(GeoPoint.self, forKey: .point)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        photoFileNames = try container.decodeIfPresent([String].self, forKey: .photoFileNames) ?? []
        photoKeys = try container.decodeIfPresent([String].self, forKey: .photoKeys) ?? []
        remoteID = try container.decodeIfPresent(String.self, forKey: .remoteID)
    }

    func remainingPhotoKeys(keeping names: [String], keys: [String] = []) -> [String] {
        if !keys.isEmpty, !photoKeys.isEmpty {
            return photoKeys.filter { keys.contains($0) }
        }
        return zip(photoFileNames, photoKeys).compactMap { name, key in
            names.contains(name) ? key : nil
        }
    }

    func photoFileNames(matching keys: [String], fallback: [String]) -> [String] {
        guard !keys.isEmpty else { return fallback }
        var names = keys.enumerated().map { index, key in
            if let found = photoKeys.firstIndex(of: key), photoFileNames.indices.contains(found) {
                return photoFileNames[found]
            }
            return fallback.indices.contains(index) ? fallback[index] : key
        }
        for name in fallback where !names.contains(name) && !SpotPhotoStore.isRemote(name) {
            names.append(name)
        }
        return names
    }
}

struct PartnerSnapshot: Codable, Equatable, ImageColorOwning {
    var displayName: String
    var weeklyDistanceKm: Double
    var monthWeightDeltaKg: Double
    var monthStartWeightKg: Double
    var currentWeightKg: Double
    var privacyLevel: PrivacyLevel
    var gender: Gender
    var imageColor: ImageColor
    var imageColorManuallySet: Bool
    var heightCm: Double
    var weightLogs: [WeightLog]
    var journeyDistancesKm: [String: Double]
    var monthlyDistanceKm: Double
    var lifetimeDistanceKm: Double

    var bmi: Double {
        BMICalculator.bmi(weightKg: currentWeightKg, heightCm: heightCm)
    }

    func journeyDistance(for id: JourneyCourseID) -> Double {
        journeyDistancesKm[id.rawValue] ?? 0
    }

    static let demo = PartnerSnapshot(
        displayName: "",
        weeklyDistanceKm: 14.2,
        monthWeightDeltaKg: -0.9,
        monthStartWeightKg: 70.4,
        currentWeightKg: 69.5,
        privacyLevel: .deltaOnly,
        gender: .male,
        imageColor: .slateBlue,
        imageColorManuallySet: false,
        heightCm: 175,
        weightLogs: [],
        journeyDistancesKm: ["kanto": 31.2, "japan": 168.0],
        monthlyDistanceKm: 26.8,
        lifetimeDistanceKm: 58.3
    )

    enum CodingKeys: String, CodingKey {
        case displayName, weeklyDistanceKm, monthWeightDeltaKg
        case monthStartWeightKg, currentWeightKg, privacyLevel
        case gender, imageColor, imageColorManuallySet, heightCm, weightLogs, journeyDistancesKm
        case monthlyDistanceKm, lifetimeDistanceKm
    }

    init(
        displayName: String,
        weeklyDistanceKm: Double,
        monthWeightDeltaKg: Double,
        monthStartWeightKg: Double,
        currentWeightKg: Double,
        privacyLevel: PrivacyLevel,
        gender: Gender = .male,
        imageColor: ImageColor? = nil,
        imageColorManuallySet: Bool = false,
        heightCm: Double = 175,
        weightLogs: [WeightLog] = [],
        journeyDistancesKm: [String: Double] = [:],
        monthlyDistanceKm: Double? = nil,
        lifetimeDistanceKm: Double? = nil
    ) {
        self.displayName = displayName
        self.weeklyDistanceKm = weeklyDistanceKm
        self.monthWeightDeltaKg = monthWeightDeltaKg
        self.monthStartWeightKg = monthStartWeightKg
        self.currentWeightKg = currentWeightKg
        self.privacyLevel = privacyLevel
        self.gender = gender
        self.imageColor = imageColor ?? ImageColor.defaultColor(for: gender)
        self.imageColorManuallySet = imageColorManuallySet
        self.heightCm = heightCm
        self.weightLogs = weightLogs
        self.journeyDistancesKm = journeyDistancesKm
        self.monthlyDistanceKm = monthlyDistanceKm ?? weeklyDistanceKm
        self.lifetimeDistanceKm = lifetimeDistanceKm ?? self.monthlyDistanceKm
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        displayName = try container.decode(String.self, forKey: .displayName)
        weeklyDistanceKm = try container.decode(Double.self, forKey: .weeklyDistanceKm)
        monthWeightDeltaKg = try container.decode(Double.self, forKey: .monthWeightDeltaKg)
        monthStartWeightKg = try container.decode(Double.self, forKey: .monthStartWeightKg)
        currentWeightKg = try container.decode(Double.self, forKey: .currentWeightKg)
        privacyLevel = try container.decode(PrivacyLevel.self, forKey: .privacyLevel)
        gender = try container.decodeIfPresent(Gender.self, forKey: .gender) ?? .male
        imageColor = try container.decodeIfPresent(ImageColor.self, forKey: .imageColor)
            ?? ImageColor.defaultColor(for: gender)
        imageColorManuallySet = try container.decodeIfPresent(Bool.self, forKey: .imageColorManuallySet) ?? false
        heightCm = try container.decodeIfPresent(Double.self, forKey: .heightCm) ?? 175
        weightLogs = try container.decodeIfPresent([WeightLog].self, forKey: .weightLogs) ?? []
        journeyDistancesKm = try container.decodeIfPresent([String: Double].self, forKey: .journeyDistancesKm) ?? [:]
        monthlyDistanceKm = try container.decodeIfPresent(Double.self, forKey: .monthlyDistanceKm) ?? weeklyDistanceKm
        lifetimeDistanceKm = try container.decodeIfPresent(Double.self, forKey: .lifetimeDistanceKm) ?? monthlyDistanceKm
    }
}

struct CoupleSnapshot: Codable, Equatable {
    var profile: UserProfile
    var partner: PartnerSnapshot
    var weightLogs: [WeightLog]
    var stamps: [CheerStamp]
    var routes: [WalkRoute]
    var spots: [FavoriteSpot]
    var myWeeklyDistanceKm: Double
    var myMonthlyDistanceKm: Double
    var myLifetimeDistanceKm: Double
    var usedHealthKitFallback: Bool
    var journey: JourneyState
    var hasCompletedOnboarding: Bool
    var remoteUUIDs: [String: String]
    var demoSeedIDs: [String]

    init(
        profile: UserProfile,
        partner: PartnerSnapshot,
        weightLogs: [WeightLog],
        stamps: [CheerStamp],
        routes: [WalkRoute],
        spots: [FavoriteSpot],
        myWeeklyDistanceKm: Double,
        myMonthlyDistanceKm: Double? = nil,
        myLifetimeDistanceKm: Double? = nil,
        usedHealthKitFallback: Bool,
        journey: JourneyState = .empty,
        hasCompletedOnboarding: Bool = true,
        remoteUUIDs: [String: String] = [:],
        demoSeedIDs: [String] = []
    ) {
        self.profile = profile
        self.partner = partner
        self.weightLogs = weightLogs
        self.stamps = stamps
        self.routes = routes
        self.spots = spots
        self.myWeeklyDistanceKm = myWeeklyDistanceKm
        self.myMonthlyDistanceKm = myMonthlyDistanceKm ?? myWeeklyDistanceKm
        self.myLifetimeDistanceKm = myLifetimeDistanceKm ?? self.myMonthlyDistanceKm
        self.usedHealthKitFallback = usedHealthKitFallback
        self.journey = journey
        self.hasCompletedOnboarding = hasCompletedOnboarding
        self.remoteUUIDs = remoteUUIDs
        self.demoSeedIDs = demoSeedIDs
    }

    enum CodingKeys: String, CodingKey {
        case profile, partner, weightLogs, stamps, routes, spots
        case myWeeklyDistanceKm, myMonthlyDistanceKm, myLifetimeDistanceKm
        case usedHealthKitFallback, journey, hasCompletedOnboarding, remoteUUIDs, demoSeedIDs
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        profile = try container.decode(UserProfile.self, forKey: .profile)
        partner = try container.decode(PartnerSnapshot.self, forKey: .partner)
        weightLogs = try container.decode([WeightLog].self, forKey: .weightLogs)
        stamps = try container.decode([CheerStamp].self, forKey: .stamps)
        routes = try container.decode([WalkRoute].self, forKey: .routes)
        spots = try container.decode([FavoriteSpot].self, forKey: .spots)
        myWeeklyDistanceKm = try container.decode(Double.self, forKey: .myWeeklyDistanceKm)
        myMonthlyDistanceKm = try container.decodeIfPresent(Double.self, forKey: .myMonthlyDistanceKm) ?? myWeeklyDistanceKm
        myLifetimeDistanceKm = try container.decodeIfPresent(Double.self, forKey: .myLifetimeDistanceKm) ?? myMonthlyDistanceKm
        usedHealthKitFallback = try container.decode(Bool.self, forKey: .usedHealthKitFallback)
        journey = try container.decodeIfPresent(JourneyState.self, forKey: .journey) ?? .empty
        hasCompletedOnboarding = try container.decodeIfPresent(Bool.self, forKey: .hasCompletedOnboarding) ?? true
        remoteUUIDs = try container.decodeIfPresent([String: String].self, forKey: .remoteUUIDs) ?? [:]
        demoSeedIDs = try container.decodeIfPresent([String].self, forKey: .demoSeedIDs) ?? []
    }

    static let demoWalkNames: Set<String> = [
        "皇居外苑〜丸の内",
        "隅田川テラス夕暮れ散歩",
        "代々木公園おさんぽ"
    ]

    var demoSeedIDSet: Set<String> { Set(demoSeedIDs) }

    mutating func rememberDemoSeedIfNeeded(includeWeights: Bool = false) {
        guard demoSeedIDs.isEmpty else { return }
        let demoWalks = routes.filter { $0.remoteID == nil && Self.demoWalkNames.contains($0.name) }
        let demoSpots = spots.filter {
            $0.remoteID == nil
                && $0.name == "川沿いのベンチ"
                && $0.photoFileNames == FavoriteSpot.demoPhotoFileNames
        }
        guard !demoWalks.isEmpty || !demoSpots.isEmpty else { return }
        var ids = demoWalks.map(\.id.uuidString) + demoSpots.map(\.id.uuidString)
        if includeWeights || !hasCompletedOnboarding {
            ids += weightLogs.map(\.id.uuidString)
        }
        demoSeedIDs = ids
    }

    mutating func forgetDemoSeed(_ id: UUID) {
        demoSeedIDs.removeAll { $0 == id.uuidString }
    }

    static let demo: CoupleSnapshot = {
        let calendar = Calendar.current
        let now = Date()
        let bench = FavoriteSpot(
            name: "川沿いのベンチ",
            memo: FavoriteSpot.demoMemo,
            point: GeoPoint(latitude: 35.6812, longitude: 139.7671),
            createdAt: calendar.date(byAdding: .day, value: -8, to: now) ?? now,
            photoFileNames: FavoriteSpot.demoPhotoFileNames
        )
        var partner = PartnerSnapshot.demo
        partner.weightLogs = HomeDashboardMetrics.demoHistoryWeightLogs(
            now: now,
            startKg: 72.6,
            monthKg: 70.9,
            weekKg: 69.9,
            calendar: calendar
        ) + HomeDashboardMetrics.demoWeekWeightLogs(
            now: now,
            baselineKg: 69.9,
            currentKg: 69.5,
            calendar: calendar
        )
        var snapshot = CoupleSnapshot(
            profile: .demo,
            partner: partner,
            weightLogs: HomeDashboardMetrics.demoHistoryWeightLogs(
                now: now,
                startKg: 81.5,
                monthKg: 79.2,
                weekKg: 77.9,
                calendar: calendar
            ) + [
                WeightLog(date: calendar.date(byAdding: .day, value: -20, to: now) ?? now, weightKg: 78.7)
            ] + HomeDashboardMetrics.demoWeekWeightLogs(
                now: now,
                baselineKg: 77.9,
                currentKg: 77.3,
                calendar: calendar
            ),
            stamps: [
                CheerStamp(emoji: "💪", label: "がんばれ", sentAt: now.addingTimeInterval(-3600), fromMe: false)
            ],
            routes: demoRoutes(now: now, calendar: calendar, benchSpotID: bench.id),
            spots: [bench],
            myWeeklyDistanceKm: 18.4,
            myMonthlyDistanceKm: 32.6,
            myLifetimeDistanceKm: 71.4,
            usedHealthKitFallback: true,
            journey: JourneyState(
                selectedCourseID: .kanto,
                activeCourseIDs: [.kanto, .japan],
                distancesKm: ["kanto": 18.4, "japan": 142.6]
            )
        )
        snapshot.rememberDemoSeedIfNeeded(includeWeights: true)
        return snapshot
    }()

    /// アカウント削除後に残す、記録のない初期状態。
    static var clearedAfterAccountDeletion: CoupleSnapshot {
        CoupleSnapshot(
            profile: .demo,
            partner: PartnerSnapshot(
                displayName: "",
                weeklyDistanceKm: 0,
                monthWeightDeltaKg: 0,
                monthStartWeightKg: 0,
                currentWeightKg: 0,
                privacyLevel: .deltaOnly
            ),
            weightLogs: [],
            stamps: [],
            routes: [],
            spots: [],
            myWeeklyDistanceKm: 0,
            myMonthlyDistanceKm: 0,
            myLifetimeDistanceKm: 0,
            usedHealthKitFallback: false,
            journey: .empty,
            hasCompletedOnboarding: false,
            remoteUUIDs: [:],
            demoSeedIDs: []
        )
    }

    /// 初回シード用の過去散歩。今週の歩行距離集計に入らない日付にする。
    static func demoRoutes(now: Date = Date(), calendar: Calendar = .current, benchSpotID: UUID) -> [WalkRoute] {
        func day(_ offset: Int, hour: Int, minute: Int) -> Date {
            let base = calendar.date(byAdding: .day, value: offset, to: now) ?? now
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: base) ?? base
        }

        let imperialStart = day(-8, hour: 16, minute: 10)
        let sumidaStart = day(-12, hour: 17, minute: 20)
        let yoyogiStart = day(-16, hour: 10, minute: 5)

        return [
            WalkRoute(
                name: "皇居外苑〜丸の内",
                startedAt: imperialStart,
                endedAt: imperialStart.addingTimeInterval(32 * 60),
                points: [
                    GeoPoint(latitude: 35.6798, longitude: 139.7586),
                    GeoPoint(latitude: 35.6814, longitude: 139.7608),
                    GeoPoint(latitude: 35.6826, longitude: 139.7634),
                    GeoPoint(latitude: 35.6819, longitude: 139.7662),
                    GeoPoint(latitude: 35.6812, longitude: 139.7671)
                ],
                distanceKm: 2.46,
                spotIDs: [benchSpotID]
            ),
            WalkRoute(
                name: "隅田川テラス夕暮れ散歩",
                startedAt: sumidaStart,
                endedAt: sumidaStart.addingTimeInterval(41 * 60),
                points: [
                    GeoPoint(latitude: 35.7101, longitude: 139.8014),
                    GeoPoint(latitude: 35.7068, longitude: 139.7992),
                    GeoPoint(latitude: 35.7024, longitude: 139.7968),
                    GeoPoint(latitude: 35.6986, longitude: 139.7941)
                ],
                distanceKm: 3.18
            ),
            WalkRoute(
                name: "代々木公園おさんぽ",
                startedAt: yoyogiStart,
                endedAt: yoyogiStart.addingTimeInterval(24 * 60),
                points: [
                    GeoPoint(latitude: 35.6712, longitude: 139.6948),
                    GeoPoint(latitude: 35.6694, longitude: 139.6972),
                    GeoPoint(latitude: 35.6678, longitude: 139.6996),
                    GeoPoint(latitude: 35.6661, longitude: 139.7014)
                ],
                distanceKm: 1.82
            )
        ]
    }
}
