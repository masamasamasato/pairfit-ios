import Foundation
import PairFitAPI

/// 招待コードの形式、招待リンク、共有本文。
enum InviteCode {
    static func normalized(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }

    static func isValid(_ raw: String) -> Bool {
        validated(raw) != nil
    }

    static func validated(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.unicodeScalars.allSatisfy(\.isASCII) else { return nil }
        let code = trimmed.uppercased()
        guard code.hasPrefix(InviteConst.prefix) else { return nil }
        let body = String(code.dropFirst(InviteConst.prefix.count))
        guard body.count == InviteConst.bodyLength else { return nil }
        guard body.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) else { return nil }
        return code
    }

    static func inviteURL(code: String) -> URL? {
        guard let valid = validated(code) else { return nil }
        var components = URLComponents()
        components.scheme = InviteConst.urlScheme
        components.host = InviteConst.urlHost
        components.queryItems = [URLQueryItem(name: InviteConst.urlCodeQuery, value: valid)]
        return components.url
    }

    static func parse(_ url: URL) -> String? {
        guard url.scheme?.lowercased() == InviteConst.urlScheme else { return nil }
        guard url.host?.lowercased() == InviteConst.urlHost else { return nil }
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        guard let raw = items.first(where: { $0.name == InviteConst.urlCodeQuery })?.value else { return nil }
        return validated(raw)
    }

    static func shareText(inviterName: String, code: String) -> String? {
        guard let valid = validated(code), let url = inviteURL(code: valid) else { return nil }
        let name = ProfileIdentity.resolvedDisplayName(inviterName)
        return "\(name)\(InviteConst.shareLead)\(valid)\n\(url.absoluteString)"
    }

    static func expiryCaption(expiresAt: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: InviteConst.expiryLocale)
        formatter.dateFormat = InviteConst.expiryDateFormat
        return formatter.string(from: expiresAt) + InviteConst.expirySuffix
    }

    static func parseExpiry(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = withFraction.date(from: raw) { return date }
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        return plain.date(from: raw)
    }

    static func localExpiry(from now: Date) -> Date {
        now.addingTimeInterval(TimeInterval(InviteConst.expiresDays) * InviteConst.secondsPerDay)
    }

    static func makeLocalCode(randomByte: (Int) -> UInt8 = { _ in UInt8.random(in: 0...255) }) -> String {
        var code = InviteConst.prefix
        let charset = Array(InviteConst.charset)
        for index in 0..<InviteConst.bodyLength {
            let byte = Int(randomByte(index))
            code.append(charset[byte % charset.count])
        }
        return code
    }
}

/// パートナー連携シートの表示切替。
enum PartnerLinkPresentation {
    static func isPaired(status: PairStatus) -> Bool {
        status == .paired
    }

    static func isPaired(partnerName: String, partnerDisplayName: String) -> Bool {
        ProfileIdentity.isDisplayNameSet(partnerName) || ProfileIdentity.isDisplayNameSet(partnerDisplayName)
    }

    static func showsInvite(isPaired: Bool) -> Bool {
        !isPaired
    }

    static func showsJoinField(isPaired: Bool) -> Bool {
        !isPaired
    }

    static func showsUnlink(isPaired: Bool) -> Bool {
        isPaired
    }
}

/// 招待リンクを開いたときの行き先。連携はここでは進めない。
enum InviteOpenRoute: Equatable {
    case ignore
    case welcomeEntry
    case partnerEntry
    case alreadyPaired
}

enum InviteOpenRouter {
    static func route(
        code: String?,
        hasCompletedOnboarding: Bool,
        isPaired: Bool
    ) -> InviteOpenRoute {
        guard code != nil else { return .ignore }
        if !hasCompletedOnboarding { return .welcomeEntry }
        if isPaired { return .alreadyPaired }
        return .partnerEntry
    }
}

/// 登録済みで招待リンクを開いたとき、今回のペア状態が取れるまで入力へ進まない。
enum InvitePairStatusPresentation {
    static func showsRetry(
        hasPendingCode: Bool,
        isHome: Bool,
        inviteCheckConfirmed: Bool,
        fetchFailed: Bool
    ) -> Bool {
        hasPendingCode && isHome && !inviteCheckConfirmed && fetchFailed
    }

    static func shouldWaitForFreshStatus(
        hasPendingCode: Bool,
        isHome: Bool,
        skipsApi: Bool,
        inviteCheckConfirmed: Bool
    ) -> Bool {
        hasPendingCode && isHome && !skipsApi && !inviteCheckConfirmed
    }

    static func confirmsInvite(
        startedCheckID: Int,
        currentCheckID: Int,
        hasPendingCode: Bool
    ) -> Bool {
        hasPendingCode && startedCheckID == currentCheckID
    }

    static func acceptsPairStatus(
        startedCheckID: Int,
        currentCheckID: Int
    ) -> Bool {
        startedCheckID == currentCheckID
    }

    static func acceptsPairFetch(startedSeq: Int, currentSeq: Int) -> Bool {
        startedSeq == currentSeq
    }

    static func canFillPendingInvite(
        inviteCheckConfirmed: Bool,
        skipsApi: Bool
    ) -> Bool {
        skipsApi || inviteCheckConfirmed
    }

    static func marksFetchFailed(
        startedCheckID: Int,
        currentCheckID: Int,
        hasPendingCode: Bool,
        inviteCheckConfirmed: Bool,
        inFlightCount: Int
    ) -> Bool {
        hasPendingCode
            && startedCheckID == currentCheckID
            && !inviteCheckConfirmed
            && inFlightCount == 0
    }
}

/// API が使えないときの端末内招待。有効なコードがあれば再利用する。
enum LocalInviteStore {
    static func current(
        now: Date = Date(),
        defaults: UserDefaults = .standard
    ) -> (code: String, expiresAt: Date)? {
        guard let code = defaults.string(forKey: InviteConst.localCodeDefaultsKey),
              let valid = InviteCode.validated(code)
        else {
            return nil
        }
        let expiry = defaults.double(forKey: InviteConst.localExpiryDefaultsKey)
        guard expiry > 0 else { return nil }
        let expiresAt = Date(timeIntervalSince1970: expiry)
        guard expiresAt > now else { return nil }
        return (valid, expiresAt)
    }

    static func clear(defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: InviteConst.localCodeDefaultsKey)
        defaults.removeObject(forKey: InviteConst.localExpiryDefaultsKey)
    }

    static func issue(
        now: Date = Date(),
        defaults: UserDefaults = .standard
    ) -> (code: String, expiresAt: Date) {
        if let existing = current(now: now, defaults: defaults) {
            return existing
        }
        let code = InviteCode.makeLocalCode()
        let expiresAt = InviteCode.localExpiry(from: now)
        defaults.set(code, forKey: InviteConst.localCodeDefaultsKey)
        defaults.set(expiresAt.timeIntervalSince1970, forKey: InviteConst.localExpiryDefaultsKey)
        return (code, expiresAt)
    }
}
