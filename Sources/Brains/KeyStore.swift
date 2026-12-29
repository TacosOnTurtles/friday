import Foundation
import Security

/// Your API key, in the Mac's Keychain. It never leaves this device and is never written to a file.
public enum KeyStore {
    private static var place: [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: "dev.friday.app", kSecAttrAccount: "claude-api-key"]
    }

    public static func save(_ key: String) throws {
        forget()
        var item = place
        item[kSecValueData] = Data(key.utf8)
        item[kSecAttrAccessible] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        let status = SecItemAdd(item as CFDictionary, nil)
        guard status == errSecSuccess else { throw BrainTrouble("the Keychain refused the key (\(status))") }
    }

    public static func read() -> String? {
        var query = place
        query[kSecReturnData] = true
        var found: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &found) == errSecSuccess, let data = found as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    public static func forget() { SecItemDelete(place as CFDictionary) }
}
