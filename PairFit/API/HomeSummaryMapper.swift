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
        let challenge = summary.travel_challenge?.displayed == false ? nil : summary.travel_challenge
        return HomeScreenData(
            myName: displayName(summary.me.name, fallback: ProfileIdentity.fallbackDisplayName),
            partnerName: displayName(partner?.name, fallback: ProfileIdentity.fallbackPartnerName),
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
            listPartnerWeightSeries: partner == nil ? [] : summary.weight_series.map(\.partner_change_kg),
            listMyDistanceSeries: summary.distance_series.map(\.me_distance_km),
            listPartnerDistanceSeries: partner == nil ? [] : summary.distance_series.map(\.partner_distance_km),
            listSeriesDates: summary.weight_series.map { $0.date ?? "" },
            hasPartner: partner != nil,
            journeyCourseID: challenge?.course_id?.rawValue,
            journeyMyKm: challenge?.me_total_distance_km,
            journeyPartnerKm: partner == nil ? nil : challenge?.partner_total_distance_km
        )
    }

    static func matches(_ summary: HomeSummary, period: HomeBattlePeriod) -> Bool {
        matches(summary, periodRaw: period.rawValue)
    }

    static func matches(_ summary: HomeSummary, periodRaw: String) -> Bool {
        summary.period.rawValue == periodRaw
    }

    static func axisLabels(listDates: [String]) -> [String] {
        let parser = DateFormatter()
        parser.locale = Locale(identifier: "en_US_POSIX")
        parser.dateFormat = "yyyy-MM-dd"
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ja_JP")
        formatter.dateFormat = "M/d"
        return listDates.map { raw in
            guard let date = parser.date(from: raw) else { return raw }
            return formatter.string(from: date)
        }
    }

    static func displayName(_ raw: String?, fallback: String) -> String {
        let name = ProfileIdentity.normalizedDisplayName(raw ?? "")
        if name.isEmpty { return fallback }
        return name
    }

    static func gender(_ raw: PairFitAPI.Gender?, fallback: PairFit.Gender) -> PairFit.Gender {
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
