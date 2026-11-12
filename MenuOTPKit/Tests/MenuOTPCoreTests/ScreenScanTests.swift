import Foundation
import Testing
import MenuOTPCore

private let gitHubURI = "otpauth://totp/GitHub:alice@example.com?secret=JBSWY3DPEHPK3PXP&issuer=GitHub"

@Suite("Scan from screen")
struct ScreenScanTests {
    @Test func anOTPAuthQRBecomesTheDraftForTheReviewForm() throws {
        let draft = try ScreenScan.draft(fromPayloads: [gitHubURI]).get()

        #expect(draft.issuer == "GitHub")
        #expect(draft.label == "alice@example.com")
        #expect(draft.secret == (try Secret(base32: "JBSWY3DPEHPK3PXP")))
    }

    @Test func aRegionWithoutAQRCodeSaysSo() {
        #expect(ScreenScan.draft(fromPayloads: []) == .failure(.noQRCode))
    }

    @Test func aQRCodeThatIsntAnOTPAuthLinkSaysSo() {
        #expect(ScreenScan.draft(fromPayloads: ["https://example.com/menu"]) == .failure(.unsupportedPayload))
    }

    @Test func anOTPAuthLinkThatCantBecomeAnAccountSaysWhy() {
        let hotp = "otpauth://hotp/GitHub:alice?secret=JBSWY3DPEHPK3PXP&counter=0"

        #expect(ScreenScan.draft(fromPayloads: [hotp]) == .failure(.invalidURI(.hotpUnsupported)))
    }

    @Test func whenTheRegionHoldsSeveralQRCodesTheFirstUsableOTPAuthLinkWins() throws {
        let amazonURI = "otpauth://totp/Amazon:bob?secret=GEZDGNBVGY3TQOJQ&issuer=Amazon"
        let payloads = ["https://example.com/menu", "otpauth://hotp/X?secret=JBSWY3DPEHPK3PXP", gitHubURI, amazonURI]

        let draft = try ScreenScan.draft(fromPayloads: payloads).get()

        #expect(draft.issuer == "GitHub")
    }

    @Test func anUnusableOTPAuthLinkIsReportedOverAnUnrelatedQRCode() {
        let payloads = ["https://example.com/menu", "otpauth://totp/GitHub:alice?issuer=GitHub"]

        #expect(ScreenScan.draft(fromPayloads: payloads) == .failure(.invalidURI(.missingSecret)))
    }
}
