import Foundation

enum DashboardMetrics {
    static func remainingToGoalKg(current: Double, target: Double) -> Double {
        PrivacySharing.roundedTenth(target - current)
    }

    static func goalBadgeText(current: Double, target: Double) -> String {
        let remaining = remainingToGoalKg(current: current, target: target)
        if remaining >= 0 {
            return "目標達成"
        }
        return "目標まで \(PrivacySharing.formatDelta(remaining))"
    }

    static func leadDeltaKm(mine: Double, partner: Double) -> Double {
        PrivacySharing.roundedTenth(mine - partner)
    }

    static func leadBadgeText(mine: Double, partner: Double) -> String {
        let delta = leadDeltaKm(mine: mine, partner: partner)
        if delta > 0 {
            return String(format: "+%.1f km リード", delta)
        }
        if delta < 0 {
            return String(format: "あと %.1f km", abs(delta))
        }
        return "同点"
    }

    /// ホームの距離リード。先行している人の表示名を付ける。
    static func namedLeadBadgeText(
        mine: Double,
        partner: Double,
        myName: String,
        partnerName: String
    ) -> String {
        let parts = namedLeadParts(mine: mine, partner: partner, myName: myName, partnerName: partnerName)
        return (parts.name ?? "") + parts.suffix
    }

    static func namedLeadParts(
        mine: Double,
        partner: Double,
        myName: String,
        partnerName: String
    ) -> (name: String?, suffix: String) {
        let delta = leadDeltaKm(mine: mine, partner: partner)
        if delta > 0 {
            return (ProfileIdentity.resolvedDisplayName(myName), String(format: "が %.1f km リード", delta))
        }
        if delta < 0 {
            return (ProfileIdentity.resolvedPartnerName(partnerName), String(format: "が %.1f km リード", abs(delta)))
        }
        return (nil, "同点")
    }

    static func trendPillText(delta: Double) -> String {
        let value = PrivacySharing.roundedTenth(delta)
        if value < 0 {
            return "▼ \(PrivacySharing.formatDelta(value))"
        }
        if value > 0 {
            return "▲ \(PrivacySharing.formatDelta(value))"
        }
        return "± 0.0 kg"
    }

    static func initial(from name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first else { return "・" }
        return String(first)
    }

    static func shareRatio(mine: Double, partner: Double) -> Double {
        let total = mine + partner
        guard total > 0 else { return 0.5 }
        return mine / total
    }
}
