import Foundation

public enum VaultError: Error, Equatable, Sendable {
    /// The stored blob isn't a Vault this version can read.
    case unreadable
    /// The stored blob was written by a newer format version.
    case unsupportedVersion(Int)
}

/// Every Account the app holds, in order. Every change is saved through the store straight away;
/// if saving fails, the change is not applied.
public struct Vault: Sendable {
    public private(set) var accounts: [Account]
    /// The Folders, in the order they were created (ADR-0006).
    public private(set) var folders: [Folder]
    private let store: any VaultStore

    /// Loads the Vault from `store`; an empty store gives an empty Vault.
    public init(store: any VaultStore) throws {
        self.store = store
        if let data = try store.load() {
            (accounts, folders) = try VaultFormat.decodeVault(data)
        } else {
            accounts = []
            folders = []
        }
    }

    /// Appends a new Account made from `draft`, added at `date`.
    @discardableResult
    public mutating func add(_ draft: AccountDraft, at date: Date) throws -> Account {
        try requireFolder(draft.folderID)
        let account = Account(draft: draft, addedAt: date)
        try commit(accounts + [account])
        return account
    }

    mutating func commit(_ updated: [Account]) throws {
        try commit(updated, folders: folders)
    }

    mutating func commit(_ updated: [Account], folders updatedFolders: [Folder]) throws {
        try store.save(try VaultFormat.encode(updated, folders: updatedFolders))
        accounts = updated
        folders = updatedFolders
    }
}

extension Account {
    init(draft: AccountDraft, addedAt date: Date) {
        self.init(
            issuer: draft.issuer,
            label: draft.label,
            displayName: draft.displayName,
            link: draft.link,
            secret: draft.secret,
            algorithm: draft.algorithm,
            digits: draft.digits,
            period: draft.period,
            folderID: draft.folderID,
            addedAt: date
        )
    }
}

/// The versioned JSON document the Vault is stored as.
enum VaultFormat {
    static let currentVersion = 1

    private struct Envelope: Codable {
        var version: Int
        var accounts: [Account]
        /// Absent in Vaults and Backups saved before Folders existed.
        var folders: [Folder]?
    }

    private struct VersionOnly: Decodable {
        var version: Int
    }

    static func encode(_ accounts: [Account], folders: [Folder] = []) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(Envelope(version: currentVersion, accounts: accounts, folders: folders))
    }

    static func decode(_ data: Data) throws -> [Account] {
        try decodeVault(data).accounts
    }

    /// The Accounts and Folders. An Account filed in a Folder that isn't listed loads without one.
    static func decodeVault(_ data: Data) throws -> (accounts: [Account], folders: [Folder]) {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970
        guard let header = try? decoder.decode(VersionOnly.self, from: data) else { throw VaultError.unreadable }
        guard header.version == currentVersion else { throw VaultError.unsupportedVersion(header.version) }
        guard let envelope = try? decoder.decode(Envelope.self, from: data) else { throw VaultError.unreadable }
        let folders = envelope.folders ?? []
        let known = Set(folders.map(\.id))
        let accounts = envelope.accounts.map { account in
            var account = account
            if let id = account.folderID, !known.contains(id) { account.folderID = nil }
            return account
        }
        return (accounts, folders)
    }
}
