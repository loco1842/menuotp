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
        try move(fromOffsets: offsets, toOffset: destination, among: accounts.map(\.id))
    }

    /// The same, where the offsets index `ids`: the Accounts a filtered list shows (e.g. one Folder).
    /// Those Accounts swap places among the slots they already hold, so every other Account stays put.
    public mutating func move(fromOffsets offsets: IndexSet, toOffset destination: Int, among ids: [Account.ID]) throws {
        let byID = Dictionary(accounts.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let shown = ids.filter { byID[$0] != nil }
        let moving = offsets.filter { shown.indices.contains($0) }.map { shown[$0] }
        let insertAt = destination - offsets.count(in: 0..<min(destination, shown.count))
        var reordered = shown.enumerated().filter { !offsets.contains($0.offset) }.map(\.element)
        reordered.insert(contentsOf: moving, at: max(0, min(insertAt, reordered.count)))

        let slots = Set(shown)
        var next = reordered.makeIterator()
        let updated = accounts.map { account in
            slots.contains(account.id) ? byID[next.next() ?? account.id] ?? account : account
        }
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
}
