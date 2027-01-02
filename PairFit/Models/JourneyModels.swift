import CoreLocation
import Foundation
import MapKit

enum JourneyCourseID: String, Codable, CaseIterable, Identifiable {
    case kanto
    case japan
    case world

    var id: String { rawValue }

    var title: String {
        switch self {
        case .kanto: return "関東一周"
        case .japan: return "日本一周"
        case .world: return "世界一周"
        }
    }

    var routeResourceName: String { "journey_\(rawValue)" }
}

struct JourneyCheckpoint: Identifiable, Equatable {
    var id: String
    var name: String
    var point: GeoPoint
    var distanceKm: Double
}

struct JourneyCourse: Identifiable, Equatable {
    var id: JourneyCourseID
    var totalKm: Double
    var checkpoints: [JourneyCheckpoint]
    var routePoints: [GeoPoint]

    var title: String { id.title }

    func clampedDistance(_ km: Double) -> Double {
        min(max(km, 0), totalKm)
    }

    func progressRatio(distanceKm: Double) -> Double {
        guard totalKm > 0 else { return 0 }
        return clampedDistance(distanceKm) / totalKm
    }

    func reachedCheckpoints(distanceKm: Double) -> [JourneyCheckpoint] {
        let km = clampedDistance(distanceKm)
        return checkpoints.filter { km + 1e-9 >= $0.distanceKm }
    }

    func nextCheckpoint(distanceKm: Double) -> JourneyCheckpoint? {
        let km = clampedDistance(distanceKm)
        return checkpoints.first { $0.distanceKm > km + 1e-9 }
    }

    func remainingToNextKm(distanceKm: Double) -> Double {
        guard let next = nextCheckpoint(distanceKm: distanceKm) else { return 0 }
        return max(0, next.distanceKm - clampedDistance(distanceKm))
    }

    /// 累計距離に応じて、実道路／大圏ポリライン上を進んだ現在地。
    func position(at distanceKm: Double) -> GeoPoint {
        let km = clampedDistance(distanceKm)
        guard let first = routePoints.first, let last = routePoints.last else {
            return checkpoints.first?.point ?? GeoPoint(latitude: 35.681236, longitude: 139.767125)
        }
        if km <= 0 { return first }
        if km >= totalKm { return last }

        var traveled = 0.0
        for index in 0..<(routePoints.count - 1) {
            let start = routePoints[index]
            let end = routePoints[index + 1]
            let segment = Self.haversineKm(from: start, to: end)
            if traveled + segment >= km - 1e-9 {
                let t = segment > 0 ? (km - traveled) / segment : 0
                return Self.interpolate(from: start, to: end, t: t)
            }
            traveled += segment
        }
        return last
    }

    func splitRoute(at distanceKm: Double) -> (reached: [CLLocationCoordinate2D], remaining: [CLLocationCoordinate2D]) {
        let km = clampedDistance(distanceKm)
        let current = position(at: km)
        guard routePoints.count >= 2 else {
            return ([current.coordinate], [current.coordinate])
        }

        var reached: [CLLocationCoordinate2D] = [routePoints[0].coordinate]
        var remaining: [CLLocationCoordinate2D] = []
        var traveled = 0.0
        var crossed = false

        for index in 0..<(routePoints.count - 1) {
            let start = routePoints[index]
            let end = routePoints[index + 1]
            let segment = Self.haversineKm(from: start, to: end)
            if !crossed && traveled + segment >= km - 1e-9 {
                reached.append(current.coordinate)
                remaining.append(current.coordinate)
                remaining.append(end.coordinate)
                crossed = true
            } else if !crossed {
                reached.append(end.coordinate)
            } else {
                remaining.append(end.coordinate)
            }
            traveled += segment
        }

        if !crossed {
            reached.append(current.coordinate)
            remaining = [current.coordinate]
        }
        return (reached, remaining)
    }

    /// ホームのミニマップ用。ふたりの現在地と、その前後のルートが収まる範囲。
    func homePreviewMapRegion(myDistanceKm: Double, partnerDistanceKm: Double) -> MKCoordinateRegion {
        let myKm = clampedDistance(myDistanceKm)
        let partnerKm = clampedDistance(partnerDistanceKm)
        let startKm = min(myKm, partnerKm)
        let endKm = max(myKm, partnerKm)
        let corridorStart = reachedCheckpoints(distanceKm: startKm).last?.distanceKm ?? 0
        let corridorEnd = nextCheckpoint(distanceKm: endKm)?.distanceKm ?? endKm

        var points = [position(at: myKm), position(at: partnerKm)]
        points.append(contentsOf: routeSlice(from: corridorStart, through: corridorEnd))
        if let previous = reachedCheckpoints(distanceKm: startKm).last {
            points.append(previous.point)
        }
        if let next = nextCheckpoint(distanceKm: endKm) {
            points.append(next.point)
        }

        guard let first = points.first else {
            return MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: 35.681236, longitude: 139.767125),
                span: MKCoordinateSpan(latitudeDelta: 0.28, longitudeDelta: 0.28)
            )
        }
        var minLat = first.latitude
        var maxLat = first.latitude
        var minLon = first.longitude
        var maxLon = first.longitude
        for point in points.dropFirst() {
            minLat = min(minLat, point.latitude)
            maxLat = max(maxLat, point.latitude)
            minLon = min(minLon, point.longitude)
            maxLon = max(maxLon, point.longitude)
        }

        // 関東は東京〜横浜を寄せ、日本一周と世界一周はふたりの現在地が切れない範囲にする。
        let latPadding: Double
        let lonPadding: Double
        let minLatSpan: Double
        let minLonSpan: Double
        let maxSpan: Double
        let southShift: Double
        switch id {
        case .kanto:
            latPadding = 0.07
            lonPadding = 0.04
            minLatSpan = 0.40
            minLonSpan = 0.24
            maxSpan = 0.72
            southShift = 0.06
        case .japan:
            latPadding = 0.28
            lonPadding = 0.28
            minLatSpan = 0.55
            minLonSpan = 0.55
            maxSpan = 18
            southShift = 0.03
        case .world:
            latPadding = 1.2
            lonPadding = 1.2
            minLatSpan = 4.0
            minLonSpan = 4.0
            maxSpan = 60
            southShift = 0.02
        }
        let fittedLat = (maxLat - minLat) + latPadding * 2
        let fittedLon = (maxLon - minLon) + lonPadding * 2
        let latDelta = min(max(fittedLat, minLatSpan), max(maxSpan, fittedLat))
        let lonDelta = min(max(fittedLon, minLonSpan), max(maxSpan, fittedLon))
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(
                latitude: (minLat + maxLat) / 2 - latDelta * southShift,
                longitude: (minLon + maxLon) / 2
            ),
            span: MKCoordinateSpan(latitudeDelta: latDelta, longitudeDelta: lonDelta)
        )
    }

    func routeSlice(from startKm: Double, through endKm: Double) -> [GeoPoint] {
        guard routePoints.count >= 2 else { return routePoints }
        let start = clampedDistance(startKm)
        let end = max(start, clampedDistance(endKm))
        var slice: [GeoPoint] = [position(at: start)]
        var traveled = 0.0
        for index in 0..<(routePoints.count - 1) {
            let segment = Self.haversineKm(from: routePoints[index], to: routePoints[index + 1])
            let nextTraveled = traveled + segment
            if nextTraveled + 1e-9 >= start && traveled <= end + 1e-9 {
                slice.append(routePoints[index + 1])
            }
            traveled = nextTraveled
            if traveled > end + 1e-9 { break }
        }
        slice.append(position(at: end))
        return slice
    }

    func pairMapRegion(myDistanceKm: Double, partnerDistanceKm: Double) -> MKCoordinateRegion {
        let myPoint = position(at: myDistanceKm)
        let partnerPoint = position(at: partnerDistanceKm)
        var points = [myPoint, partnerPoint]
        let farthest = max(clampedDistance(myDistanceKm), clampedDistance(partnerDistanceKm))
        if let previous = reachedCheckpoints(distanceKm: farthest).last {
            points.append(previous.point)
        }
        if let next = nextCheckpoint(distanceKm: farthest) {
            points.append(next.point)
        }
        var region = Self.region(fitting: points, minimumSpan: id == .world ? 8 : 0.28)
        // 下部カードに隠れないよう、表示範囲を広げて中心を南へ寄せる。
        let latScale = id == .world ? 1.15 : 1.55
        let lonScale = id == .world ? 1.10 : 1.20
        region.span.latitudeDelta = min(region.span.latitudeDelta * latScale, id == .world ? 80 : 1.1)
        region.span.longitudeDelta = min(region.span.longitudeDelta * lonScale, id == .world ? 90 : 1.1)
        region.center.latitude -= region.span.latitudeDelta * (id == .world ? 0.06 : 0.14)
        return region
    }

    func mapRegion(distanceKm: Double = 0) -> MKCoordinateRegion {
        if id == .world {
            let current = position(at: distanceKm)
            return MKCoordinateRegion(
                center: current.coordinate,
                span: MKCoordinateSpan(latitudeDelta: 55, longitudeDelta: 80)
            )
        }
        let coords = routePoints.isEmpty ? checkpoints.map(\.point) : routePoints
        guard let first = coords.first else {
            return MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: 35.681236, longitude: 139.767125),
                span: MKCoordinateSpan(latitudeDelta: 1, longitudeDelta: 1)
            )
        }
        var minLat = first.latitude
        var maxLat = first.latitude
        var minLon = first.longitude
        var maxLon = first.longitude
        for point in coords.dropFirst() {
            minLat = min(minLat, point.latitude)
            maxLat = max(maxLat, point.latitude)
            minLon = min(minLon, point.longitude)
            maxLon = max(maxLon, point.longitude)
        }
        let latDelta = max((maxLat - minLat) * 1.35, 0.8)
        let lonDelta = max((maxLon - minLon) * 1.35, 0.8)
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(
                latitude: (minLat + maxLat) / 2,
                longitude: (minLon + maxLon) / 2
            ),
            span: MKCoordinateSpan(
                latitudeDelta: min(latDelta, 80),
                longitudeDelta: min(lonDelta, 90)
            )
        )
    }

    static func region(fitting points: [GeoPoint], minimumSpan: Double) -> MKCoordinateRegion {
        guard let first = points.first else {
            return MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: 35.681236, longitude: 139.767125),
                span: MKCoordinateSpan(latitudeDelta: minimumSpan, longitudeDelta: minimumSpan)
            )
        }
        var minLat = first.latitude
        var maxLat = first.latitude
        var minLon = first.longitude
        var maxLon = first.longitude
        for point in points.dropFirst() {
            minLat = min(minLat, point.latitude)
            maxLat = max(maxLat, point.latitude)
            minLon = min(minLon, point.longitude)
            maxLon = max(maxLon, point.longitude)
        }
        let latDelta = max((maxLat - minLat) * 1.55, minimumSpan)
        let lonDelta = max((maxLon - minLon) * 1.55, minimumSpan)
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(
                latitude: (minLat + maxLat) / 2,
                longitude: (minLon + maxLon) / 2
            ),
            span: MKCoordinateSpan(
                latitudeDelta: min(latDelta, 80),
                longitudeDelta: min(lonDelta, 90)
            )
        )
    }

    static func interpolate(from start: GeoPoint, to end: GeoPoint, t: Double) -> GeoPoint {
        let clampedT = min(max(t, 0), 1)
        let latitude = start.latitude + (end.latitude - start.latitude) * clampedT
        var deltaLon = end.longitude - start.longitude
        if deltaLon > 180 { deltaLon -= 360 }
        if deltaLon < -180 { deltaLon += 360 }
        var longitude = start.longitude + deltaLon * clampedT
        if longitude > 180 { longitude -= 360 }
        if longitude < -180 { longitude += 360 }
        return GeoPoint(latitude: latitude, longitude: longitude)
    }

    static func haversineKm(from: GeoPoint, to: GeoPoint) -> Double {
        let r = 6371.0
        let dLat = (to.latitude - from.latitude) * .pi / 180
        let dLon = (to.longitude - from.longitude) * .pi / 180
        let a = sin(dLat / 2) * sin(dLat / 2)
            + cos(from.latitude * .pi / 180) * cos(to.latitude * .pi / 180)
            * sin(dLon / 2) * sin(dLon / 2)
        return 2 * r * atan2(sqrt(a), sqrt(1 - a))
    }

    static func polylineSegments(_ coordinates: [CLLocationCoordinate2D]) -> [[CLLocationCoordinate2D]] {
        guard coordinates.count >= 2 else { return coordinates.isEmpty ? [] : [coordinates] }
        var segments: [[CLLocationCoordinate2D]] = []
        var current: [CLLocationCoordinate2D] = [coordinates[0]]
        for index in 1..<coordinates.count {
            let previous = coordinates[index - 1]
            let next = coordinates[index]
            if abs(next.longitude - previous.longitude) > 180 {
                if current.count >= 2 { segments.append(current) }
                current = [next]
            } else {
                current.append(next)
            }
        }
        if current.count >= 2 { segments.append(current) }
        return segments
    }
}

enum JourneyRouteStore {
    private struct Payload: Codable {
        var id: String
        var points: [[Double]]
        var checkpointIndices: [Int]
        var checkpointDistanceKm: [Double]
        var totalKm: Double
    }

    static func load(course id: JourneyCourseID, bundle: Bundle = .main) -> (
        points: [GeoPoint],
        checkpointIndices: [Int],
        checkpointDistanceKm: [Double],
        totalKm: Double
    ) {
        let name = id.routeResourceName
        let url = bundle.url(forResource: name, withExtension: "json")
            ?? Bundle(for: AppModel.self).url(forResource: name, withExtension: "json")
        guard let url,
              let data = try? Data(contentsOf: url),
              let payload = try? JSONDecoder().decode(Payload.self, from: data),
              payload.points.count >= 2,
              payload.checkpointIndices.count >= 2
        else {
            return ([], [], [], 0)
        }
        let points = payload.points.compactMap { pair -> GeoPoint? in
            guard pair.count >= 2 else { return nil }
            return GeoPoint(latitude: pair[0], longitude: pair[1])
        }
        return (points, payload.checkpointIndices, payload.checkpointDistanceKm, payload.totalKm)
    }
}

enum JourneyCatalog {
    static let kanto = makeCourse(
        id: .kanto,
        stops: [
            ("kanto-tokyo-start", "東京", 35.681236, 139.767125),
            ("kanto-yokohama", "横浜", 35.443708, 139.638026),
            ("kanto-kamakura", "鎌倉", 35.319225, 139.546687),
            ("kanto-hakone", "箱根", 35.232355, 139.106939),
            ("kanto-nikko", "日光", 36.758000, 139.599000),
            ("kanto-mito", "水戸", 36.365900, 140.471200),
            ("kanto-choshi", "銚子", 35.734700, 140.826700),
            ("kanto-tokyo-goal", "東京", 35.681236, 139.767125)
        ]
    )

    static let japan = makeCourse(
        id: .japan,
        stops: [
            ("japan-tokyo-start", "東京", 35.681236, 139.767125),
            ("japan-nagoya", "名古屋", 35.181450, 136.906400),
            ("japan-kyoto", "京都", 35.011636, 135.768029),
            ("japan-osaka", "大阪", 34.693738, 135.502165),
            ("japan-hiroshima", "広島", 34.385300, 132.455300),
            ("japan-fukuoka", "福岡", 33.590400, 130.401700),
            ("japan-kanazawa", "金沢", 36.561325, 136.656205),
            ("japan-sapporo", "札幌", 43.061800, 141.354500),
            ("japan-sendai", "仙台", 38.268200, 140.869400),
            ("japan-tokyo-goal", "東京", 35.681236, 139.767125)
        ]
    )

    static let world = makeCourse(
        id: .world,
        stops: [
            ("world-tokyo-start", "東京", 35.681236, 139.767125),
            ("world-seoul", "ソウル", 37.566500, 126.978000),
            ("world-singapore", "シンガポール", 1.352100, 103.819800),
            ("world-dubai", "ドバイ", 25.204800, 55.270800),
            ("world-paris", "パリ", 48.856600, 2.352200),
            ("world-london", "ロンドン", 51.507400, -0.127800),
            ("world-newyork", "ニューヨーク", 40.712800, -74.006000),
            ("world-honolulu", "ホノルル", 21.306900, -157.858300),
            ("world-tokyo-goal", "東京", 35.681236, 139.767125)
        ]
    )

    static let all: [JourneyCourse] = [kanto, japan, world]

    static func course(_ id: JourneyCourseID) -> JourneyCourse {
        switch id {
        case .kanto: return kanto
        case .japan: return japan
        case .world: return world
        }
    }

    private static func makeCourse(
        id: JourneyCourseID,
        stops: [(String, String, Double, Double)]
    ) -> JourneyCourse {
        let geometry = JourneyRouteStore.load(course: id)
        let distances = geometry.checkpointDistanceKm
        let checkpoints = stops.enumerated().map { index, stop in
            JourneyCheckpoint(
                id: stop.0,
                name: stop.1,
                point: GeoPoint(latitude: stop.2, longitude: stop.3),
                distanceKm: index < distances.count ? distances[index] : 0
            )
        }
        let total = geometry.totalKm > 0 ? geometry.totalKm : (checkpoints.last?.distanceKm ?? 0)
        return JourneyCourse(
            id: id,
            totalKm: total,
            checkpoints: checkpoints,
            routePoints: geometry.points
        )
    }
}

struct JourneyState: Codable, Equatable {
    var selectedCourseID: JourneyCourseID
    /// 同時に挑戦中のコース。表示中コースは必ずこの集合に含む。
    var activeCourseIDs: [JourneyCourseID]
    var distancesKm: [String: Double]
    var healthKitWeekStart: Date?
    var healthKitCreditedKm: Double
    /// サーバー進捗にまだ含まれない、端末だけで足した HealthKit 分。
    var localHealthKitKm: [String: Double]
    /// 個別リセット時点の距離。再取得後も差し引く。
    var resetBaselineKm: [String: Double]
    /// リセット後に削除した散歩の距離。HealthKit 差分の再加算を防ぐ。
    var healthKitHeldWalkKm: Double
    /// リセット済みコースごとに控除する削除済み散歩距離。
    var healthKitHeldWalkKmByCourse: [String: Double]
    /// コースごとの HealthKit 計上済み距離。
    var healthKitCreditedKmByCourse: [String: Double]
    /// 個別リセットした時刻。それ以前の散歩削除では進捗を戻さない。
    var resetAtByCourse: [String: Date]
    /// 旧保存データで、散歩距離を除いて HealthKit 累積を切り出す必要がある。
    var needsLegacyHealthKitSplit = false

    static let empty = JourneyState(
        selectedCourseID: .kanto,
        activeCourseIDs: [.kanto],
        distancesKm: [:],
        healthKitWeekStart: nil,
        healthKitCreditedKm: 0,
        localHealthKitKm: [:],
        resetBaselineKm: [:],
        healthKitHeldWalkKm: 0,
        healthKitHeldWalkKmByCourse: [:],
        healthKitCreditedKmByCourse: [:],
        resetAtByCourse: [:]
    )

    init(
        selectedCourseID: JourneyCourseID,
        activeCourseIDs: [JourneyCourseID]? = nil,
        distancesKm: [String: Double],
        healthKitWeekStart: Date? = nil,
        healthKitCreditedKm: Double = 0,
        localHealthKitKm: [String: Double] = [:],
        resetBaselineKm: [String: Double] = [:],
        healthKitHeldWalkKm: Double = 0,
        healthKitHeldWalkKmByCourse: [String: Double] = [:],
        healthKitCreditedKmByCourse: [String: Double] = [:],
        resetAtByCourse: [String: Date] = [:]
    ) {
        self.selectedCourseID = selectedCourseID
        self.activeCourseIDs = Self.normalizedActiveCourses(
            activeCourseIDs ?? [selectedCourseID],
            selected: selectedCourseID
        )
        self.distancesKm = distancesKm
        self.healthKitWeekStart = healthKitWeekStart
        self.healthKitCreditedKm = healthKitCreditedKm
        self.localHealthKitKm = localHealthKitKm
        self.resetBaselineKm = resetBaselineKm
        self.healthKitHeldWalkKm = healthKitHeldWalkKm
        self.healthKitHeldWalkKmByCourse = healthKitHeldWalkKmByCourse
        self.healthKitCreditedKmByCourse = healthKitCreditedKmByCourse
        self.resetAtByCourse = resetAtByCourse
        self.needsLegacyHealthKitSplit = false
    }

    enum CodingKeys: String, CodingKey {
        case selectedCourseID, activeCourseIDs, distancesKm, healthKitWeekStart, healthKitCreditedKm, localHealthKitKm, resetBaselineKm, healthKitHeldWalkKm, healthKitHeldWalkKmByCourse, healthKitCreditedKmByCourse, resetAtByCourse
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        selectedCourseID = try container.decode(JourneyCourseID.self, forKey: .selectedCourseID)
        let storedActive = try container.decodeIfPresent([JourneyCourseID].self, forKey: .activeCourseIDs)
        activeCourseIDs = Self.normalizedActiveCourses(
            storedActive ?? [selectedCourseID],
            selected: selectedCourseID
        )
        distancesKm = try container.decode([String: Double].self, forKey: .distancesKm)
        healthKitWeekStart = try container.decodeIfPresent(Date.self, forKey: .healthKitWeekStart)
        healthKitCreditedKm = try container.decodeIfPresent(Double.self, forKey: .healthKitCreditedKm) ?? 0
        resetBaselineKm = try container.decodeIfPresent([String: Double].self, forKey: .resetBaselineKm) ?? [:]
        healthKitHeldWalkKm = try container.decodeIfPresent(Double.self, forKey: .healthKitHeldWalkKm) ?? 0
        healthKitHeldWalkKmByCourse = try container.decodeIfPresent([String: Double].self, forKey: .healthKitHeldWalkKmByCourse) ?? [:]
        healthKitCreditedKmByCourse = try container.decodeIfPresent([String: Double].self, forKey: .healthKitCreditedKmByCourse) ?? [:]
        resetAtByCourse = try container.decodeIfPresent([String: Date].self, forKey: .resetAtByCourse) ?? [:]
        if let storedLocal = try container.decodeIfPresent([String: Double].self, forKey: .localHealthKitKm) {
            localHealthKitKm = storedLocal
            needsLegacyHealthKitSplit = false
        } else {
            localHealthKitKm = distancesKm
            needsLegacyHealthKitSplit = true
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(selectedCourseID, forKey: .selectedCourseID)
        try container.encode(activeCourseIDs, forKey: .activeCourseIDs)
        try container.encode(distancesKm, forKey: .distancesKm)
        try container.encodeIfPresent(healthKitWeekStart, forKey: .healthKitWeekStart)
        try container.encode(healthKitCreditedKm, forKey: .healthKitCreditedKm)
        try container.encode(localHealthKitKm, forKey: .localHealthKitKm)
        try container.encode(resetBaselineKm, forKey: .resetBaselineKm)
        try container.encode(healthKitHeldWalkKm, forKey: .healthKitHeldWalkKm)
        try container.encode(healthKitHeldWalkKmByCourse, forKey: .healthKitHeldWalkKmByCourse)
        try container.encode(healthKitCreditedKmByCourse, forKey: .healthKitCreditedKmByCourse)
        try container.encode(resetAtByCourse, forKey: .resetAtByCourse)
    }

    mutating func finishLegacyHealthKitSplit(routes: [WalkRoute]) {
        guard needsLegacyHealthKitSplit else { return }
        var migrated: [String: Double] = [:]
        let courseIDs = Set(distancesKm.keys).union(activeCourseIDs.map(\.rawValue))
        for course in courseIDs {
            let total = distancesKm[course] ?? 0
            let walks = routes.reduce(0.0) { sum, route in
                let applied: [JourneyCourseID]
                if !route.appliedJourneyCourseIDs.isEmpty {
                    applied = route.appliedJourneyCourseIDs
                } else if let id = route.appliedJourneyCourseID {
                    applied = [id]
                } else {
                    applied = activeCourseIDs
                }
                guard applied.contains(where: { $0.rawValue == course }) else { return sum }
                return sum + route.distanceKm
            }
            let credited = healthKitCreditedKmByCourse[course]
                ?? (activeCourseIDs.contains(where: { $0.rawValue == course }) ? healthKitCreditedKm : 0)
            let health = max(credited, max(0, total - walks))
            if health > 0 {
                migrated[course] = (health * 100).rounded() / 100
            }
        }
        localHealthKitKm = migrated
        needsLegacyHealthKitSplit = false
    }

    func distance(for id: JourneyCourseID) -> Double {
        distancesKm[id.rawValue] ?? 0
    }

    func isActive(_ id: JourneyCourseID) -> Bool {
        activeCourseIDs.contains(id)
    }

    var activeCourses: [JourneyCourseID] {
        JourneyCourseID.allCases.filter { activeCourseIDs.contains($0) }
    }

    /// 挑戦中コースの表示を切り替える。未挑戦コースは選べない。
    mutating func selectDisplayedCourse(_ id: JourneyCourseID) {
        guard isActive(id) else { return }
        selectedCourseID = id
    }

    /// コースを挑戦中にして、表示もそのコースへ切り替える。
    mutating func select(_ id: JourneyCourseID) {
        startChallenge(id)
        selectedCourseID = id
    }

    mutating func startChallenge(_ id: JourneyCourseID) {
        activeCourseIDs = Self.normalizedActiveCourses(activeCourseIDs + [id], selected: selectedCourseID)
    }

    mutating func add(_ km: Double, to id: JourneyCourseID? = nil) {
        guard km > 0 else { return }
        let courseID = id ?? selectedCourseID
        let course = JourneyCatalog.course(courseID)
        let next = course.clampedDistance(distance(for: courseID) + km)
        distancesKm[courseID.rawValue] = (next * 100).rounded() / 100
    }

    /// 保存した散歩距離を、同時に挑戦中のすべてのコースへ足す。
    mutating func addToActiveCourses(_ km: Double) {
        for id in activeCourses {
            add(km, to: id)
        }
    }

    mutating func subtractFromCourses(_ km: Double, courseIDs: [JourneyCourseID]) {
        guard km > 0 else { return }
        for id in courseIDs {
            let next = max(0, distance(for: id) - km)
            distancesKm[id.rawValue] = (next * 100).rounded() / 100
        }
    }

    private static func normalizedActiveCourses(
        _ ids: [JourneyCourseID],
        selected: JourneyCourseID
    ) -> [JourneyCourseID] {
        var unique = Set(ids)
        unique.insert(selected)
        return JourneyCourseID.allCases.filter { unique.contains($0) }
    }

    /// HealthKit の実歩行距離から、散歩ログで既に加算した分を除いた差分だけを挑戦中コースへ足す。
    mutating func applyHealthKitWalkingDistance(
        weeklyKm: Double,
        usedFallback: Bool,
        weekStart: Date,
        walkKmThisWeek: Double
    ) {
        guard !usedFallback, weeklyKm > 0 else { return }

        if healthKitWeekStart.map({ Self.isSameWeek($0, weekStart) }) != true {
            healthKitWeekStart = weekStart
            healthKitCreditedKm = 0
            healthKitHeldWalkKm = 0
            healthKitHeldWalkKmByCourse = [:]
            healthKitCreditedKmByCourse = [:]
        }

        var maxUnaccounted = 0.0
        for id in activeCourses {
            let held = healthKitHeldWalkKmByCourse[id.rawValue] ?? 0
            let unaccounted = max(0, weeklyKm - max(walkKmThisWeek + held, 0))
            maxUnaccounted = max(maxUnaccounted, unaccounted)
            let previous = healthKitCreditedKmByCourse[id.rawValue] ?? healthKitCreditedKm
            let delta = ((unaccounted - previous) * 100).rounded() / 100
            if delta > 0 {
                add(delta, to: id)
                let next = (localHealthKitKm[id.rawValue] ?? 0) + delta
                localHealthKitKm[id.rawValue] = (next * 100).rounded() / 100
            } else if delta < 0 {
                subtractFromCourses(-delta, courseIDs: [id])
                let next = max(0, (localHealthKitKm[id.rawValue] ?? 0) + delta)
                localHealthKitKm[id.rawValue] = (next * 100).rounded() / 100
            }
            healthKitCreditedKmByCourse[id.rawValue] = (unaccounted * 100).rounded() / 100
        }
        healthKitCreditedKm = (maxUnaccounted * 100).rounded() / 100
        healthKitHeldWalkKm = healthKitHeldWalkKmByCourse.values.max() ?? 0
        healthKitWeekStart = weekStart
    }

    mutating func reset(_ id: JourneyCourseID? = nil, unsyncedKm: Double = 0) {
        let courseID = id ?? selectedCourseID
        let current = max(0, distance(for: courseID) - unsyncedKm)
        let next = (resetBaselineKm[courseID.rawValue] ?? 0) + current
        resetBaselineKm[courseID.rawValue] = (next * 100).rounded() / 100
        resetAtByCourse[courseID.rawValue] = Date()
        distancesKm[courseID.rawValue] = 0
    }

    mutating func noteDeletedWalk(_ route: WalkRoute) {
        adjustResetBaseline(for: route, deltaKm: -route.distanceKm)
    }

    mutating func noteRestoredWalk(_ route: WalkRoute) {
        adjustResetBaseline(for: route, deltaKm: route.distanceKm)
    }

    private mutating func adjustResetBaseline(for route: WalkRoute, deltaKm: Double) {
        guard route.remoteID != nil else { return }
        let courseIDs: [JourneyCourseID]
        if !route.appliedJourneyCourseIDs.isEmpty {
            courseIDs = route.appliedJourneyCourseIDs
        } else if let id = route.appliedJourneyCourseID {
            courseIDs = [id]
        } else {
            courseIDs = resetAtByCourse.keys.compactMap(JourneyCourseID.init(rawValue:))
        }
        for id in courseIDs {
            guard let resetAt = resetAtByCourse[id.rawValue], route.startedAt <= resetAt else { continue }
            let next = max(0, (resetBaselineKm[id.rawValue] ?? 0) + deltaKm)
            resetBaselineKm[id.rawValue] = (next * 100).rounded() / 100
        }
    }

    mutating func resetAll() {
        for id in JourneyCourseID.allCases {
            distancesKm[id.rawValue] = 0
        }
        localHealthKitKm = [:]
        resetBaselineKm = [:]
        resetAtByCourse = [:]
        healthKitCreditedKm = 0
        healthKitHeldWalkKm = 0
        healthKitHeldWalkKmByCourse = [:]
        healthKitCreditedKmByCourse = [:]
    }

    mutating func holdDeletedWalkForHealthKit(_ route: WalkRoute, weekStart: Date) {
        guard route.startedAt >= weekStart, route.distanceKm > 0 else { return }
        let courseIDs = route.appliedJourneyCourseIDs.isEmpty
            ? [route.appliedJourneyCourseID].compactMap { $0 }
            : route.appliedJourneyCourseIDs
        guard !courseIDs.isEmpty else { return }
        let stillCrediting = Set(coursesStillCrediting(route, courseIDs: courseIDs))
        for id in courseIDs where !stillCrediting.contains(id) {
            let next = (healthKitHeldWalkKmByCourse[id.rawValue] ?? 0) + route.distanceKm
            healthKitHeldWalkKmByCourse[id.rawValue] = (next * 100).rounded() / 100
        }
        healthKitHeldWalkKm = healthKitHeldWalkKmByCourse.values.max() ?? 0
    }

    mutating func releaseHeldWalkForHealthKit(_ route: WalkRoute) {
        let courseIDs = route.appliedJourneyCourseIDs.isEmpty
            ? [route.appliedJourneyCourseID].compactMap { $0 }
            : route.appliedJourneyCourseIDs
        guard !courseIDs.isEmpty else { return }
        let stillCrediting = Set(coursesStillCrediting(route, courseIDs: courseIDs))
        for id in courseIDs where !stillCrediting.contains(id) {
            let next = max(0, (healthKitHeldWalkKmByCourse[id.rawValue] ?? 0) - route.distanceKm)
            healthKitHeldWalkKmByCourse[id.rawValue] = (next * 100).rounded() / 100
        }
        healthKitHeldWalkKm = healthKitHeldWalkKmByCourse.values.max() ?? 0
    }

    func coursesStillCrediting(_ route: WalkRoute, courseIDs: [JourneyCourseID]) -> [JourneyCourseID] {
        courseIDs.filter { id in
            guard let resetAt = resetAtByCourse[id.rawValue] else { return true }
            return route.startedAt > resetAt
        }
    }

    func displayedDistance(serverKm: Double, courseID: String) -> Double {
        let extra = localHealthKitKm[courseID] ?? 0
        let baseline = resetBaselineKm[courseID] ?? 0
        return max(0, ((serverKm + extra - baseline) * 100).rounded() / 100)
    }

    private static func isSameWeek(_ lhs: Date, _ rhs: Date) -> Bool {
        let calendar = HealthDistanceImport.recordCalendar()
        return calendar.component(.yearForWeekOfYear, from: lhs) == calendar.component(.yearForWeekOfYear, from: rhs)
            && calendar.component(.weekOfYear, from: lhs) == calendar.component(.weekOfYear, from: rhs)
    }
}
