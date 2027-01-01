import Foundation
import CoreLocation

/// シミュレータ／未許可時でも散歩ルートを残せる模擬 GPS トラッカー。
@MainActor
final class WalkTrackingService: NSObject, ObservableObject {
    @Published private(set) var isTracking = false
    @Published private(set) var livePoints: [GeoPoint] = []
    @Published private(set) var liveDistanceKm: Double = 0
    @Published private(set) var startedAt: Date?
    @Published private(set) var currentLocation: GeoPoint?
    @Published var authorizationDenied = false
    private var updateGeneration = 0
    private var acceptsLocationUpdates = true
    var acceptsLocationUpdatesForTests: Bool { acceptsLocationUpdates }

    static let fallbackLocation = GeoPoint(latitude: 35.681236, longitude: 139.767125)

    var displayedLocation: GeoPoint {
        Self.displayedLocation(current: currentLocation, liveLast: livePoints.last)
    }

    static func displayedLocation(current: GeoPoint?, liveLast: GeoPoint?) -> GeoPoint {
        current ?? liveLast ?? fallbackLocation
    }

    static var isSimulator: Bool {
        #if targetEnvironment(simulator)
        true
        #else
        false
        #endif
    }

    static func acceptsRecordedLocation(
        horizontalAccuracy: Double,
        timestamp: Date,
        startedAt: Date?
    ) -> Bool {
        guard horizontalAccuracy >= 0, let startedAt else { return false }
        return timestamp >= startedAt
    }

    /// 模擬経路はシミュレータだけ。実機は GPS を使う。
    static func shouldSimulate(
        simulateIfNeeded: Bool,
        isSimulator: Bool,
        denied: Bool,
        authorized: Bool,
        hasFix: Bool
    ) -> Bool {
        guard simulateIfNeeded else { return false }
        return isSimulator
    }

    private let manager = CLLocationManager()
    private var timer: Timer?
    private var useSimulation = true
    private var simulationIndex = 0

    /// 東京駅周辺の短い散歩コース
    private let simulatedCourse: [GeoPoint] = [
        GeoPoint(latitude: 35.681236, longitude: 139.767125),
        GeoPoint(latitude: 35.681900, longitude: 139.767800),
        GeoPoint(latitude: 35.682600, longitude: 139.768400),
        GeoPoint(latitude: 35.683200, longitude: 139.767600),
        GeoPoint(latitude: 35.683000, longitude: 139.766500),
        GeoPoint(latitude: 35.682200, longitude: 139.765800),
        GeoPoint(latitude: 35.681400, longitude: 139.766200),
        GeoPoint(latitude: 35.681236, longitude: 139.767125)
    ]

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.activityType = .fitness
    }

    func requestPermission() {
        acceptsLocationUpdates = true
        manager.requestWhenInUseAuthorization()
        manager.startUpdatingLocation()
    }

    func start(simulateIfNeeded: Bool = true) {
        acceptsLocationUpdates = true
        livePoints = []
        liveDistanceKm = 0
        startedAt = Date()
        isTracking = true
        simulationIndex = 0

        let authorized = manager.authorizationStatus == .authorizedWhenInUse
            || manager.authorizationStatus == .authorizedAlways
        useSimulation = Self.shouldSimulate(
            simulateIfNeeded: simulateIfNeeded,
            isSimulator: Self.isSimulator,
            denied: authorizationDenied,
            authorized: authorized,
            hasFix: currentLocation != nil
        )
        if useSimulation {
            appendSimulatedPoint()
            let generation = updateGeneration
            timer = Timer.scheduledTimer(withTimeInterval: 1.2, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    guard let self, generation == self.updateGeneration else { return }
                    self.appendSimulatedPoint()
                }
            }
        } else {
            manager.startUpdatingLocation()
        }
    }

    func stopIdleUpdates() {
        guard !isTracking else { return }
        manager.stopUpdatingLocation()
    }

    func stop() -> WalkRoute? {
        timer?.invalidate()
        timer = nil
        manager.stopUpdatingLocation()
        isTracking = false
        let finishedAt = Date()
        defer { startedAt = nil }
        guard let startedAt, livePoints.count >= 2 else { return nil }
        return WalkRoute(
            name: defaultRouteName(startedAt),
            startedAt: startedAt,
            endedAt: finishedAt,
            points: livePoints,
            distanceKm: liveDistanceKm
        )
    }

    /// 記録を保存せず止め、残っている点と距離を消す。
    func discard() {
        acceptsLocationUpdates = false
        updateGeneration += 1
        timer?.invalidate()
        timer = nil
        manager.stopUpdatingLocation()
        isTracking = false
        startedAt = nil
        livePoints = []
        liveDistanceKm = 0
        currentLocation = nil
    }

    func elapsedSeconds(now: Date = Date()) -> TimeInterval {
        guard isTracking, let startedAt else { return 0 }
        return max(0, now.timeIntervalSince(startedAt))
    }

    private func appendSimulatedPoint() {
        guard isTracking else { return }
        let point = simulatedCourse[simulationIndex % simulatedCourse.count]
        simulationIndex += 1
        append(point)
        if simulationIndex >= simulatedCourse.count {
            // 1周したら少しずらして続ける
            simulationIndex = 1
        }
    }

    func append(_ point: GeoPoint) {
        if let last = livePoints.last {
            liveDistanceKm += Self.haversineKm(from: last, to: point)
        }
        livePoints.append(point)
        currentLocation = point
    }

    private func defaultRouteName(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ja_JP")
        formatter.dateFormat = "M月d日の散歩"
        if let first = livePoints.first, Self.isNearMarunouchi(first) {
            return "丸の内の散歩"
        }
        return formatter.string(from: date)
    }

    private static func isNearMarunouchi(_ point: GeoPoint) -> Bool {
        abs(point.latitude - 35.681236) < 0.02 && abs(point.longitude - 139.767125) < 0.02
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
}

extension WalkTrackingService: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            let status = manager.authorizationStatus
            self.authorizationDenied = status == .denied || status == .restricted
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        Task { @MainActor in
            guard self.acceptsLocationUpdates else { return }
            let generation = self.updateGeneration
            for location in locations {
                guard self.acceptsLocationUpdates, generation == self.updateGeneration else { return }
                let point = GeoPoint(location.coordinate)
                if self.isTracking, !self.useSimulation {
                    guard Self.acceptsRecordedLocation(
                        horizontalAccuracy: location.horizontalAccuracy,
                        timestamp: location.timestamp,
                        startedAt: self.startedAt
                    ) else { continue }
                    self.append(point)
                } else if location.horizontalAccuracy >= 0, !self.isTracking || !self.useSimulation {
                    self.currentLocation = point
                }
            }
        }
    }
}
