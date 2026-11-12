import Foundation
import Testing
import MenuOTPCore

private let monday = Date(timeIntervalSince1970: 1_700_000_000)
private let tuesday = Date(timeIntervalSince1970: 1_700_086_400)

private let gitHubURI = "otpauth://totp/GitHub:alice@example.com?secret=JBSWY3DPEHPK3PXP&issuer=GitHub"
private let amazonURI = "otpauth://totp/Amazon:bob?secret=GEZDGNBVGY3TQOJQ&issuer=Amazon&digits=8"

@Suite("Import")
struct ImportTests {
    @Test func importAppendsAfterExistingAccountsAndCountsTheAdded() throws {
        let store = InMemoryVaultStore()
        var vault = try Vault(store: store)
        try vault.add(AccountDraft(issuer: "Existing", secret: try Secret(base32: "MFRGGZDFMZTWQ2LK")), at: monday)

        let summary = try vault.importAccounts(from: [
            ImportInput(source: "a.png", payload: gitHubURI),
            ImportInput(source: "b.png", payload: amazonURI),
        ], at: tuesday)

        #expect(summary.added.count == 2)
        #expect(summary.skipped.isEmpty)
        #expect(summary.duplicateCount == 0)
        for accounts in [vault.accounts, try Vault(store: store).accounts] {
            #expect(accounts.map(\.issuer) == ["Existing", "GitHub", "Amazon"])
            #expect(accounts.map(\.label) == [nil, "alice@example.com", "bob"])
            #expect(accounts[2].digits == 8)
            #expect(accounts.map(\.addedAt) == [monday, tuesday, tuesday])
        }
    }

    @Test func importingTheSamePayloadTwiceYieldsTwoAccountsBothDuplicates() throws {
        var vault = try Vault(store: InMemoryVaultStore())

        let first = try vault.importAccounts(from: [ImportInput(source: "a.png", payload: gitHubURI)], at: monday)
        let second = try vault.importAccounts(from: [ImportInput(source: "a.png", payload: gitHubURI)], at: tuesday)

        #expect(first.duplicateCount == 0)
        #expect(second.added.count == 1)
        #expect(second.duplicateCount == 1)
        #expect(vault.accounts.count == 2)
        #expect(vault.duplicateIDs == Set(vault.accounts.map(\.id)))
    }

    @Test func theSamePayloadTwiceInOneImportCountsBothAsDuplicates() throws {
        var vault = try Vault(store: InMemoryVaultStore())

        let summary = try vault.importAccounts(from: [
            ImportInput(source: "a.png", payload: gitHubURI),
            ImportInput(source: "b.png", payload: gitHubURI),
            ImportInput(source: "c.png", payload: amazonURI),
        ], at: monday)

        #expect(summary.added.count == 3)
        #expect(summary.duplicateCount == 2)
    }

    @Test func importNeverReplacesOrChangesExistingAccounts() throws {
        var vault = try Vault(store: InMemoryVaultStore())
        let existing = try vault.add(
            AccountDraft(issuer: "GitHub", label: "alice@example.com", displayName: "Work",
                         secret: try Secret(base32: "JBSWY3DPEHPK3PXP")),
            at: monday
        )

        try vault.importAccounts(from: [ImportInput(source: "a.png", payload: gitHubURI)], at: tuesday)

        #expect(vault.accounts.count == 2)
        #expect(vault.accounts[0] == existing)
        #expect(vault.accounts[1].id != existing.id)
        #expect(vault.accounts[1].displayName == nil)
    }

    @Test func theSummaryListsSkippedEntriesWithReasonsInInputOrder() throws {
        var vault = try Vault(store: InMemoryVaultStore())

        let summary = try vault.importAccounts(from: [
            ImportInput(source: "broken.png", failure: .unreadableImage),
            ImportInput(source: "cat.png", failure: .noQRCode),
            ImportInput(source: "site.png", payload: "https://example.com"),
            ImportInput(source: "counter.png", payload: "otpauth://hotp/Bank:bob?secret=JBSWY3DPEHPK3PXP&counter=1"),
            ImportInput(source: "typo.png", payload: "otpauth://totp/X:y?secret=not-base32!"),
            ImportInput(source: "ok.png", payload: gitHubURI),
        ], at: monday)

        #expect(summary.added.map(\.issuer) == ["GitHub"])
        #expect(summary.skipped.map(\.source) == ["broken.png", "cat.png", "site.png", "counter.png", "typo.png"])
        #expect(summary.skipped[0].reason == .unreadableImage)
        #expect(summary.skipped[1].reason == .noQRCode)
        #expect(summary.skipped[2].reason == .unsupportedPayload)
        #expect(summary.skipped[3].reason == .invalidURI(.hotpUnsupported))
        guard case .invalidURI(.invalidSecret) = summary.skipped[4].reason else {
            Issue.record("expected an invalid Secret, got \(summary.skipped[4].reason)")
            return
        }
        #expect(summary.skipped.allSatisfy { $0.reason.errorDescription?.isEmpty == false })
    }

    @Test func anImportThatAddsNothingLeavesTheVaultUnchanged() throws {
        let store = InMemoryVaultStore()
        var vault = try Vault(store: store)
        try vault.add(AccountDraft(issuer: "Existing", secret: try Secret(base32: "MFRGGZDFMZTWQ2LK")), at: monday)

        let summary = try vault.importAccounts(from: [ImportInput(source: "cat.png", failure: .noQRCode)], at: tuesday)

        #expect(summary.added.isEmpty)
        #expect(summary.duplicateCount == 0)
        #expect(try Vault(store: store).accounts.map(\.issuer) == ["Existing"])
    }
}
