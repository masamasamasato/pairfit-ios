import Foundation

enum ProfileIdentity {
    static let fallbackDisplayName = DisplayNameConst.selfFallback
    static let fallbackPartnerName = DisplayNameConst.partnerFallback
    static let unsetLabel = "未設定"

    static func normalizedDisplayName(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func isDisplayNameSet(_ raw: String) -> Bool {
        !normalizedDisplayName(raw).isEmpty
    }

    static func resolvedDisplayName(_ raw: String) -> String {
        let trimmed = normalizedDisplayName(raw)
        return trimmed.isEmpty ? fallbackDisplayName : trimmed
    }

    /// 自分の名前はプロフィールを優先し、空なら home/summary の me.name、それも空なら「あなた」。
    static func preferredSelfDisplayName(profileName: String, summaryName: String?) -> String {
        if isDisplayNameSet(profileName) {
            return normalizedDisplayName(profileName)
        }
        if let summaryName, isDisplayNameSet(summaryName) {
            return normalizedDisplayName(summaryName)
        }
        return fallbackDisplayName
    }

    static func resolvedPartnerName(_ raw: String) -> String {
        let trimmed = normalizedDisplayName(raw)
        return trimmed.isEmpty ? fallbackPartnerName : trimmed
    }

    static func managementDisplayName(_ raw: String) -> String {
        isDisplayNameSet(raw) ? normalizedDisplayName(raw) : unsetLabel
    }
}

enum ResidenceGranularity: String, Codable, CaseIterable, Identifiable {
    case country
    case region
    case area

    var id: String { rawValue }

    var chipTitle: String {
        switch self {
        case .country: return "国のみ"
        case .region: return "地方"
        case .area: return "都道府県・州"
        }
    }
}

enum ResidenceCountry: String, Codable, CaseIterable, Identifiable {
    case japan
    case unitedStates
    case unitedKingdom
    case france
    case germany
    case southKorea
    case taiwan
    case singapore
    case australia
    case canada
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .japan: return "日本"
        case .unitedStates: return "アメリカ"
        case .unitedKingdom: return "イギリス"
        case .france: return "フランス"
        case .germany: return "ドイツ"
        case .southKorea: return "韓国"
        case .taiwan: return "台湾"
        case .singapore: return "シンガポール"
        case .australia: return "オーストラリア"
        case .canada: return "カナダ"
        case .other: return "その他"
        }
    }

    var isoCode: String? {
        switch self {
        case .japan: return "JP"
        case .unitedStates: return "US"
        case .unitedKingdom: return "GB"
        case .france: return "FR"
        case .germany: return "DE"
        case .southKorea: return "KR"
        case .taiwan: return "TW"
        case .singapore: return "SG"
        case .australia: return "AU"
        case .canada: return "CA"
        case .other: return nil
        }
    }
}

enum JapanRegion: String, Codable, CaseIterable, Identifiable {
    case hokkaido
    case tohoku
    case kanto
    case chubu
    case kansai
    case chugoku
    case shikoku
    case kyushuOkinawa

    var id: String { rawValue }

    var title: String {
        switch self {
        case .hokkaido: return "北海道"
        case .tohoku: return "東北"
        case .kanto: return "関東"
        case .chubu: return "中部"
        case .kansai: return "関西"
        case .chugoku: return "中国"
        case .shikoku: return "四国"
        case .kyushuOkinawa: return "九州・沖縄"
        }
    }

    var prefectures: [JapanPrefecture] {
        JapanPrefecture.allCases.filter { $0.region == self }
    }
}

enum JapanPrefecture: String, Codable, CaseIterable, Identifiable {
    case hokkaido
    case aomori, iwate, miyagi, akita, yamagata, fukushima
    case ibaraki, tochigi, gunma, saitama, chiba, tokyo, kanagawa
    case niigata, toyama, ishikawa, fukui, yamanashi, nagano, gifu, shizuoka, aichi
    case mie, shiga, kyoto, osaka, hyogo, nara, wakayama
    case tottori, shimane, okayama, hiroshima, yamaguchi
    case tokushima, kagawa, ehime, kochi
    case fukuoka, saga, nagasaki, kumamoto, oita, miyazaki, kagoshima, okinawa

    var id: String { rawValue }

    var title: String {
        switch self {
        case .hokkaido: return "北海道"
        case .aomori: return "青森県"
        case .iwate: return "岩手県"
        case .miyagi: return "宮城県"
        case .akita: return "秋田県"
        case .yamagata: return "山形県"
        case .fukushima: return "福島県"
        case .ibaraki: return "茨城県"
        case .tochigi: return "栃木県"
        case .gunma: return "群馬県"
        case .saitama: return "埼玉県"
        case .chiba: return "千葉県"
        case .tokyo: return "東京都"
        case .kanagawa: return "神奈川県"
        case .niigata: return "新潟県"
        case .toyama: return "富山県"
        case .ishikawa: return "石川県"
        case .fukui: return "福井県"
        case .yamanashi: return "山梨県"
        case .nagano: return "長野県"
        case .gifu: return "岐阜県"
        case .shizuoka: return "静岡県"
        case .aichi: return "愛知県"
        case .mie: return "三重県"
        case .shiga: return "滋賀県"
        case .kyoto: return "京都府"
        case .osaka: return "大阪府"
        case .hyogo: return "兵庫県"
        case .nara: return "奈良県"
        case .wakayama: return "和歌山県"
        case .tottori: return "鳥取県"
        case .shimane: return "島根県"
        case .okayama: return "岡山県"
        case .hiroshima: return "広島県"
        case .yamaguchi: return "山口県"
        case .tokushima: return "徳島県"
        case .kagawa: return "香川県"
        case .ehime: return "愛媛県"
        case .kochi: return "高知県"
        case .fukuoka: return "福岡県"
        case .saga: return "佐賀県"
        case .nagasaki: return "長崎県"
        case .kumamoto: return "熊本県"
        case .oita: return "大分県"
        case .miyazaki: return "宮崎県"
        case .kagoshima: return "鹿児島県"
        case .okinawa: return "沖縄県"
        }
    }

    var englishName: String {
        switch self {
        case .hokkaido: return "Hokkaido"
        case .aomori: return "Aomori"
        case .iwate: return "Iwate"
        case .miyagi: return "Miyagi"
        case .akita: return "Akita"
        case .yamagata: return "Yamagata"
        case .fukushima: return "Fukushima"
        case .ibaraki: return "Ibaraki"
        case .tochigi: return "Tochigi"
        case .gunma: return "Gunma"
        case .saitama: return "Saitama"
        case .chiba: return "Chiba"
        case .tokyo: return "Tokyo"
        case .kanagawa: return "Kanagawa"
        case .niigata: return "Niigata"
        case .toyama: return "Toyama"
        case .ishikawa: return "Ishikawa"
        case .fukui: return "Fukui"
        case .yamanashi: return "Yamanashi"
        case .nagano: return "Nagano"
        case .gifu: return "Gifu"
        case .shizuoka: return "Shizuoka"
        case .aichi: return "Aichi"
        case .mie: return "Mie"
        case .shiga: return "Shiga"
        case .kyoto: return "Kyoto"
        case .osaka: return "Osaka"
        case .hyogo: return "Hyogo"
        case .nara: return "Nara"
        case .wakayama: return "Wakayama"
        case .tottori: return "Tottori"
        case .shimane: return "Shimane"
        case .okayama: return "Okayama"
        case .hiroshima: return "Hiroshima"
        case .yamaguchi: return "Yamaguchi"
        case .tokushima: return "Tokushima"
        case .kagawa: return "Kagawa"
        case .ehime: return "Ehime"
        case .kochi: return "Kochi"
        case .fukuoka: return "Fukuoka"
        case .saga: return "Saga"
        case .nagasaki: return "Nagasaki"
        case .kumamoto: return "Kumamoto"
        case .oita: return "Oita"
        case .miyazaki: return "Miyazaki"
        case .kagoshima: return "Kagoshima"
        case .okinawa: return "Okinawa"
        }
    }

    var region: JapanRegion {
        switch self {
        case .hokkaido:
            return .hokkaido
        case .aomori, .iwate, .miyagi, .akita, .yamagata, .fukushima:
            return .tohoku
        case .ibaraki, .tochigi, .gunma, .saitama, .chiba, .tokyo, .kanagawa:
            return .kanto
        case .niigata, .toyama, .ishikawa, .fukui, .yamanashi, .nagano, .gifu, .shizuoka, .aichi:
            return .chubu
        case .mie, .shiga, .kyoto, .osaka, .hyogo, .nara, .wakayama:
            return .kansai
        case .tottori, .shimane, .okayama, .hiroshima, .yamaguchi:
            return .chugoku
        case .tokushima, .kagawa, .ehime, .kochi:
            return .shikoku
        case .fukuoka, .saga, .nagasaki, .kumamoto, .oita, .miyazaki, .kagoshima, .okinawa:
            return .kyushuOkinawa
        }
    }

    static func matching(_ raw: String?) -> JapanPrefecture? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let folded = trimmed.lowercased()
        return allCases.first { prefecture in
            prefecture.title == trimmed
                || prefecture.englishName.lowercased() == folded
                || prefecture.englishName.lowercased() + " prefecture" == folded
                || prefecture.title.replacingOccurrences(of: "県", with: "") == trimmed
                || prefecture.title.replacingOccurrences(of: "府", with: "") == trimmed
                || prefecture.title.replacingOccurrences(of: "都", with: "") == trimmed
        }
    }
}

enum ResidenceCountryNames {
    static func shortName(code: String?, fallback: String) -> String {
        switch code?.uppercased() {
        case "JP": return "日本"
        case "US": return "アメリカ"
        case "GB": return "イギリス"
        case "FR": return "フランス"
        case "DE": return "ドイツ"
        case "KR": return "韓国"
        case "TW": return "台湾"
        case "SG": return "シンガポール"
        case "AU": return "オーストラリア"
        case "CA": return "カナダ"
        default:
            let trimmed = fallback.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? ProfileIdentity.unsetLabel : trimmed
        }
    }
}

struct ResidencePlacemark: Equatable {
    var latitude: Double
    var longitude: Double
    var countryCode: String?
    var countryName: String?
    var administrativeArea: String?
    var locality: String?
}

struct ResidenceArea: Codable, Equatable {
    var latitude: Double?
    var longitude: Double?
    var countryCode: String?
    var countryName: String
    var administrativeArea: String?
    var subRegion: String?
    var locality: String?
    var granularity: ResidenceGranularity

    static let unset = ResidenceArea(
        latitude: nil,
        longitude: nil,
        countryCode: nil,
        countryName: "",
        administrativeArea: nil,
        subRegion: nil,
        locality: nil,
        granularity: .country
    )

    var isSet: Bool {
        !(countryCode ?? "").isEmpty || !countryName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var isJapan: Bool {
        countryCode?.uppercased() == "JP" || countryName == "日本"
    }

    var shortCountryName: String {
        ResidenceCountryNames.shortName(code: countryCode, fallback: countryName)
    }

    /// 都道府県・州まで取れているか。新しい保存はここまで揃っている必要がある。
    var hasPrefectureLevel: Bool {
        isSet && !(administrativeArea ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func normalized() -> ResidenceArea {
        guard isSet else { return .unset }
        var copy = self
        copy.countryName = copy.countryName.trimmingCharacters(in: .whitespacesAndNewlines)
        if copy.countryName.isEmpty {
            copy.countryName = copy.shortCountryName
        }
        copy.administrativeArea = Self.cleaned(copy.administrativeArea)
        copy.subRegion = Self.cleaned(copy.subRegion)
        // 市区町村より細かい位置は保存しない。
        copy.locality = nil
        if copy.isJapan, let prefecture = JapanPrefecture.matching(copy.administrativeArea) {
            copy.administrativeArea = prefecture.title
            copy.subRegion = prefecture.region.title
        }
        if copy.hasPrefectureLevel {
            copy.granularity = .area
        } else if copy.isJapan, copy.subRegion != nil {
            copy.granularity = .region
        } else {
            copy.granularity = .country
        }
        copy.replacePreciseCoordinate()
        return copy
    }

    /// 保存する座標は県・州の代表点だけにする。
    mutating func replacePreciseCoordinate() {
        guard let administrativeArea, !administrativeArea.isEmpty else {
            latitude = nil
            longitude = nil
            return
        }
        let anchor = ResidenceResolver.fallbackPlaces.first {
            $0.administrativeArea == administrativeArea
                && ($0.countryCode == countryCode || countryCode == nil)
        }
        latitude = anchor?.latitude
        longitude = anchor?.longitude
    }

    /// データ管理やプロフィール向けの短い表示。県・州があれば必ずそこまで出す。
    var summaryText: String {
        guard isSet else { return ProfileIdentity.unsetLabel }
        if let administrativeArea, !administrativeArea.isEmpty {
            if let subRegion, !subRegion.isEmpty, subRegion != administrativeArea {
                return "\(administrativeArea)（\(subRegion)）"
            }
            if administrativeArea == shortCountryName {
                return administrativeArea
            }
            return "\(administrativeArea)（\(shortCountryName)）"
        }
        if let subRegion, !subRegion.isEmpty {
            return "\(subRegion)（\(shortCountryName)）"
        }
        return shortCountryName
    }

    /// 例: `日本・関東・東京都` / `アメリカ・California`
    var pathText: String {
        guard isSet else { return ProfileIdentity.unsetLabel }
        var parts = [shortCountryName]
        if let subRegion, !subRegion.isEmpty, subRegion != administrativeArea {
            parts.append(subRegion)
        }
        if let administrativeArea, !administrativeArea.isEmpty, administrativeArea != shortCountryName {
            parts.append(administrativeArea)
        }
        return parts.joined(separator: "・")
    }

    private static func cleaned(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    enum CodingKeys: String, CodingKey {
        case latitude, longitude, countryCode, countryName
        case administrativeArea, subRegion, locality, granularity
        case country, region, prefecture
    }

    init(
        latitude: Double?,
        longitude: Double?,
        countryCode: String?,
        countryName: String,
        administrativeArea: String?,
        subRegion: String?,
        locality: String?,
        granularity: ResidenceGranularity
    ) {
        self.latitude = latitude
        self.longitude = longitude
        self.countryCode = countryCode
        self.countryName = countryName
        self.administrativeArea = administrativeArea
        self.subRegion = subRegion
        self.locality = locality
        self.granularity = granularity
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let hasModernFields = container.contains(.countryName)
            || container.contains(.countryCode)
            || container.contains(.granularity)
            || container.contains(.latitude)

        if hasModernFields {
            latitude = try container.decodeIfPresent(Double.self, forKey: .latitude)
            longitude = try container.decodeIfPresent(Double.self, forKey: .longitude)
            countryCode = try container.decodeIfPresent(String.self, forKey: .countryCode)
            countryName = try container.decodeIfPresent(String.self, forKey: .countryName) ?? ""
            administrativeArea = try container.decodeIfPresent(String.self, forKey: .administrativeArea)
            subRegion = try container.decodeIfPresent(String.self, forKey: .subRegion)
            locality = try container.decodeIfPresent(String.self, forKey: .locality)
            granularity = try container.decodeIfPresent(ResidenceGranularity.self, forKey: .granularity) ?? .area
            self = normalized()
            return
        }

        let legacyCountry = try container.decodeIfPresent(ResidenceCountry.self, forKey: .country)
        let legacyRegion = try container.decodeIfPresent(JapanRegion.self, forKey: .region)
        let legacyPrefecture = try container.decodeIfPresent(JapanPrefecture.self, forKey: .prefecture)
        guard let legacyCountry else {
            self = .unset
            return
        }

        let granularity: ResidenceGranularity
        if legacyPrefecture != nil {
            granularity = .area
        } else if legacyRegion != nil {
            granularity = .region
        } else {
            granularity = .country
        }

        self = ResidenceArea(
            latitude: nil,
            longitude: nil,
            countryCode: legacyCountry.isoCode,
            countryName: legacyCountry.title,
            administrativeArea: legacyPrefecture?.title,
            subRegion: legacyRegion?.title ?? legacyPrefecture?.region.title,
            locality: nil,
            granularity: granularity
        ).normalized()
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(latitude, forKey: .latitude)
        try container.encodeIfPresent(longitude, forKey: .longitude)
        try container.encodeIfPresent(countryCode, forKey: .countryCode)
        try container.encode(countryName, forKey: .countryName)
        try container.encodeIfPresent(administrativeArea, forKey: .administrativeArea)
        try container.encodeIfPresent(subRegion, forKey: .subRegion)
        try container.encode(granularity, forKey: .granularity)
    }
}

enum ResidenceResolver {
    struct FallbackPlace: Equatable {
        var latitude: Double
        var longitude: Double
        var countryCode: String
        var countryName: String
        var administrativeArea: String
    }

    /// 逆ジオコーディングで県・州が取れないとき、この距離以内なら近い陸地へ寄せる。
    static let nearbyLandLimitKm = 350.0

    static let japanPrefectureAnchors: [FallbackPlace] = [
        .init(latitude: 43.0642, longitude: 141.3469, countryCode: "JP", countryName: "日本", administrativeArea: "北海道"),
        .init(latitude: 40.8244, longitude: 140.7400, countryCode: "JP", countryName: "日本", administrativeArea: "青森県"),
        .init(latitude: 39.7036, longitude: 141.1527, countryCode: "JP", countryName: "日本", administrativeArea: "岩手県"),
        .init(latitude: 38.2688, longitude: 140.8721, countryCode: "JP", countryName: "日本", administrativeArea: "宮城県"),
        .init(latitude: 39.7186, longitude: 140.1024, countryCode: "JP", countryName: "日本", administrativeArea: "秋田県"),
        .init(latitude: 38.2404, longitude: 140.3633, countryCode: "JP", countryName: "日本", administrativeArea: "山形県"),
        .init(latitude: 37.7503, longitude: 140.4676, countryCode: "JP", countryName: "日本", administrativeArea: "福島県"),
        .init(latitude: 36.3418, longitude: 140.4468, countryCode: "JP", countryName: "日本", administrativeArea: "茨城県"),
        .init(latitude: 36.5657, longitude: 139.8836, countryCode: "JP", countryName: "日本", administrativeArea: "栃木県"),
        .init(latitude: 36.3911, longitude: 139.0608, countryCode: "JP", countryName: "日本", administrativeArea: "群馬県"),
        .init(latitude: 35.8569, longitude: 139.6489, countryCode: "JP", countryName: "日本", administrativeArea: "埼玉県"),
        .init(latitude: 35.6047, longitude: 140.1233, countryCode: "JP", countryName: "日本", administrativeArea: "千葉県"),
        .init(latitude: 35.6895, longitude: 139.6917, countryCode: "JP", countryName: "日本", administrativeArea: "東京都"),
        .init(latitude: 35.4478, longitude: 139.6425, countryCode: "JP", countryName: "日本", administrativeArea: "神奈川県"),
        .init(latitude: 37.9026, longitude: 139.0236, countryCode: "JP", countryName: "日本", administrativeArea: "新潟県"),
        .init(latitude: 36.6953, longitude: 137.2113, countryCode: "JP", countryName: "日本", administrativeArea: "富山県"),
        .init(latitude: 36.5947, longitude: 136.6256, countryCode: "JP", countryName: "日本", administrativeArea: "石川県"),
        .init(latitude: 36.0652, longitude: 136.2216, countryCode: "JP", countryName: "日本", administrativeArea: "福井県"),
        .init(latitude: 35.6642, longitude: 138.5684, countryCode: "JP", countryName: "日本", administrativeArea: "山梨県"),
        .init(latitude: 36.6513, longitude: 138.1810, countryCode: "JP", countryName: "日本", administrativeArea: "長野県"),
        .init(latitude: 35.3912, longitude: 136.7223, countryCode: "JP", countryName: "日本", administrativeArea: "岐阜県"),
        .init(latitude: 34.9769, longitude: 138.3831, countryCode: "JP", countryName: "日本", administrativeArea: "静岡県"),
        .init(latitude: 35.1802, longitude: 136.9066, countryCode: "JP", countryName: "日本", administrativeArea: "愛知県"),
        .init(latitude: 34.7303, longitude: 136.5086, countryCode: "JP", countryName: "日本", administrativeArea: "三重県"),
        .init(latitude: 35.0045, longitude: 135.8686, countryCode: "JP", countryName: "日本", administrativeArea: "滋賀県"),
        .init(latitude: 35.0214, longitude: 135.7556, countryCode: "JP", countryName: "日本", administrativeArea: "京都府"),
        .init(latitude: 34.6863, longitude: 135.5200, countryCode: "JP", countryName: "日本", administrativeArea: "大阪府"),
        .init(latitude: 34.6913, longitude: 135.1830, countryCode: "JP", countryName: "日本", administrativeArea: "兵庫県"),
        .init(latitude: 34.6851, longitude: 135.8048, countryCode: "JP", countryName: "日本", administrativeArea: "奈良県"),
        .init(latitude: 34.2260, longitude: 135.1675, countryCode: "JP", countryName: "日本", administrativeArea: "和歌山県"),
        .init(latitude: 35.5039, longitude: 134.2377, countryCode: "JP", countryName: "日本", administrativeArea: "鳥取県"),
        .init(latitude: 35.4723, longitude: 133.0505, countryCode: "JP", countryName: "日本", administrativeArea: "島根県"),
        .init(latitude: 34.6618, longitude: 133.9344, countryCode: "JP", countryName: "日本", administrativeArea: "岡山県"),
        .init(latitude: 34.3966, longitude: 132.4596, countryCode: "JP", countryName: "日本", administrativeArea: "広島県"),
        .init(latitude: 34.1859, longitude: 131.4706, countryCode: "JP", countryName: "日本", administrativeArea: "山口県"),
        .init(latitude: 34.0658, longitude: 134.5593, countryCode: "JP", countryName: "日本", administrativeArea: "徳島県"),
        .init(latitude: 34.3401, longitude: 134.0434, countryCode: "JP", countryName: "日本", administrativeArea: "香川県"),
        .init(latitude: 33.8416, longitude: 132.7657, countryCode: "JP", countryName: "日本", administrativeArea: "愛媛県"),
        .init(latitude: 33.5597, longitude: 133.5311, countryCode: "JP", countryName: "日本", administrativeArea: "高知県"),
        .init(latitude: 33.6064, longitude: 130.4181, countryCode: "JP", countryName: "日本", administrativeArea: "福岡県"),
        .init(latitude: 33.2494, longitude: 130.2988, countryCode: "JP", countryName: "日本", administrativeArea: "佐賀県"),
        .init(latitude: 32.7448, longitude: 129.8737, countryCode: "JP", countryName: "日本", administrativeArea: "長崎県"),
        .init(latitude: 32.7898, longitude: 130.7417, countryCode: "JP", countryName: "日本", administrativeArea: "熊本県"),
        .init(latitude: 33.2382, longitude: 131.6126, countryCode: "JP", countryName: "日本", administrativeArea: "大分県"),
        .init(latitude: 31.9111, longitude: 131.4239, countryCode: "JP", countryName: "日本", administrativeArea: "宮崎県"),
        .init(latitude: 31.5602, longitude: 130.5581, countryCode: "JP", countryName: "日本", administrativeArea: "鹿児島県"),
        .init(latitude: 26.2124, longitude: 127.6809, countryCode: "JP", countryName: "日本", administrativeArea: "沖縄県")
    ]

    static let overseasAnchors: [FallbackPlace] = [
        .init(latitude: 37.7749, longitude: -122.4194, countryCode: "US", countryName: "アメリカ", administrativeArea: "California"),
        .init(latitude: 34.0522, longitude: -118.2437, countryCode: "US", countryName: "アメリカ", administrativeArea: "California"),
        .init(latitude: 40.7128, longitude: -74.0060, countryCode: "US", countryName: "アメリカ", administrativeArea: "New York"),
        .init(latitude: 41.8781, longitude: -87.6298, countryCode: "US", countryName: "アメリカ", administrativeArea: "Illinois"),
        .init(latitude: 29.7604, longitude: -95.3698, countryCode: "US", countryName: "アメリカ", administrativeArea: "Texas"),
        .init(latitude: 47.6062, longitude: -122.3321, countryCode: "US", countryName: "アメリカ", administrativeArea: "Washington"),
        .init(latitude: 51.5074, longitude: -0.1278, countryCode: "GB", countryName: "イギリス", administrativeArea: "England"),
        .init(latitude: 48.8566, longitude: 2.3522, countryCode: "FR", countryName: "フランス", administrativeArea: "Île-de-France"),
        .init(latitude: 52.5200, longitude: 13.4050, countryCode: "DE", countryName: "ドイツ", administrativeArea: "Berlin"),
        .init(latitude: 37.5665, longitude: 126.9780, countryCode: "KR", countryName: "韓国", administrativeArea: "Seoul"),
        .init(latitude: 25.0330, longitude: 121.5654, countryCode: "TW", countryName: "台湾", administrativeArea: "Taipei"),
        .init(latitude: 1.3521, longitude: 103.8198, countryCode: "SG", countryName: "シンガポール", administrativeArea: "Singapore"),
        .init(latitude: -33.8688, longitude: 151.2093, countryCode: "AU", countryName: "オーストラリア", administrativeArea: "New South Wales"),
        .init(latitude: 43.6532, longitude: -79.3832, countryCode: "CA", countryName: "カナダ", administrativeArea: "Ontario")
    ]

    static var fallbackPlaces: [FallbackPlace] {
        japanPrefectureAnchors + overseasAnchors
    }

    static func area(from placemark: ResidencePlacemark) -> ResidenceArea {
        let code = placemark.countryCode?.uppercased()
        let countryName = ResidenceCountryNames.shortName(
            code: code,
            fallback: placemark.countryName ?? ""
        )
        var administrative = placemark.administrativeArea?.trimmingCharacters(in: .whitespacesAndNewlines)
        if administrative?.isEmpty == true {
            administrative = nil
        }
        // 州が取れない都市国家などは、国名を県・州相当として残す。
        if administrative == nil, code == "SG" {
            administrative = "Singapore"
        }
        var subRegion: String?
        if code == "JP", let prefecture = JapanPrefecture.matching(administrative) {
            administrative = prefecture.title
            subRegion = prefecture.region.title
        }
        return ResidenceArea(
            latitude: placemark.latitude,
            longitude: placemark.longitude,
            countryCode: code,
            countryName: countryName,
            administrativeArea: administrative,
            subRegion: subRegion,
            locality: nil,
            granularity: .area
        ).normalized()
    }

    /// 逆ジオコーディング結果を県・州単位に確定する。取れなければ近い陸地へ寄せ、遠すぎる海上は未設定のまま返す。
    static func resolvedArea(
        placemark: ResidencePlacemark?,
        latitude: Double,
        longitude: Double
    ) -> ResidenceArea {
        if let placemark {
            let resolved = area(from: placemark)
            if resolved.hasPrefectureLevel {
                return resolved
            }
        }
        return fallback(latitude: latitude, longitude: longitude)
    }

    static func fallback(latitude: Double, longitude: Double) -> ResidenceArea {
        guard let nearest = fallbackPlaces.min(by: {
            distanceKm(latitude, longitude, $0) < distanceKm(latitude, longitude, $1)
        }), distanceKm(latitude, longitude, nearest) <= nearbyLandLimitKm else {
            return .unset
        }
        return area(
            from: ResidencePlacemark(
                latitude: latitude,
                longitude: longitude,
                countryCode: nearest.countryCode,
                countryName: nearest.countryName,
                administrativeArea: nearest.administrativeArea,
                locality: nil
            )
        )
    }

    static func distanceKm(_ latitude: Double, _ longitude: Double, _ place: FallbackPlace) -> Double {
        let earthRadiusKm = 6371.0
        let lat1 = latitude * .pi / 180
        let lat2 = place.latitude * .pi / 180
        let dLat = (place.latitude - latitude) * .pi / 180
        let dLon = (place.longitude - longitude) * .pi / 180
        let a = sin(dLat / 2) * sin(dLat / 2)
            + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * earthRadiusKm * asin(min(1, sqrt(a)))
    }
}

extension UserProfile {
    var resolvedDisplayName: String {
        ProfileIdentity.resolvedDisplayName(displayName)
    }

    var resolvedPartnerName: String {
        ProfileIdentity.resolvedPartnerName(partnerName)
    }

    var managementDisplayName: String {
        ProfileIdentity.managementDisplayName(displayName)
    }

    var hasProfileIdentity: Bool {
        ProfileIdentity.isDisplayNameSet(displayName) || residence.isSet
    }

    var identitySummary: String? {
        var parts: [String] = []
        if ProfileIdentity.isDisplayNameSet(displayName) {
            parts.append(ProfileIdentity.normalizedDisplayName(displayName))
        }
        if residence.isSet {
            parts.append(residence.summaryText)
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

extension PartnerSnapshot {
    var resolvedDisplayName: String {
        ProfileIdentity.resolvedPartnerName(displayName)
    }
}
