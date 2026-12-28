import Foundation
import Security

/// Keeps small secrets, such as who is signed in, in the system's Keychain.
enum Keychain {
    static func string(for key: String) -> String? {
        var query = item(key)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// Pass `nil` to remove the value.
    static func set(_ value: String?, for key: String) {
        SecItemDelete(item(key) as CFDictionary)
        guard let value else { return }
        var newItem = item(key)
        newItem[kSecValueData as String] = Data(value.utf8)
        newItem[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(newItem as CFDictionary, nil)
    }

    private static func item(_ key: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrAccount as String: key]
    }
}
