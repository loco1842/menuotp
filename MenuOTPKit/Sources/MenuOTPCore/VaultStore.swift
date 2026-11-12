import Foundation

/// Persists the Vault as one opaque blob (ADR-0001). The core owns the format; the store only keeps bytes.
public protocol VaultStore: Sendable {
    /// The last saved blob, or nil if nothing has been saved yet.
    func load() throws -> Data?
    func save(_ data: Data) throws
}

/// A VaultStore whose blob can also be removed: the old location the Vault is moved out of.
public protocol RemovableVaultStore: VaultStore {
    /// Removes the saved blob; does nothing if there is none.
    func delete() throws
}

/// Moves the Vault from an old store to a new one the first time it's loaded, then uses only the new
/// store. The old copy is removed only after the new store has it, so a failed move loses nothing.
public struct MigratingVaultStore<Current: VaultStore, Legacy: RemovableVaultStore>: VaultStore {
    public let current: Current
    public let legacy: Legacy

    public init(current: Current, legacy: Legacy) {
        self.current = current
        self.legacy = legacy
    }

    public func load() throws -> Data? {
        if let data = try current.load() {
            // An identical leftover (an earlier removal failed) is safe to remove. A different one may
            // hold Accounts saved elsewhere after the move (e.g. by an unsigned build), so keep it.
            if (try? legacy.load()) == data { try? legacy.delete() }
            return data
        }
        guard let data = try legacy.load() else { return nil }
        try current.save(data)
        // If removal fails the old copy is retried on the next load; the Vault itself is safe.
        try? legacy.delete()
        return data
    }

    public func save(_ data: Data) throws {
        try current.save(data)
    }
}

/// A VaultStore that keeps the blob in memory, for tests and previews.
public final class InMemoryVaultStore: RemovableVaultStore, @unchecked Sendable {
    private let lock = NSLock()
    private var data: Data?
    private var _failNextSave = false
    private var _failNextDelete = false

    public struct SaveFailed: Error {}
    public struct DeleteFailed: Error {}

    /// When set, the next `delete` throws and keeps the blob.
    public var failNextDelete: Bool {
        get { lock.withLock { _failNextDelete } }
        set { lock.withLock { _failNextDelete = newValue } }
    }

    public func delete() throws {
        try lock.withLock {
            if _failNextDelete {
                _failNextDelete = false
                throw DeleteFailed()
            }
            data = nil
        }
    }

    public init(data: Data? = nil) {
        self.data = data
    }

    /// When set, the next `save` throws and keeps the previous blob.
    public var failNextSave: Bool {
        get { lock.withLock { _failNextSave } }
        set { lock.withLock { _failNextSave = newValue } }
    }

    public func load() throws -> Data? {
        lock.withLock { data }
    }

    public func save(_ data: Data) throws {
        try lock.withLock {
            if _failNextSave {
                _failNextSave = false
                throw SaveFailed()
            }
            self.data = data
        }
    }
}
