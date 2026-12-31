import Foundation

enum LeadTagSide: Equatable {
    case me
    case partner
    case tie
    case unavailable
}

struct LeadTagPresentation: Equatable {
    var side: LeadTagSide
    var name: String?
    var deltaText: String
    var unit: String
    var accessibilityLabel: String
}

enum LeadTagModel {
    static func deltaText(_ value: Double) -> String {
        String(format: "+%.1f", abs(PrivacySharing.roundedTenth(value)))
    }

    static func weight(
        myDelta: Double?,
        partnerDelta: Double?,
        myName: String,
        partnerName: String
    ) -> LeadTagPresentation {
        let label = HomeDashboardMetrics.namedWeightLeadBadgeText(
            myDelta: myDelta,
            partnerDelta: partnerDelta,
            myName: myName,
            partnerName: partnerName
        )
        guard let myDelta, let partnerDelta else {
            return LeadTagPresentation(
                side: .unavailable,
                name: nil,
                deltaText: "",
                unit: "kg",
                accessibilityLabel: LeadTagConst.unavailableLabel
            )
        }
        let lead = HomeDashboardMetrics.weightLeadKg(myDelta: myDelta, partnerDelta: partnerDelta)
        return presentation(
            lead: lead,
            unit: "kg",
            myName: myName,
            partnerName: partnerName,
            accessibilityLabel: label
        )
    }

    static func distance(
        mine: Double,
        partner: Double,
        myName: String,
        partnerName: String
    ) -> LeadTagPresentation {
        let lead = DashboardMetrics.leadDeltaKm(mine: mine, partner: partner)
        let label = DashboardMetrics.namedLeadBadgeText(
            mine: mine,
            partner: partner,
            myName: myName,
            partnerName: partnerName
        )
        return presentation(
            lead: lead,
            unit: "km",
            myName: myName,
            partnerName: partnerName,
            accessibilityLabel: label
        )
    }

    private static func presentation(
        lead: Double,
        unit: String,
        myName: String,
        partnerName: String,
        accessibilityLabel: String
    ) -> LeadTagPresentation {
        if lead > 0 {
            return LeadTagPresentation(
                side: .me,
                name: ProfileIdentity.resolvedDisplayName(myName),
                deltaText: deltaText(lead),
                unit: unit,
                accessibilityLabel: accessibilityLabel
            )
        }
        if lead < 0 {
            return LeadTagPresentation(
                side: .partner,
                name: ProfileIdentity.resolvedPartnerName(partnerName),
                deltaText: deltaText(lead),
                unit: unit,
                accessibilityLabel: accessibilityLabel
            )
        }
        return LeadTagPresentation(
            side: .tie,
            name: nil,
            deltaText: "",
            unit: unit,
            accessibilityLabel: accessibilityLabel
        )
    }
}
