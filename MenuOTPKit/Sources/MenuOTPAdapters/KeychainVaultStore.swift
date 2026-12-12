import Foundation
import MenuOTPCore
import Security

/// Stores the Vault blob as one generic-password item (ADR-0001), never synchronizable.
///
/// The app keeps it in the data protection keychain, where `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`
/// is enforced: the item is readable only while the Mac is unlocked and is never restored to another
/// Mac from a backup or Migration Assistant. That keychain needs the `keychain-access-groups`
/// entitlement, so it only works in a build signed with the Personal Team; an unsigned build gets
/// `errSecMissingEntitlement` (-34018) and `AppVaultStore` uses the login keychain instead.
///
/// Earlier builds kept the item in the file-based login keychain, where that attribute isn't
/// enforced (Apple TN3137). `KeychainVaultStore.app()` moves it out of there on first load.
public struct KeychainVaultStore: RemovableVaultStore {
    public static let defaultService = "dev.loco.menuotp"

    /// Which macOS keychain holds the item.
    public enum Location: Sendable {
        /// The data protection keychain (iOS-style): "this device only" is enforced.
        case dataProtection
        /// The file-based login keychain used by earlier builds; only read to move the Vault out.
        case loginKeychain
    }

    public let service: String
    public let account: String
    public let location: Location
    /// The item's name in Keychain Access and Passwords, set when the item is first created.
    public let label: String

    public struct KeychainError: Error, CustomStringConvertible {
        public let status: OSStatus
        public var description: String {
            let message = SecCopyErrorMessageString(status, nil) as String? ?? "unknown error"
            if status == errSecMissingEntitlement {
                return "Keychain error \(status): \(message). Build and sign MenuOTP with your Personal Team."
            }
            return "Keychain error \(status): \(message)"
        }
    }

    public init(
        service: String = KeychainVaultStore.defaultService,
        account: String = "vault",
        location: Location = .dataProtection,
        label: String = "MenuOTP Vault"
    ) {
        self.service = service
        self.account = account
        self.location = location
        self.label = label
    }

    /// The store the app uses: the data protection keychain when the build is signed with the
    /// entitlement (moving a Vault left in the login keychain across on first load), otherwise the
    /// login keychain.
    public static func app() -> AppVaultStore { AppVaultStore() }

    /// Another of the app's Keychain items (e.g. the Automatic Backup password), kept in the same
    /// keychain the Vault uses in this build.
    /// `label` names it apart from the Vault item, so the two are never mistaken for duplicates.
    public static func appItem(account: String, label: String) -> KeychainVaultStore {
        KeychainVaultStore(account: account, location: dataProtectionKeychainIsAvailable() ? .dataProtection : .loginKeychain,
                           label: label)
    }

    private var baseQuery: [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrSynchronizable as String: kCFBooleanFalse!,
        ]
        if location == .dataProtection {
            query[kSecUseDataProtectionKeychain as String] = true
        }
        return query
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
            item[kSecAttrLabel as String] = label
            let addStatus = SecItemAdd(item as CFDictionary, nil)
            guard addStatus == errSecSuccess else { throw KeychainError(status: addStatus) }
        default:
            throw KeychainError(status: status)
        }
    }

    public func delete() throws {
        let status = SecItemDelete(baseQuery as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError(status: status)
        }
    }
}

/// The app's Vault store. A build signed with the `keychain-access-groups` entitlement keeps the
/// Vault in the data protection keychain, moving it out of the login keychain on first load.
/// An unsigned or ad-hoc-signed build can't reach that keychain (`errSecMissingEntitlement`), so it
/// keeps the Vault in the login keychain instead, where "this device only" isn't enforced (ADR-0001).
/// Which one is used is decided once, when the store is created.
public struct AppVaultStore: VaultStore {
    /// True when this build can't reach the data protection keychain and uses the login keychain.
    public let usesLoginKeychainFallback: Bool
    private let store: any VaultStore

    public init() {
        if KeychainVaultStore.dataProtectionKeychainIsAvailable() {
            usesLoginKeychainFallback = false
            store = MigratingVaultStore(
                current: KeychainVaultStore(location: .dataProtection),
                legacy: KeychainVaultStore(location: .loginKeychain)
            )
        } else {
            usesLoginKeychainFallback = true
            store = KeychainVaultStore(location: .loginKeychain)
        }
    }

    public func load() throws -> Data? { try store.load() }
    public func save(_ data: Data) throws { try store.save(data) }
}

extension KeychainVaultStore {
    /// Whether this build is entitled to the data protection keychain. Lookups there answer
    /// "not found" even without the entitlement; only writes fail with `errSecMissingEntitlement`.
    /// So this updates an item that never exists: an entitled build gets `errSecItemNotFound`,
    /// an unentitled one `errSecMissingEntitlement`, and nothing is ever created.
    static func dataProtectionKeychainIsAvailable() -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "\(defaultService).probe",
            kSecAttrAccount as String: "probe",
            kSecUseDataProtectionKeychain as String: true,
        ]
        let attributes: [String: Any] = [kSecValueData as String: Data()]
        return SecItemUpdate(query as CFDictionary, attributes as CFDictionary) != errSecMissingEntitlement
    }
}
