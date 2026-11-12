import Foundation
import Testing
import MenuOTPCore

private let monday = Date(timeIntervalSince1970: 1_700_000_000)

private func vault(_ drafts: [AccountDraft]) throws -> Vault {
    var vault = try Vault(store: InMemoryVaultStore())
    for draft in drafts { try vault.add(draft, at: monday) }
    return vault
}

private func draft(issuer: String? = nil, label: String? = nil, displayName: String? = nil) throws -> AccountDraft {
    AccountDraft(issuer: issuer, label: label, displayName: displayName, secret: try Secret(base32: "JBSWY3DPEHPK3PXP"))
}

@Suite("Vault filtering")
struct VaultFilterTests {
    @Test func anEmptyQueryMatchesEveryAccountInVaultOrder() throws {
        let vault = try vault([try draft(issuer: "GitHub"), try draft(issuer: "Amazon")])
        #expect(vault.accounts(matching: "").map(\.issuer) == ["GitHub", "Amazon"])
        #expect(vault.accounts(matching: "   ").map(\.issuer) == ["GitHub", "Amazon"])
    }

    @Test func matchesIssuerIgnoringCase() throws {
        let vault = try vault([try draft(issuer: "GitHub"), try draft(issuer: "Amazon")])
        #expect(vault.accounts(matching: "GITH").map(\.issuer) == ["GitHub"])
    }

    @Test func matchesLabelAndDisplayName() throws {
        let vault = try vault([
            try draft(issuer: "GitHub", label: "alice@example.com"),
            try draft(issuer: "Bank", displayName: "Savings"),
            try draft(issuer: "Amazon", label: "bob"),
        ])
        #expect(vault.accounts(matching: "ALICE").map(\.issuer) == ["GitHub"])
        #expect(vault.accounts(matching: "saving").map(\.issuer) == ["Bank"])
    }

    @Test func keepsVaultOrderAcrossFields() throws {
        let vault = try vault([
            try draft(issuer: "Zeta", label: "work"),
            try draft(issuer: "Alpha", displayName: "Work laptop"),
            try draft(issuer: "Homework"),
            try draft(issuer: "Other"),
        ])
        #expect(vault.accounts(matching: "work").map(\.issuer) == ["Zeta", "Alpha", "Homework"])
    }

    @Test func ignoresSurroundingWhitespaceInTheQuery() throws {
        let vault = try vault([try draft(issuer: "GitHub"), try draft(issuer: "Amazon")])
        #expect(vault.accounts(matching: "  amaz ").map(\.issuer) == ["Amazon"])
    }

    @Test func noMatchGivesNothing() throws {
        let vault = try vault([try draft(issuer: "GitHub", label: "alice")])
        #expect(vault.accounts(matching: "zzz").isEmpty)
    }
}

@Suite("Moving the selection")
struct SelectionMoveTests {
    private let ids = (0..<3).map { _ in UUID() }

    @Test func movesDownAndUpByOne() {
        #expect(ids.selection(movingFrom: ids[0], by: 1) == ids[1])
        #expect(ids.selection(movingFrom: ids[2], by: -1) == ids[1])
    }

    @Test func stopsAtTheEnds() {
        #expect(ids.selection(movingFrom: ids[2], by: 1) == ids[2])
        #expect(ids.selection(movingFrom: ids[0], by: -1) == ids[0])
    }

    @Test func startsAtTheFirstWhenNothingVisibleIsSelected() {
        #expect(ids.selection(movingFrom: nil, by: 1) == ids[0])
        #expect(ids.selection(movingFrom: UUID(), by: -1) == ids[0])
    }

    @Test func anEmptyListHasNoSelection() {
        #expect([UUID]().selection(movingFrom: nil, by: 1) == nil)
    }
}
