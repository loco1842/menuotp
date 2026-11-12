import Foundation
import MenuOTPAdapters
import MenuOTPCore
import Observation

/// The app's single source of truth: owns the Vault and publishes its Accounts to the UI.
@MainActor
@Observable
final class AppModel {
    private(set) var accounts: [Account] = []
    /// Set when the Vault couldn't be loaded. Writes are then refused so a stored Vault is never overwritten.
    private(set) var loadError: String?
    private var vault: Vault?

    init(store: any VaultStore = KeychainVaultStore()) {
        do {
            let vault = try Vault(store: store)
            self.vault = vault
            accounts = vault.accounts
        } catch {
            loadError = "Couldn’t read the Vault from the Keychain: \(error)"
        }
    }

    struct VaultUnavailable: LocalizedError {
        var errorDescription: String? { "The Vault couldn’t be loaded, so changes can’t be saved." }
    }

    @discardableResult
    func add(_ draft: AccountDraft) throws -> Account {
        guard var vault else { throw VaultUnavailable() }
        let account = try vault.add(draft, at: .now)
        self.vault = vault
        accounts = vault.accounts
        return account
    }
}
