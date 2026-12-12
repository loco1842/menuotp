import Foundation
import Testing
import MenuOTPCore

@Suite("Quick Code: a Code from a pasted Secret, nothing saved")
struct QuickCodeTests {
    private let at = Date(timeIntervalSince1970: 59)

    @Test func readsABase32SecretWithSpacesAndLowercase() throws {
        // RFC 6238 SHA-1 seed "12345678901234567890" in Base32.
        let account = try QuickCode.account(from: "gezd gnbv gy3t qojq gezd gnbv gy3t qojq", digits: 8)
        #expect(account.code(at: at).value == "94287082")
    }

    @Test func usesTheChosenParametersForABareSecret() throws {
        let account = try QuickCode.account(from: "JBSWY3DPEHPK3PXP", algorithm: .sha256, digits: 8, period: 60)
        #expect(account.algorithm == .sha256)
        #expect(account.digits == 8)
        #expect(account.period == 60)
    }

    @Test func readsAnOTPAuthLinkWithItsOwnParameters() throws {
        let account = try QuickCode.account(
            from: " otpauth://totp/ACME:bob?secret=GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ&digits=8&issuer=ACME\n",
            digits: 6
        )
        #expect(account.issuer == "ACME")
        #expect(account.digits == 8)
        #expect(account.code(at: at).value == "94287082")
    }

    @Test func explainsWhatIsWrong() {
        #expect(throws: SecretError.invalidCharacter("1")) { try QuickCode.account(from: "ABC1") }
        #expect(throws: SecretError.empty) { try QuickCode.account(from: "   ") }
        #expect(throws: OTPAuthURIError.missingSecret) { try QuickCode.account(from: "otpauth://totp/x") }
    }
}
