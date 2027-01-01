import Foundation
import Security

/// 削除再開に使う再試行キーと receipt。UserDefaults ではなく ThisDeviceOnly の Keychain に置く。
enum AccountDeleteCredentialStore {
    private static let service = "app.pairfit.ios.account-deletion"
#if DEBUG
    /// テストだけが、Keychain 消去の失敗を再現する。
    static var clearSucceedsForTests = true
#endif

    static func receipt() -> String {
        read(account: AccountDeleteConst.receiptDefaultsKey)
    }

    static func requestKey() -> String {
        read(account: AccountDeleteConst.requestKeyDefaultsKey)
    }

    @discardableResult
    static func setReceipt(_ value: String) -> Bool {
        write(value, account: AccountDeleteConst.receiptDefaultsKey)
    }

    @discardableResult
    static func setRequestKey(_ value: String) -> Bool {
        write(value, account: AccountDeleteConst.requestKeyDefaultsKey)
    }

    @discardableResult
    static func clear() -> Bool {
#if DEBUG
        if !clearSucceedsForTests { return false }
#endif
        let receiptCleared = delete(account: AccountDeleteConst.receiptDefaultsKey)
        let keyCleared = delete(account: AccountDeleteConst.requestKeyDefaultsKey)
        return receiptCleared && keyCleared
    }

    private static func read(account: String) -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    private static func write(_ value: String, account: String) -> Bool {
        guard delete(account: account) else { return false }
        guard !value.isEmpty else { return true }
        guard let data = value.data(using: .utf8) else { return false }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
            kSecValueData as String: data
        ]
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }

    private static func delete(account: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }
}
