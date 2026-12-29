import Foundation
import PairFitAPI

enum HomeSummaryMapper {
    static let fallbackMyHex: UInt32 = 0x3A668C
    static let fallbackPartnerHex: UInt32 = 0xC25934
    static let minStage = 1
    static let maxStage = 10
    static let hexRadix = 16

    static func map(_ summary: HomeSummary) -> HomeScreenData {
        let partner = summary.partner
        return HomeScreenData(
            myName: displayName(summary.me.name, fallback: ProfileIdentity.fallbackDisplayName),
            partnerName: displayName(partner?.name, fallback: "パートナー"),
            myGender: gender(summary.me.gender, fallback: .male),
            partnerGender: gender(partner?.gender, fallback: .female),
            myStage: stage(summary.me.body_stage),
            partnerStage: stage(partner?.body_stage ?? maxStage),
            myColorHex: hex(summary.me.color_code, fallback: fallbackMyHex),
            partnerColorHex: hex(partner?.color_code, fallback: fallbackPartnerHex),
            myWeightChangeKg: summary.me.weight_change_kg,
            partnerWeightChangeKg: partner?.weight_change_kg,
            myDistanceKm: summary.me.distance_km,
            partnerDistanceKm: partner?.distance_km ?? 0,
            listMyWeightSeries: summary.weight_series.map(\.me_change_kg),
            listPartnerWeightSeries: summary.weight_series.map(\.partner_change_kg),
            listMyDistanceSeries: summary.distance_series.map(\.me_distance_km),
            listPartnerDistanceSeries: summary.distance_series.map(\.partner_distance_km)
        )
    }

    static func displayName(_ raw: String?, fallback: String) -> String {
        let name = ProfileIdentity.normalizedDisplayName(raw ?? "")
        if name.isEmpty { return fallback }
        return name
    }

    static func gender(_ raw: PairFitAPI.Gender?, fallback: FutariWalk.Gender) -> FutariWalk.Gender {
        guard let raw else { return fallback }
        switch raw {
        case .female: return .female
        case .male: return .male
        case .other: return .other
        }
    }

    static func stage(_ raw: Int) -> Int {
        min(max(raw, minStage), maxStage)
    }

    static func hex(_ code: ColorCode?, fallback: UInt32) -> UInt32 {
        guard let code else { return fallback }
        let text = code.rawValue.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        return UInt32(text, radix: hexRadix) ?? fallback
    }
}
