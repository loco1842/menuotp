import Foundation
import MenuOTPCore
import Security

/// Stores the Vault blob as one generic-password item in the file-based login Keychain (ADR-0001),
/// not synchronizable. Access is governed by the item's ACL (the app's code signature) and the login
/// keychain's lock state.
///
/// The item is saved with `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`, but without
/// `kSecUseDataProtectionKeychain` it lands in the file-based keychain, where Apple documents that
/// attribute as unsupported ("only if you also set … kSecUseDataProtectionKeychain … or
/// kSecAttrSynchronizable"; see also TN3137). Treat it as intent, not an enforced guarantee.
public struct KeychainVaultStore: VaultStore {
    public static let defaultService = "dev.loco.menuotp"

    public let service: String
    public let account: String

    public struct KeychainError: Error, CustomStringConvertible {
        public let status: OSStatus
        public var description: String {
            let message = SecCopyErrorMessageString(status, nil) as String? ?? "unknown error"
            return "Keychain error \(status): \(message)"
        }
    }

    public init(service: String = KeychainVaultStore.defaultService, account: String = "vault") {
        self.service = service
        self.account = account
    }

    private var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrSynchronizable as String: kCFBooleanFalse!,
        ]
    }

    public func load() throws -> Data? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        switch status {
        case errSecSuccess: return result as? Data
        case errSecItemNotFound: return nil
        default: throw KeychainError(status: status)
        }
    }

    public func save(_ data: Data) throws {
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
        ]
        let status = SecItemUpdate(baseQuery as CFDictionary, attributes as CFDictionary)
        switch status {
        case errSecSuccess:
            return
        case errSecItemNotFound:
            var item = baseQuery
            item.merge(attributes) { _, new in new }
            item[kSecAttrLabel as String] = "MenuOTP Vault"
            let addStatus = SecItemAdd(item as CFDictionary, nil)
            guard addStatus == errSecSuccess else { throw KeychainError(status: addStatus) }
        default:
            throw KeychainError(status: status)
        }
    }
}
