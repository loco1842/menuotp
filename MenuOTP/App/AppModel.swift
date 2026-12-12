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
    /// Set when this unsigned build keeps the Vault in the login keychain; a Vault saved by a signed
    /// build isn't visible here.
    let storageNotice: String?

    init(store: any VaultStore = KeychainVaultStore.app()) {
        storageNotice = (store as? AppVaultStore)?.usesLoginKeychainFallback == true
            ? "This build isn’t signed, so it uses the login keychain. Accounts saved by a signed MenuOTP build aren’t shown here."
            : nil
        do {
            let vault = try Vault(store: store)
            self.vault = vault
            accounts = vault.accounts
        } catch {
            loadError = "Couldn’t read the Vault from the Keychain: \(error)"
        }
    }

    /// Called after every saved change to the Vault (Automatic Backup listens).
    var onVaultChange: (() -> Void)?

    /// A Manage-window edit still waiting for its debounced save; saved on quit so it isn't lost.
    private var pendingEdit: (() -> Void)?

    func setPendingEdit(_ save: (() -> Void)?) { pendingEdit = save }

    /// The Account whose Code was copied last, and when; the popover tags it "Last copied" for a minute.
    private(set) var lastCopied: (id: Account.ID, at: Date)?
    static let lastCopiedTagDuration: TimeInterval = 60

    func noteCopied(_ id: Account.ID, at date: Date = .now) {
        lastCopied = (id, date)
    }

    func savePendingEdit() {
        let save = pendingEdit
        pendingEdit = nil
        save?()
    }

    struct VaultUnavailable: LocalizedError {
        var errorDescription: String? { "The Vault couldn’t be loaded, so changes can’t be saved." }
    }

    @discardableResult
    func add(_ draft: AccountDraft) throws -> Account {
        try mutateVault { try $0.add(draft, at: .now) }
    }

    // MARK: - Edit, delete, reorder, Duplicates (ticket 04)

    /// Accounts whose Secret matches another Account's Secret.
    var duplicateIDs: Set<Account.ID> { vault?.duplicateIDs ?? [] }

    func editMetadata(of id: Account.ID, to metadata: AccountMetadata) throws {
        try mutateVault { try $0.editMetadata(of: id, to: metadata) }
    }

    func delete(_ id: Account.ID) throws {
        try mutateVault { try $0.delete(id) }
    }

    func move(fromOffsets offsets: IndexSet, toOffset destination: Int) throws {
        try mutateVault { try $0.move(fromOffsets: offsets, toOffset: destination) }
    }

    // MARK: - Import (ticket 05)

    /// Appends every Account found in `inputs` and returns the import summary.
    func importAccounts(from inputs: [ImportInput]) throws -> ImportSummary {
        try mutateVault { try $0.importAccounts(from: inputs, at: .now) }
    }

    // MARK: - Backup (ticket 08)

    /// The whole Vault encrypted with `password`, made off the main actor. The password is never stored.
    func backup(password: String) async throws -> Data {
        guard let vault else { throw VaultUnavailable() }
        return try await Task.detached { try Backup.encode(vault, password: password) }.value
    }

    /// The same, synchronously on this thread (used on quit, when there's no time to hop).
    func backupNow(password: String) throws -> Data {
        guard let vault else { throw VaultUnavailable() }
        return try Backup.encode(vault, password: password)
    }

    /// Applies `change` to the Vault and publishes the result; refused while the Vault couldn't be loaded.
    @discardableResult
    private func mutateVault<Result>(_ change: (inout Vault) throws -> Result) throws -> Result {
        guard var vault else { throw VaultUnavailable() }
        let result = try change(&vault)
        self.vault = vault
        accounts = vault.accounts
        onVaultChange?()
        return result
    }
}
