import Foundation
import PairFitAPI

enum ApiId {
    private static var byRemote: [String: UUID] = [:]
    private static var byUUID: [UUID: String] = [:]

    static func uuid(from raw: String) -> UUID {
        if let existing = byRemote[raw] { return existing }
        var candidate = legacyUUID(from: raw)
        var salt = 0
        while let owner = byUUID[candidate], owner != raw {
            salt += 1
            candidate = legacyUUID(from: "\(salt):\(raw)")
        }
        byRemote[raw] = candidate
        byUUID[candidate] = raw
        return candidate
    }

    static func restore(_ map: [String: String]) {
        for (remote, raw) in map {
            guard let id = UUID(uuidString: raw) else { continue }
            byRemote[remote] = id
            byUUID[id] = remote
        }
    }

    static func exported() -> [String: String] {
        byRemote.mapValues(\.uuidString)
    }

    static func reset() {
        byRemote = [:]
        byUUID = [:]
    }

    private static func legacyUUID(from raw: String) -> UUID {
        var listByte = [UInt8](repeating: 0, count: ApiConst.uuidByteCount)
        for (index, byte) in raw.utf8.enumerated() {
            listByte[index % ApiConst.uuidByteCount] ^= byte
        }
        return UUID(uuid: (
            listByte[0], listByte[1], listByte[2], listByte[3],
            listByte[4], listByte[5], listByte[6], listByte[7],
            listByte[8], listByte[9], listByte[10], listByte[11],
            listByte[12], listByte[13], listByte[14], listByte[15]
        ))
    }
}

enum ApiTime {
    static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: ApiConst.posixLocale)
        formatter.dateFormat = ApiConst.dayFormat
        return formatter
    }()

    static let stampFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    static func day(_ date: Date) -> String {
        dayFormatter.string(from: date)
    }

    static func date(day raw: String) -> Date? {
        dayFormatter.date(from: raw)
    }

    static func date(stamp raw: String?) -> Date? {
        guard let raw else { return nil }
        return stampFormatter.date(from: raw)
    }

    static func stamp(_ date: Date) -> String {
        stampFormatter.string(from: date)
    }
}

enum ApiScreenMapper {
    static func applyMe(_ me: Me, to snapshot: inout CoupleSnapshot) {
        if let name = me.name {
            snapshot.profile.displayName = ProfileIdentity.normalizedDisplayName(name)
        }
        if let gender = me.gender {
            snapshot.profile.gender = appGender(gender)
        }
        if let height = me.height_cm {
            snapshot.profile.heightCm = BodyMetrics.clampedHeight(height)
        }
        if let code = me.color_code {
            snapshot.profile.imageColor = imageColor(code)
            snapshot.profile.imageColorManuallySet = true
        }
        if let weight = me.current_weight_kg {
            snapshot.profile.weightKg = BodyMetrics.clampedWeight(weight)
        }
        if let target = me.target_weight_kg {
            snapshot.profile.targetWeightKg = BodyMetrics.clampedWeight(target)
        }
        if let area = me.area, !area.isEmpty {
            snapshot.profile.residence = residence(area, existing: snapshot.profile.residence)
        }
        snapshot.hasCompletedOnboarding = me.profile_registered
    }

    static func applyPair(_ pair: Pair, to snapshot: inout CoupleSnapshot) {
        guard let partner = pair.partner else {
            snapshot.profile.partnerName = ""
            snapshot.partner.displayName = ""
            return
        }
        snapshot.profile.partnerName = partner.name
        snapshot.partner.displayName = partner.name
        if let gender = partner.gender {
            snapshot.partner.gender = appGender(gender)
        }
        if let code = partner.color_code {
            snapshot.partner.imageColor = imageColor(code)
            snapshot.partner.imageColorManuallySet = true
        }
    }

    static func applyWeights(_ history: WeightHistory, to snapshot: inout CoupleSnapshot) {
        snapshot.weightLogs = history.records.compactMap { record in
            guard let date = ApiTime.date(day: record.recorded_date) else { return nil }
            return WeightLog(id: ApiId.uuid(from: record.recorded_date), date: date, weightKg: record.weight_kg)
        }
        if let latest = history.latest_weight_kg {
            snapshot.profile.weightKg = BodyMetrics.clampedWeight(latest)
            if let change = history.change_kg {
                snapshot.profile.monthStartWeightKg = BodyMetrics.clampedWeight(latest - change)
            }
        }
        if let target = history.target_weight_kg {
            snapshot.profile.targetWeightKg = BodyMetrics.clampedWeight(target)
        }
    }

    static func walkRoute(from summary: PairFitAPI.WalkSummary) -> WalkRoute? {
        guard let started = ApiTime.date(stamp: summary.started_at) else { return nil }
        let ended = ApiTime.date(stamp: summary.ended_at)
            ?? started.addingTimeInterval(TimeInterval(summary.duration_sec))
        return WalkRoute(
            id: ApiId.uuid(from: summary.walk_id),
            name: summary.title ?? ApiConst.defaultWalkTitle,
            startedAt: started,
            endedAt: ended,
            points: [],
            distanceKm: Double(summary.distance_m) / ApiConst.metersPerKm,
            remoteID: summary.walk_id,
            listSpotCount: summary.spot_count,
            listThumbnailURL: summary.thumbnail_url
        )
    }

    static func mergedWalk(_ route: WalkRoute, cached: WalkRoute?) -> WalkRoute {
        guard let cached else { return route }
        var merged = route
        merged.id = cached.id
        merged.points = cached.points
        merged.spotIDs = cached.spotIDs
        merged.appliedJourneyCourseID = cached.appliedJourneyCourseID
        merged.appliedJourneyCourseIDs = cached.appliedJourneyCourseIDs
        merged.remoteID = route.remoteID ?? cached.remoteID
        merged.listSpotCount = route.listSpotCount
        merged.listThumbnailURL = route.listThumbnailURL
        return merged
    }

    static func cachedWalk(for route: WalkRoute, in routes: [WalkRoute]) -> WalkRoute? {
        routes.first { $0.remoteID != nil && $0.remoteID == route.remoteID }
            ?? routes.first { $0.id == route.id }
    }

    static func localWalksToKeep(
        _ existing: [WalkRoute],
        remoteIDs: Set<String>,
        creatingIDs: Set<UUID>,
        knownRemoteIDs: Set<String> = [],
        demoIDs: Set<String> = []
    ) -> [WalkRoute] {
        existing.filter { route in
            if route.remoteID == nil, demoIDs.contains(route.id.uuidString) { return false }
            guard let remoteID = route.remoteID else { return true }
            if remoteIDs.contains(remoteID) { return false }
            return creatingIDs.contains(route.id) || !knownRemoteIDs.contains(remoteID)
        }
    }

    static func localSpotsToKeep(
        _ existing: [FavoriteSpot],
        remoteIDs: Set<String>,
        creatingIDs: Set<UUID>,
        knownRemoteIDs: Set<String> = [],
        demoIDs: Set<String> = []
    ) -> [FavoriteSpot] {
        existing.filter { spot in
            if spot.remoteID == nil, demoIDs.contains(spot.id.uuidString) { return false }
            guard let remoteID = spot.remoteID else { return true }
            if remoteIDs.contains(remoteID) { return false }
            return creatingIDs.contains(spot.id) || !knownRemoteIDs.contains(remoteID)
        }
    }

    static func localWeightsToKeep(_ logs: [WeightLog], serverDays: Set<String>) -> [WeightLog] {
        logs.filter { !serverDays.contains(ApiTime.day($0.date)) }
    }

    static func keptSpot(_ spot: FavoriteSpot, existing: [FavoriteSpot]) -> FavoriteSpot {
        guard let old = existing.first(where: { $0.remoteID != nil && $0.remoteID == spot.remoteID }) else {
            return spot
        }
        var kept = spot
        kept.id = old.id
        return kept
    }

    static func localSpotID(remoteID: String, spots: [FavoriteSpot]) -> UUID {
        spots.first { $0.remoteID == remoteID }?.id ?? ApiId.uuid(from: remoteID)
    }

    static func applyWalk(_ detail: WalkDetail, to route: inout WalkRoute) {
        route.name = detail.title ?? route.name
        if let started = ApiTime.date(stamp: detail.started_at) {
            route.startedAt = started
        }
        if let ended = ApiTime.date(stamp: detail.ended_at) {
            route.endedAt = ended
        }
        route.distanceKm = Double(detail.distance_m) / ApiConst.metersPerKm
        route.points = detail.route_geojson.coordinates.compactMap { pair in
            guard pair.count >= ApiConst.geoPairCount else { return nil }
            return GeoPoint(latitude: pair[1], longitude: pair[0])
        }
        route.spotIDs = (detail.spots ?? []).map { ApiId.uuid(from: $0.spot_id) }
        route.remoteID = detail.walk_id
        if let spotCount = detail.spot_count {
            route.listSpotCount = spotCount
        }
    }

    static func protectedWeightDays(
        pending: Set<String>,
        startedPending: Set<String>,
        startedDays: [String: Int],
        currentDays: [String: Int]
    ) -> Set<String> {
        var days = pending.union(startedPending)
        for (day, generation) in currentDays where generation != (startedDays[day] ?? 0) {
            days.insert(day)
        }
        return days
    }

    static func mergedWeights(
        server: [WeightLog],
        local: [WeightLog],
        pendingDays: Set<String>,
        hiddenDays: Set<String>
    ) -> [WeightLog] {
        let blocked = pendingDays.union(hiddenDays)
        var merged = server.filter { !blocked.contains(ApiTime.day($0.date)) }
        merged.append(contentsOf: local.filter { pendingDays.contains(ApiTime.day($0.date)) })
        let serverDays = Set(server.map { ApiTime.day($0.date) })
        merged.append(contentsOf: localWeightsToKeep(local, serverDays: serverDays).filter {
            !blocked.contains(ApiTime.day($0.date))
        })
        return merged.sorted { $0.date > $1.date }
    }

    static func spot(from remote: Spot) -> FavoriteSpot {
        FavoriteSpot(
            id: ApiId.uuid(from: remote.spot_id),
            name: remote.name,
            memo: remote.memo ?? "",
            point: GeoPoint(latitude: remote.lat, longitude: remote.lng),
            createdAt: ApiTime.date(stamp: remote.created_at) ?? Date(),
            photoFileNames: (remote.media ?? []).map(\.url),
            photoKeys: (remote.media ?? []).map(\.s3_key),
            remoteID: remote.spot_id
        )
    }

    static func applyTravel(_ listCourses: [TravelChallenge], to snapshot: inout CoupleSnapshot) {
        var active: [JourneyCourseID] = []
        var displayed: JourneyCourseID?
        for course in listCourses {
            let serverKm = course.me?.total_distance_km ?? 0
            snapshot.journey.distancesKm[course.course_id.rawValue] = snapshot.journey.displayedDistance(
                serverKm: serverKm,
                courseID: course.course_id.rawValue
            )
            snapshot.partner.journeyDistancesKm[course.course_id.rawValue] = course.partner?.total_distance_km ?? 0
            guard let id = JourneyCourseID(rawValue: course.course_id.rawValue) else { continue }
            if course.status != .notStarted {
                active.append(id)
            }
            if course.displayed {
                displayed = id
            }
        }
        if active.isEmpty {
            active = [displayed ?? snapshot.journey.selectedCourseID]
        }
        let selected = displayed.flatMap { active.contains($0) ? $0 : nil } ?? active[0]
        snapshot.journey.selectedCourseID = selected
        snapshot.journey.activeCourseIDs = JourneyCourseID.allCases.filter { active.contains($0) }
        addUnsyncedWalkDistance(to: &snapshot)
    }

    /// 未送信の散歩はサーバー距離に含まれないので、再取得後もコース進捗へ足す。
    static func walksVisible(_ routes: [WalkRoute], hiddenRemoteIDs: Set<String>) -> [WalkRoute] {
        routes.filter { route in
            guard let remoteID = route.remoteID else { return true }
            return !hiddenRemoteIDs.contains(remoteID)
        }
    }

    static func spotsVisible(_ spots: [FavoriteSpot], hiddenRemoteIDs: Set<String>) -> [FavoriteSpot] {
        spots.filter { spot in
            guard let remoteID = spot.remoteID else { return true }
            return !hiddenRemoteIDs.contains(remoteID)
        }
    }

    static func addUnsyncedWalkDistance(to snapshot: inout CoupleSnapshot) {
        for route in snapshot.routes where route.remoteID == nil && route.distanceKm > 0 {
            let courseIDs: [JourneyCourseID]
            if !route.appliedJourneyCourseIDs.isEmpty {
                courseIDs = route.appliedJourneyCourseIDs
            } else if let id = route.appliedJourneyCourseID {
                courseIDs = [id]
            } else {
                continue
            }
            let remaining = snapshot.journey.coursesStillCrediting(route, courseIDs: courseIDs)
            for id in remaining {
                snapshot.journey.add(route.distanceKm, to: id)
            }
        }
    }

    static func meUpdate(from profile: UserProfile, includeCurrentWeight: Bool = false) -> MeUpdate {
        MeUpdate(
            name: profile.resolvedDisplayName,
            gender: apiGender(profile.gender),
            height_cm: profile.heightCm,
            color_code: colorCode(profile.imageColor),
            area: profile.residence.administrativeArea,
            current_weight_kg: includeCurrentWeight ? profile.weightKg : nil,
            target_weight_kg: profile.targetWeightKg
        )
    }

    static func walkInput(from route: WalkRoute, spotIDs: [String]) -> WalkInput {
        WalkInput(
            title: route.name,
            started_at: ApiTime.stamp(route.startedAt),
            ended_at: ApiTime.stamp(route.endedAt),
            distance_m: Int((route.distanceKm * ApiConst.metersPerKm).rounded()),
            duration_sec: Int(route.durationSeconds.rounded()),
            route_geojson: GeoJsonLineString(
                type: .lineString,
                coordinates: route.points.map { [$0.longitude, $0.latitude] }
            ),
            spot_ids: spotIDs.isEmpty ? nil : spotIDs
        )
    }

    static func appGender(_ raw: PairFitAPI.Gender) -> Gender {
        switch raw {
        case .female: return .female
        case .male: return .male
        case .other: return .other
        }
    }

    static func apiGender(_ raw: Gender) -> PairFitAPI.Gender {
        switch raw {
        case .female: return .female
        case .male: return .male
        case .other: return .other
        }
    }

    static func imageColor(_ code: ColorCode) -> ImageColor {
        switch code {
        case .hexC25934: return .terracotta
        case .hex3A668C: return .slateBlue
        case .hex3D6E5E: return .sage
        case .hexB85572: return .rose
        case .hexC3882E: return .amber
        case .hex6B5A8E: return .lavender
        }
    }

    static func colorCode(_ color: ImageColor) -> ColorCode {
        switch color {
        case .terracotta: return .hexC25934
        case .slateBlue: return .hex3A668C
        case .sage: return .hex3D6E5E
        case .rose: return .hexB85572
        case .amber: return .hexC3882E
        case .lavender: return .hex6B5A8E
        }
    }

    static func residence(_ area: String, existing: ResidenceArea = .unset) -> ResidenceArea {
        if existing.administrativeArea == area, existing.countryCode != nil {
            var kept = existing
            kept.administrativeArea = area
            return kept.normalized()
        }
        if let place = ResidenceResolver.fallbackPlaces.first(where: { $0.administrativeArea == area }) {
            return ResidenceArea(
                latitude: nil,
                longitude: nil,
                countryCode: place.countryCode,
                countryName: place.countryName,
                administrativeArea: area,
                subRegion: nil,
                locality: nil,
                granularity: .area
            ).normalized()
        }
        return ResidenceArea(
            latitude: nil,
            longitude: nil,
            countryCode: existing.countryCode ?? ApiConst.japanCountryCode,
            countryName: existing.countryName.isEmpty ? ApiConst.japanCountryName : existing.countryName,
            administrativeArea: area,
            subRegion: nil,
            locality: nil,
            granularity: .area
        ).normalized()
    }
}
