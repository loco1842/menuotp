import Foundation
import Testing
import MenuOTPCore

private let old = Data("vault saved in the old place".utf8)
private let new = Data("vault saved in the new place".utf8)

@Suite("Moving the Vault to a new store")
struct MigratingVaultStoreTests {
    @Test func movesAVaultFoundOnlyInTheOldStore() throws {
        let current = InMemoryVaultStore()
        let legacy = InMemoryVaultStore(data: old)
        let store = MigratingVaultStore(current: current, legacy: legacy)

        #expect(try store.load() == old)
        #expect(try current.load() == old)
        #expect(try legacy.load() == nil)
    }

    @Test func keepsTheOldVaultWhenCopyingItFails() throws {
        let current = InMemoryVaultStore()
        current.failNextSave = true
        let legacy = InMemoryVaultStore(data: old)
        let store = MigratingVaultStore(current: current, legacy: legacy)

        #expect(throws: (any Error).self) { try store.load() }
        #expect(try legacy.load() == old)
        #expect(try current.load() == nil)
    }

    @Test func stillLoadsWhenRemovingTheOldCopyFails() throws {
        let current = InMemoryVaultStore()
        let legacy = InMemoryVaultStore(data: old)
        legacy.failNextDelete = true
        let store = MigratingVaultStore(current: current, legacy: legacy)

        #expect(try store.load() == old)
        #expect(try current.load() == old)
    }

    @Test func prefersTheNewStoreAndRemovesALeftoverIdenticalOldCopy() throws {
        let current = InMemoryVaultStore(data: new)
        let legacy = InMemoryVaultStore(data: new)
        let store = MigratingVaultStore(current: current, legacy: legacy)

        #expect(try store.load() == new)
        #expect(try legacy.load() == nil)
    }

    @Test func keepsAnOldCopyThatDiffersFromTheNewStore() throws {
        // e.g. an unsigned build saved Accounts to the old store after the Vault had moved.
        let current = InMemoryVaultStore(data: new)
        let legacy = InMemoryVaultStore(data: old)
        let store = MigratingVaultStore(current: current, legacy: legacy)

        #expect(try store.load() == new)
        #expect(try legacy.load() == old)
    }

    @Test func loadsNothingWhenNeitherStoreHasAVault() throws {
        let store = MigratingVaultStore(current: InMemoryVaultStore(), legacy: InMemoryVaultStore())
        #expect(try store.load() == nil)
    }

    @Test func savesOnlyToTheNewStore() throws {
        let current = InMemoryVaultStore()
        let legacy = InMemoryVaultStore()
        let store = MigratingVaultStore(current: current, legacy: legacy)

        try store.save(new)

        #expect(try current.load() == new)
        #expect(try legacy.load() == nil)
    }

    @Test func aVaultMovedFromTheOldStoreKeepsItsAccounts() throws {
        let legacy = InMemoryVaultStore()
        var original = try Vault(store: legacy)
        try original.add(
            AccountDraft(issuer: "GitHub", label: "alice", secret: try Secret(base32: "JBSWY3DPEHPK3PXP")),
            at: Date(timeIntervalSince1970: 1_700_000_000)
        )

        let moved = try Vault(store: MigratingVaultStore(current: InMemoryVaultStore(), legacy: legacy))

        #expect(moved.accounts == original.accounts)
    }
}
