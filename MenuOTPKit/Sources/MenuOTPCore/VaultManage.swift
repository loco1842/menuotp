import Foundation

/// The parts of an Account that can be edited after it's added. The Secret and generation
/// parameters are deliberately absent: they can't change.
public struct AccountMetadata: Hashable, Sendable {
    public var displayName: String?
    public var issuer: String?
    public var label: String?
    public var link: URL?

    public init(displayName: String? = nil, issuer: String? = nil, label: String? = nil, link: URL? = nil) {
        self.displayName = displayName
        self.issuer = issuer
        self.label = label
        self.link = link
    }
}

// MARK: - Editing, deleting and reordering (ticket 04)

extension Vault {
    /// Replaces the Display Name, Issuer, Label and Link of the Account with `id`.
    /// Text is trimmed; blank text is stored as nil, so a cleared Display Name falls back to the Issuer.
    public mutating func editMetadata(of id: Account.ID, to metadata: AccountMetadata) throws {
        guard let index = accounts.firstIndex(where: { $0.id == id }) else { return }
        var updated = accounts
        updated[index].displayName = metadata.displayName.nonEmpty
        updated[index].issuer = metadata.issuer.nonEmpty
        updated[index].label = metadata.label.nonEmpty
        updated[index].link = metadata.link
        try commit(updated)
    }

    /// Removes the Account with `id`.
    public mutating func delete(_ id: Account.ID) throws {
        try commit(accounts.filter { $0.id != id })
    }

    /// Moves the Accounts at `offsets` to before `destination` (an index in the current order),
    /// matching SwiftUI's `onMove`.
    public mutating func move(fromOffsets offsets: IndexSet, toOffset destination: Int) throws {
        let moving = offsets.filter { accounts.indices.contains($0) }.map { accounts[$0] }
        let insertAt = destination - offsets.count(in: 0..<min(destination, accounts.count))
        var updated = accounts.enumerated().filter { !offsets.contains($0.offset) }.map(\.element)
        updated.insert(contentsOf: moving, at: max(0, min(insertAt, updated.count)))
        try commit(updated)
    }
}

// MARK: - Duplicates (ticket 04)

extension Vault {
    /// Accounts whose Secret is identical to at least one other Account's Secret.
    /// Same Issuer and Label with a different Secret is not a Duplicate.
    public var duplicateIDs: Set<Account.ID> {
        let counts = Dictionary(accounts.map { ($0.secret, 1) }, uniquingKeysWith: +)
        return Set(accounts.filter { counts[$0.secret, default: 0] > 1 }.map(\.id))
    }

    public func isDuplicate(_ id: Account.ID) -> Bool {
        duplicateIDs.contains(id)
    }
}
