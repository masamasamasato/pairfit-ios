import Foundation

enum PrivacyLevel: Int, Codable, Equatable {
    case hidden = 1
    case deltaOnly = 2
    case full = 3

    static let `default`: PrivacyLevel = .deltaOnly
}

struct SharedWeightView: Equatable {
    var level: PrivacyLevel
    var absoluteKg: Double?
    var deltaKg: Double?
    var displayText: String

    var showsAbsolute: Bool { absoluteKg != nil }
    var showsDelta: Bool { deltaKg != nil }
}

enum PrivacySharing {
    static func convert(currentKg: Double, baselineKg: Double, level: PrivacyLevel) -> SharedWeightView {
        let delta = roundedTenth(currentKg - baselineKg)
        let current = roundedTenth(currentKg)

        switch level {
        case .hidden:
            return SharedWeightView(
                level: level,
                absoluteKg: nil,
                deltaKg: nil,
                displayText: "非公開"
            )
        case .deltaOnly:
            return SharedWeightView(
                level: level,
                absoluteKg: nil,
                deltaKg: delta,
                displayText: formatDelta(delta)
            )
        case .full:
            return SharedWeightView(
                level: level,
                absoluteKg: current,
                deltaKg: delta,
                displayText: "\(formatKg(current))（\(formatDelta(delta))）"
            )
        }
    }

    static func formatDelta(_ delta: Double) -> String {
        let value = roundedTenth(delta)
        if value > 0 {
            return String(format: "+%.1f kg", value)
        }
        return String(format: "%.1f kg", value)
    }

    static func formatKg(_ kg: Double) -> String {
        String(format: "%.1f kg", roundedTenth(kg))
    }

    static func roundedTenth(_ value: Double) -> Double {
        (value * 10).rounded() / 10
    }
}
