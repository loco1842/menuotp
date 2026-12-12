import Foundation
import Testing
import MenuOTPCore

private func account(issuer: String?, label: String?, algorithm: Algorithm = .sha1, digits: Int = 6, period: Int = 30) throws -> Account {
    var vault = try Vault(store: InMemoryVaultStore())
    return try vault.add(
        AccountDraft(issuer: issuer, label: label, secret: try Secret(base32: "JBSWY3DPEHPK3PXP"),
                     algorithm: algorithm, digits: digits, period: period),
        at: Date(timeIntervalSince1970: 1_700_000_000)
    )
}

@Suite("otpauth URI for an Account")
struct OTPAuthURIExportTests {
    @Test func roundTripsThroughTheParser() throws {
        let original = try account(issuer: "GitHub", label: "alice@example.com", algorithm: .sha256, digits: 8, period: 60)

        let draft = try OTPAuthURI.parse(OTPAuthURI.string(for: original))

        #expect(draft.issuer == "GitHub")
        #expect(draft.label == "alice@example.com")
        #expect(draft.secret == original.secret)
        #expect(draft.algorithm == .sha256)
        #expect(draft.digits == 8)
        #expect(draft.period == 60)
    }

    @Test func keepsSpacesColonsAndAmpersandsInNames() throws {
        let original = try account(issuer: "Acme & Co: EU", label: "bob smith")

        let draft = try OTPAuthURI.parse(OTPAuthURI.string(for: original))

        #expect(draft.issuer == "Acme & Co: EU")
        #expect(draft.label == "bob smith")
    }

    @Test func worksWithoutAnIssuer() throws {
        let original = try account(issuer: nil, label: "alice")

        let draft = try OTPAuthURI.parse(OTPAuthURI.string(for: original))

        #expect(draft.issuer == nil)
        #expect(draft.label == "alice")
        #expect(draft.secret == original.secret)
    }
}

@Suite("Export: every Account as otpauth:// links")
struct OTPAuthURIListExportTests {
    @Test func writesOneLinkPerAccountInOrder() throws {
        let first = try account(issuer: "GitHub", label: "alice")
        let second = try account(issuer: nil, label: "bob", algorithm: .sha512, digits: 8, period: 60)

        let lines = OTPAuthURI.exportText(for: [first, second]).split(separator: "\n").map(String.init)

        #expect(lines.count == 2)
        let drafts = try lines.map { try OTPAuthURI.parse($0) }
        #expect(drafts[0].issuer == "GitHub")
        #expect(drafts[0].label == "alice")
        #expect(drafts[1].label == "bob")
        #expect(drafts[1].algorithm == .sha512)
        #expect(drafts[1].digits == 8)
        #expect(drafts[1].period == 60)
    }

    @Test func endsWithANewline() throws {
        #expect(OTPAuthURI.exportText(for: [try account(issuer: "A", label: "b")]).hasSuffix("\n"))
    }
}
