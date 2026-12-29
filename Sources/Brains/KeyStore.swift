import Foundation
import Security

/// Your keys, in the Mac's Keychain. They never leave this device in a backup and are never written to a file.
public enum KeyStore {
    private static func place(_ service: String) -> [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: "dev.friday.app", kSecAttrAccount: "\(service)-api-key"]
    }

    public static func save(_ key: String, for service: String = "claude") throws {
        // A header can't hold a line break, and a pasted key often ends in one.
        guard !key.isEmpty, key.allSatisfy({ $0.isASCII && !$0.isWhitespace && !$0.isNewline }) else { throw BrainTrouble("That doesn't look like a key") }
        forget(service)
        var item = place(service)
        item[kSecValueData] = Data(key.utf8)
        item[kSecAttrAccessible] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        let status = SecItemAdd(item as CFDictionary, nil)
        guard status == errSecSuccess else { throw BrainTrouble("the Keychain refused the key (\(status))") }
    }

    public static func read(_ service: String = "claude") -> String? {
        var query = place(service)
        query[kSecReturnData] = true
        var found: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &found) == errSecSuccess, let data = found as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// Without reading it, so the Mac has nothing to ask you.
    public static func has(_ service: String) -> Bool { SecItemCopyMatching(place(service) as CFDictionary, nil) == errSecSuccess }

    public static func forget(_ service: String = "claude") { SecItemDelete(place(service) as CFDictionary) }
}
