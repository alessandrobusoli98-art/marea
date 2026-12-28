import Foundation
import Security

enum Portachiavi {
    private static func base(_ conto: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "com.raiseyouraudience.marea",
         kSecAttrAccount as String: conto]
    }
    static func leggi(_ conto: String) -> Data? {
        var q = base(conto); q[kSecReturnData as String] = true
        var r: CFTypeRef?
        return SecItemCopyMatching(q as CFDictionary, &r) == errSecSuccess ? r as? Data : nil
    }
    @discardableResult static func scrivi(_ conto: String, _ d: Data) -> Bool {
        let s = SecItemUpdate(base(conto) as CFDictionary, [kSecValueData as String: d] as CFDictionary)
        if s == errSecSuccess { return true }
        var q = base(conto); q[kSecValueData as String] = d
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }
    static func togli(_ conto: String) { SecItemDelete(base(conto) as CFDictionary) }
}
