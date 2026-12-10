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
