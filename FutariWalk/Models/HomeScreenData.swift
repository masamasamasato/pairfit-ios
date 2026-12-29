import Foundation
import SwiftUI

/// ホーム表示用。パートナーの生体重・BMI は持たない。
struct HomeScreenData: Equatable {
    var myName: String
    var partnerName: String
    var myGender: Gender
    var partnerGender: Gender
    var myStage: Int
    var partnerStage: Int
    var myColorHex: UInt32
    var partnerColorHex: UInt32
    var myWeightChangeKg: Double?
    var partnerWeightChangeKg: Double?
    var myDistanceKm: Double
    var partnerDistanceKm: Double
    var listMyWeightSeries: [Double?]
    var listPartnerWeightSeries: [Double?]
    var listMyDistanceSeries: [Double?]
    var listPartnerDistanceSeries: [Double?]
    var listSeriesDates: [String]
    var hasPartner: Bool
    var journeyCourseID: String?
    var journeyMyKm: Double?
    var journeyPartnerKm: Double?

    var myColor: Color { Color(hex: myColorHex) }
    var partnerColor: Color { Color(hex: partnerColorHex) }

    var weightChange: WeeklyWeightComparison {
        WeeklyWeightComparison(myDeltaKg: myWeightChangeKg, partnerDeltaKg: partnerWeightChangeKg)
    }
}
