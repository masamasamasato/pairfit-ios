import Foundation

/// 歩行距離の読み取り。テストではモックに差し替える。
protocol WalkingDistanceReading: AnyObject {
    var isAvailable: Bool { get }
    func requestReadAuthorization() async -> Bool
    func dailyWalkingDistanceKm(dayKey: String) async -> Double?
}
