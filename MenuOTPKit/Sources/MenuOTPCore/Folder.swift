import Foundation

/// A named group of Accounts inside the Vault, e.g. Work, Personal or Testing (ADR-0006).
/// An Account is in at most one Folder; one without a Folder shows only under All.
public struct Folder: Identifiable, Hashable, Sendable, Codable {
    public let id: UUID
    public var name: String

    public init(id: UUID = UUID(), name: String) {
        self.id = id
        self.name = name
    }
}

/// Why a Folder change was refused.
public enum FolderError: Error, Equatable, Sendable, LocalizedError {
    case emptyName
    /// Another Folder already has this name (compared ignoring case).
    case duplicateName(String)
    /// The Folder doesn't exist (any more).
    case notFound

    public var errorDescription: String? {
        switch self {
        case .emptyName: "Enter a name for the Folder."
        case .duplicateName(let name): "There’s already a Folder called “\(name)”."
        case .notFound: "That Folder no longer exists."
        }
    }
}

/// Which Accounts a list shows: every Account, the Accounts in one Folder, or those in none.
public enum FolderSelection: Hashable, Sendable {
    case all
    case folder(Folder.ID)
    /// Accounts that aren't in any Folder.
    case unfiled

    /// The Folder new Accounts go into while this is shown: the Folder itself, else none.
    public var folderID: Folder.ID? {
        if case .folder(let id) = self { return id }
        return nil
    }
}

extension Array where Element == Account {
    /// The Accounts `selection` lets through, in Vault order.
    public func `in`(_ selection: FolderSelection) -> [Account] {
        switch selection {
        case .all: self
        case .folder(let id): filter { $0.folderID == id }
        case .unfiled: filter { $0.folderID == nil }
        }
    }
}

extension Vault {
    /// Adds an empty Folder at the end. The name is trimmed and must be unique, ignoring case.
    @discardableResult
    public mutating func addFolder(named name: String) throws -> Folder {
        let folder = Folder(name: try validFolderName(name, excluding: nil))
        try commit(accounts, folders: folders + [folder])
        return folder
    }

    public mutating func renameFolder(_ id: Folder.ID, to name: String) throws {
        guard let index = folders.firstIndex(where: { $0.id == id }) else { throw FolderError.notFound }
        var updated = folders
        updated[index].name = try validFolderName(name, excluding: id)
        try commit(accounts, folders: updated)
    }

    /// Removes the Folder. Its Accounts are kept, without a Folder.
    public mutating func deleteFolder(_ id: Folder.ID) throws {
        let updatedAccounts = accounts.map { account in
            var account = account
            if account.folderID == id { account.folderID = nil }
            return account
        }
        try commit(updatedAccounts, folders: folders.filter { $0.id != id })
    }

    /// Puts the Account with `id` into `folder`, or takes it out of any Folder when nil.
    public mutating func setFolder(of id: Account.ID, to folder: Folder.ID?) throws {
        try requireFolder(folder)
        guard let index = accounts.firstIndex(where: { $0.id == id }) else { return }
        var updated = accounts
        updated[index].folderID = folder
        try commit(updated, folders: folders)
    }

    func requireFolder(_ id: Folder.ID?) throws {
        guard let id else { return }
        guard folders.contains(where: { $0.id == id }) else { throw FolderError.notFound }
    }

    private func validFolderName(_ name: String, excluding id: Folder.ID?) throws -> String {
        guard let trimmed = name.nonEmpty else { throw FolderError.emptyName }
        if folders.contains(where: { $0.id != id && $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            throw FolderError.duplicateName(trimmed)
        }
        return trimmed
    }

    /// `existing` plus a Backup's Folders, each matched to an existing Folder by name (ignoring case)
    /// or added after them, and a map from each Backup Folder's ID to the Folder its Accounts go into.
    static func merging(_ incoming: [Folder], into existing: [Folder]) -> (folders: [Folder], mapping: [Folder.ID: Folder.ID]) {
        var merged = existing
        var mapping: [Folder.ID: Folder.ID] = [:]
        for folder in incoming {
            guard let name = folder.name.nonEmpty else { continue }
            if let existing = merged.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
                mapping[folder.id] = existing.id
            } else {
                let added = Folder(name: name)
                merged.append(added)
                mapping[folder.id] = added.id
            }
        }
        return (merged, mapping)
    }
}
