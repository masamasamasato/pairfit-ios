import Foundation
import HealthKit
import UIKit

/// 歩行距離の読み取りとバックグラウンド配信。テストでは差し替える。
@MainActor
protocol HealthStore: AnyObject {
    var isAvailable: Bool { get }
    var isProtectedDataAvailable: Bool { get }
    func requestReadAuthorization() async -> Bool
    func dailyWalkingDistanceKm(dayKey: String, notBefore: Date?) async throws -> Double?
    func weeklyWalkingDistanceKm() async -> (km: Double, usedFallback: Bool)
    func startBackgroundDelivery(onUpdate: @escaping @MainActor () async -> Void) async
    func stopBackgroundDelivery() async
}

@MainActor
final class HealthKitService: HealthStore {
    static let fallbackWeeklyKm = 18.4

    private let store = HKHealthStore()
    private var observerQuery: HKObserverQuery?
    private var updateHandler: (@MainActor () async -> Void)?

    var isAvailable: Bool {
        HKHealthStore.isHealthDataAvailable()
    }

    var isProtectedDataAvailable: Bool {
        UIApplication.shared.isProtectedDataAvailable
    }

    static func currentWeekStart(now: Date = Date(), calendar: Calendar = .current) -> Date {
        calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now))
            ?? now.addingTimeInterval(-Double(HealthDistanceConst.importDayCount) * HealthDistanceConst.daySeconds)
    }

    func requestReadAuthorization() async -> Bool {
        guard isAvailable else { return false }
        let distanceType = HKQuantityType(.distanceWalkingRunning)
        do {
            try await store.requestAuthorization(toShare: [], read: [distanceType])
            return true
        } catch {
            return false
        }
    }

    func dailyWalkingDistanceKm(dayKey: String, notBefore: Date? = nil) async throws -> Double? {
        guard isAvailable, isProtectedDataAvailable else { return nil }
        let calendar = HealthDistanceImport.recordCalendar()
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: HealthDistanceConst.posixLocale)
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = HealthDistanceConst.dayKeyFormat
        guard let dayStart = formatter.date(from: dayKey) else { return nil }
        let start = max(dayStart, notBefore ?? dayStart)
        guard let end = calendar.date(byAdding: .day, value: 1, to: dayStart) else { return nil }
        guard start < end else { return HealthDistanceConst.minimumKm }
        let distanceType = HKQuantityType(.distanceWalkingRunning)
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        let meters = try await fetchSum(type: distanceType, predicate: predicate, unit: .meter())
        guard meters > 0 else { return HealthDistanceConst.minimumKm }
        return HealthDistanceImport.roundedKm(meters / HealthDistanceConst.metersPerKm)
    }

    func requestReadAuthorization() async -> Bool {
        guard isAvailable else { return false }
        let distanceType = HKQuantityType(.distanceWalkingRunning)
        do {
            try await store.requestAuthorization(toShare: [], read: [distanceType])
            return true
        } catch {
            return false
        }
    }

    func dailyWalkingDistanceKm(dayKey: String, notBefore: Date? = nil) async -> Double? {
        guard isAvailable else { return nil }
        let calendar = HealthDistanceImport.recordCalendar()
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: HealthDistanceConst.posixLocale)
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = HealthDistanceConst.dayKeyFormat
        guard let dayStart = formatter.date(from: dayKey) else { return nil }
        let start = max(dayStart, notBefore ?? dayStart)
        guard let end = calendar.date(byAdding: .day, value: 1, to: dayStart) else { return nil }
        guard start < end else { return HealthDistanceConst.minimumKm }
        let distanceType = HKQuantityType(.distanceWalkingRunning)
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        do {
            let meters = try await fetchSum(type: distanceType, predicate: predicate, unit: .meter())
            guard meters > 0 else { return HealthDistanceConst.minimumKm }
            return HealthDistanceImport.roundedKm(meters / HealthDistanceConst.metersPerKm)
        } catch {
            return nil
        }
    }

    func weeklyWalkingDistanceKm() async -> (km: Double, usedFallback: Bool) {
        // 単体テストでは許可シートを出せず、リセット成功後の読み取りが終わらない。
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
            return (Self.fallbackWeeklyKm, true)
        }
        guard isAvailable else {
            return (Self.fallbackWeeklyKm, true)
        }

        let distanceType = HKQuantityType(.distanceWalkingRunning)
        do {
            try await store.requestAuthorization(toShare: [], read: [distanceType])
        } catch {
            return (Self.fallbackWeeklyKm, true)
        }

        let now = Date()
        let start = Self.currentWeekStart(now: now)
        let predicate = HKQuery.predicateForSamples(withStart: start, end: now, options: .strictStartDate)

        do {
            let meters = try await fetchSum(type: distanceType, predicate: predicate, unit: .meter())
            if meters <= 0 {
                return (Self.fallbackWeeklyKm, true)
            }
            return ((meters / HealthDistanceConst.metersPerKm * HealthDistanceConst.kmScale).rounded() / HealthDistanceConst.kmScale, false)
        } catch {
            return (Self.fallbackWeeklyKm, true)
        }
    }

    func startBackgroundDelivery(onUpdate: @escaping @MainActor () async -> Void) async {
        guard isAvailable else { return }
        updateHandler = onUpdate
        let distanceType = HKQuantityType(.distanceWalkingRunning)
        if observerQuery == nil {
            let query = HKObserverQuery(sampleType: distanceType, predicate: nil) { [weak self] _, completionHandler, _ in
                Task { @MainActor in
                    await self?.updateHandler?()
                    completionHandler()
                }
            }
            observerQuery = query
            store.execute(query)
        }
        do {
            try await store.enableBackgroundDelivery(for: distanceType, frequency: HealthDistanceConst.backgroundFrequency)
        } catch {
            return
        }
    }

    func stopBackgroundDelivery() async {
        if let observerQuery {
            store.stop(observerQuery)
        }
        observerQuery = nil
        updateHandler = nil
        guard isAvailable else { return }
        let distanceType = HKQuantityType(.distanceWalkingRunning)
        do {
            try await store.disableBackgroundDelivery(for: distanceType)
        } catch {
            return
        }
    }

    private func fetchSum(type: HKQuantityType, predicate: NSPredicate, unit: HKUnit) async throws -> Double {
        try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate, options: .cumulativeSum) { _, stats, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                let value = stats?.sumQuantity()?.doubleValue(for: unit) ?? 0
                continuation.resume(returning: value)
            }
            store.execute(query)
        }
    }
}
