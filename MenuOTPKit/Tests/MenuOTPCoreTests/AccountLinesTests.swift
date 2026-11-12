import Foundation
import Testing
import MenuOTPCore

private func account(displayName: String? = nil, issuer: String? = nil, label: String? = nil) -> Account {
    Account(
        issuer: issuer,
        label: label,
        displayName: displayName,
        secret: Secret(bytes: Data("12345678901234567890".utf8)),
        addedAt: Date(timeIntervalSince1970: 1_700_000_000)
    )
}

@Suite("Main line and second line")
struct AccountLinesTests {
    @Test func mainLinePrefersDisplayNameThenIssuerThenLabel() {
        #expect(account(displayName: "Work GitHub", issuer: "GitHub", label: "alice").mainLine == "Work GitHub")
        #expect(account(issuer: "GitHub", label: "alice").mainLine == "GitHub")
        #expect(account(label: "alice").mainLine == "alice")
    }

    @Test func emptyDisplayNameFallsBackToIssuer() {
        #expect(account(displayName: "", issuer: "GitHub", label: "alice").mainLine == "GitHub")
        #expect(account(displayName: "  ", issuer: "GitHub", label: "alice").mainLine == "GitHub")
    }

    @Test func secondLineIsTheLabelWhenItDiffersFromTheMainLine() {
        #expect(account(issuer: "GitHub", label: "alice").secondLine == "alice")
        #expect(account(label: "alice").secondLine == nil)
        #expect(account(displayName: "alice", label: "alice").secondLine == nil)
        #expect(account(issuer: "GitHub").secondLine == nil)
    }
}
