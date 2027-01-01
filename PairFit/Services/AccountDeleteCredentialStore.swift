import Foundation
import Security

/// 削除再開に使う再試行キーと receipt。UserDefaults ではなく ThisDeviceOnly の Keychain に置く。
enum AccountDeleteCredentialStore {
    private static let service = "app.pairfit.ios.account-deletion"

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

    static func clear() {
        delete(account: AccountDeleteConst.receiptDefaultsKey)
        delete(account: AccountDeleteConst.requestKeyDefaultsKey)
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
        delete(account: account)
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

    private static func delete(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}
