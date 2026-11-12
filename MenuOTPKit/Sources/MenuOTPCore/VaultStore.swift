import Foundation

/// Persists the Vault as one opaque blob (ADR-0001). The core owns the format; the store only keeps bytes.
public protocol VaultStore: Sendable {
    /// The last saved blob, or nil if nothing has been saved yet.
    func load() throws -> Data?
    func save(_ data: Data) throws
}

/// A VaultStore that keeps the blob in memory, for tests and previews.
public final class InMemoryVaultStore: VaultStore, @unchecked Sendable {
    private let lock = NSLock()
    private var data: Data?
    private var _failNextSave = false

    public struct SaveFailed: Error {}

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
