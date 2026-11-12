import Foundation
import Testing
import MenuOTPCore

private let monday = Date(timeIntervalSince1970: 1_700_000_000)
private let tuesday = Date(timeIntervalSince1970: 1_700_086_400)

private func draft(_ issuer: String, label: String = "alice@example.com", secret: String = "JBSWY3DPEHPK3PXP") throws -> AccountDraft {
    AccountDraft(issuer: issuer, label: label, secret: try Secret(base32: secret))
}

@Suite("Vault")
struct VaultTests {
    @Test func startsEmptyWhenTheStoreHasNothing() throws {
        let vault = try Vault(store: InMemoryVaultStore())
        #expect(vault.accounts.isEmpty)
    }

    @Test func addAppendsInOrderAndRecordsTheAddedDate() throws {
        var vault = try Vault(store: InMemoryVaultStore())
        try vault.add(draft("GitHub"), at: monday)
        try vault.add(draft("Amazon"), at: tuesday)

        #expect(vault.accounts.map(\.issuer) == ["GitHub", "Amazon"])
        #expect(vault.accounts.map(\.addedAt) == [monday, tuesday])
    }

    @Test func addKeepsEveryFieldOfTheDraft() throws {
        var vault = try Vault(store: InMemoryVaultStore())
        let link = URL(string: "https://github.com/login")!
        let added = try vault.add(
            AccountDraft(
                issuer: "GitHub", label: "alice", displayName: "Work", link: link,
                secret: try Secret(base32: "JBSWY3DPEHPK3PXP"),
                algorithm: .sha256, digits: 8, period: 60
            ),
            at: monday
        )
        #expect(added.issuer == "GitHub")
        #expect(added.label == "alice")
        #expect(added.displayName == "Work")
        #expect(added.link == link)
        #expect(added.secret == (try Secret(base32: "JBSWY3DPEHPK3PXP")))
        #expect(added.algorithm == .sha256)
        #expect(added.digits == 8)
        #expect(added.period == 60)
    }

    @Test func draftDefaultsToSHA1SixDigitsThirtySeconds() throws {
        let d = try draft("GitHub")
        #expect(d.algorithm == .sha1)
        #expect(d.digits == 6)
        #expect(d.period == 30)
    }

    @Test func aFreshVaultLoadedFromTheSameStoreEqualsTheOldOne() throws {
        let store = InMemoryVaultStore()
        var vault = try Vault(store: store)
        try vault.add(draft("GitHub"), at: monday)
        try vault.add(
            AccountDraft(
                issuer: nil, label: "bob", displayName: "Bank", link: URL(string: "https://bank.example"),
                secret: try Secret(base32: "GEZDGNBVGY3TQOJQ"), algorithm: .sha512, digits: 8, period: 60
            ),
            at: Date(timeIntervalSince1970: 1_700_000_123.5)
        )

        let reloaded = try Vault(store: store)
        #expect(reloaded.accounts == vault.accounts)
    }

    @Test func aFailedSaveLeavesTheVaultUnchanged() throws {
        let store = InMemoryVaultStore()
        var vault = try Vault(store: store)
        try vault.add(draft("GitHub"), at: monday)
        store.failNextSave = true

        #expect(throws: (any Error).self) { try vault.add(draft("Amazon"), at: tuesday) }
        #expect(vault.accounts.map(\.issuer) == ["GitHub"])
        #expect(try Vault(store: store).accounts.map(\.issuer) == ["GitHub"])
    }

    @Test func refusesToLoadAnUnreadableBlob() {
        let store = InMemoryVaultStore(data: Data("not a vault".utf8))
        #expect(throws: VaultError.unreadable) { try Vault(store: store) }
    }
}
