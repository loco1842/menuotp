import Foundation
import Testing
import MenuOTPCore

private let monday = Date(timeIntervalSince1970: 1_700_000_000)

private func draft(_ issuer: String, label: String = "alice@example.com", secret: String = "JBSWY3DPEHPK3PXP") throws -> AccountDraft {
    AccountDraft(issuer: issuer, label: label, secret: try Secret(base32: secret))
}

@Suite("Managing the Vault")
struct VaultManageTests {
    @Test func editingMetadataChangesOnlyDisplayNameIssuerLabelAndLink() throws {
        let store = InMemoryVaultStore()
        var vault = try Vault(store: store)
        let original = try vault.add(
            AccountDraft(issuer: "GitHub", label: "alice", secret: try Secret(base32: "JBSWY3DPEHPK3PXP"),
                         algorithm: .sha256, digits: 8, period: 60),
            at: monday
        )

        let link = URL(string: "https://github.com/login")!
        try vault.editMetadata(
            of: original.id,
            to: AccountMetadata(displayName: "Work", issuer: "GitHub Enterprise", label: "alice@corp", link: link)
        )

        for edited in [vault.accounts[0], try Vault(store: store).accounts[0]] {
            #expect(edited.id == original.id)
            #expect(edited.displayName == "Work")
            #expect(edited.issuer == "GitHub Enterprise")
            #expect(edited.label == "alice@corp")
            #expect(edited.link == link)
            #expect(edited.secret == (try Secret(base32: "JBSWY3DPEHPK3PXP")))
            #expect(edited.algorithm == .sha256)
            #expect(edited.digits == 8)
            #expect(edited.period == 60)
            #expect(edited.addedAt == monday)
        }
    }

    @Test func clearingTheDisplayNameFallsBackToTheIssuer() throws {
        let store = InMemoryVaultStore()
        var vault = try Vault(store: store)
        let added = try vault.add(
            AccountDraft(issuer: "GitHub", label: "alice", displayName: "Work", secret: try Secret(base32: "JBSWY3DPEHPK3PXP")),
            at: monday
        )

        try vault.editMetadata(of: added.id, to: AccountMetadata(displayName: "  ", issuer: "GitHub", label: "alice"))

        let reloaded = try Vault(store: store).accounts[0]
        #expect(reloaded.displayName == nil)
        #expect(reloaded.mainLine == "GitHub")
        #expect(reloaded.secondLine == "alice")
    }

    @Test func deletingRemovesTheAccountAndIsSaved() throws {
        let store = InMemoryVaultStore()
        var vault = try Vault(store: store)
        try vault.add(draft("GitHub"), at: monday)
        let amazon = try vault.add(draft("Amazon"), at: monday)
        try vault.add(draft("Slack"), at: monday)

        try vault.delete(amazon.id)

        #expect(vault.accounts.map(\.issuer) == ["GitHub", "Slack"])
        #expect(try Vault(store: store).accounts.map(\.issuer) == ["GitHub", "Slack"])
    }

    /// Offsets work like SwiftUI's `onMove`: `toOffset` is the position in the old order to insert before.
    @Test(arguments: [
        (IndexSet(integer: 3), 0, ["D", "A", "B", "C"]),
        (IndexSet(integer: 0), 4, ["B", "C", "D", "A"]),
        (IndexSet(integer: 0), 2, ["B", "A", "C", "D"]),
        (IndexSet([0, 2]), 4, ["B", "D", "A", "C"]),
    ])
    func movingReordersAndIsSaved(from: IndexSet, to: Int, expected: [String]) throws {
        let store = InMemoryVaultStore()
        var vault = try Vault(store: store)
        for issuer in ["A", "B", "C", "D"] { try vault.add(draft(issuer), at: monday) }

        try vault.move(fromOffsets: from, toOffset: to)

        #expect(vault.accounts.map(\.issuer) == expected)
        #expect(try Vault(store: store).accounts.map(\.issuer) == expected)
    }

    @Test func duplicatesAreAccountsWithAnIdenticalSecretOnly() throws {
        var vault = try Vault(store: InMemoryVaultStore())
        let github = try vault.add(draft("GitHub", label: "alice", secret: "JBSWY3DPEHPK3PXP"), at: monday)
        let sameIdentityOtherSecret = try vault.add(draft("GitHub", label: "alice", secret: "GEZDGNBVGY3TQOJQ"), at: monday)
        let sameSecretOtherSpelling = try vault.add(draft("Work", label: "bob", secret: "jbsw y3dp ehpk 3pxp"), at: monday)

        #expect(vault.isDuplicate(github.id))
        #expect(vault.isDuplicate(sameSecretOtherSpelling.id))
        #expect(!vault.isDuplicate(sameIdentityOtherSecret.id))
        #expect(vault.duplicateIDs == [github.id, sameSecretOtherSpelling.id])

        try vault.delete(sameSecretOtherSpelling.id)
        #expect(!vault.isDuplicate(github.id))
        #expect(vault.duplicateIDs.isEmpty)
    }
}
