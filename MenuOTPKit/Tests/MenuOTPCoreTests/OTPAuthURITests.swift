import Foundation
import Testing
import MenuOTPCore

@Suite("otpauth URI parsing")
struct OTPAuthURITests {
    @Test func takesIssuerFromParameterAndLabelFromPath() throws {
        let draft = try OTPAuthURI.parse("otpauth://totp/Example:alice@google.com?secret=JBSWY3DPEHPK3PXP&issuer=Example")
        #expect(draft.issuer == "Example")
        #expect(draft.label == "alice@google.com")
        #expect(draft.secret.bytes == Data([0x48, 0x65, 0x6c, 0x6c, 0x6f, 0x21, 0xde, 0xad, 0xbe, 0xef]))
    }

    @Test func fallsBackToTheLabelPrefixForTheIssuer() throws {
        let draft = try OTPAuthURI.parse("otpauth://totp/GitHub:octocat?secret=JBSWY3DPEHPK3PXP")
        #expect(draft.issuer == "GitHub")
        #expect(draft.label == "octocat")
    }

    @Test func fallsBackToTheLabelPrefixWhenTheIssuerParameterIsEmpty() throws {
        let draft = try OTPAuthURI.parse("otpauth://totp/GitHub:octocat?secret=JBSWY3DPEHPK3PXP&issuer=")
        #expect(draft.issuer == "GitHub")
        #expect(draft.label == "octocat")
    }

    @Test func issuerParameterWinsOverADifferentPrefix() throws {
        let draft = try OTPAuthURI.parse("otpauth://totp/Old%20Name:bob?secret=JBSWY3DPEHPK3PXP&issuer=New%20Name")
        #expect(draft.issuer == "New Name")
        #expect(draft.label == "bob")
    }

    @Test func labelWithoutPrefixHasNoIssuer() throws {
        let draft = try OTPAuthURI.parse("otpauth://totp/alice%40example.com?secret=JBSWY3DPEHPK3PXP")
        #expect(draft.issuer == nil)
        #expect(draft.label == "alice@example.com")
    }

    @Test func decodesPercentEncodedLabelsIncludingAnEncodedColon() throws {
        let draft = try OTPAuthURI.parse("otpauth://totp/Big%20Corp%3A%20john.doe%40email.com?secret=JBSWY3DPEHPK3PXP")
        #expect(draft.issuer == "Big Corp")
        #expect(draft.label == "john.doe@email.com")
    }

    @Test func acceptsAURIWithNoLabel() throws {
        let draft = try OTPAuthURI.parse("otpauth://totp/?secret=JBSWY3DPEHPK3PXP&issuer=ACME")
        #expect(draft.issuer == "ACME")
        #expect(draft.label == nil)
        #expect(try OTPAuthURI.parse("otpauth://totp?secret=JBSWY3DPEHPK3PXP").label == nil)
    }

    @Test(arguments: [
        "otpauth://totp/a?secret=jbswy3dpehpk3pxp",
        "otpauth://totp/a?secret=JBSW%20Y3DP%20EHPK%203PXP",
        "otpauth://totp/a?secret=JBSW Y3DP EHPK 3PXP",
        "otpauth://totp/a?secret=jbsw+y3dp+ehpk+3pxp",
    ])
    func acceptsLowercaseAndSpaceSeparatedSecrets(text: String) throws {
        #expect(try OTPAuthURI.parse(text).secret == Secret(base32: "JBSWY3DPEHPK3PXP"))
    }

    @Test func toleratesSurroundingWhitespaceAndAnUppercaseScheme() throws {
        let draft = try OTPAuthURI.parse("  OTPAUTH://TOTP/ACME:bob?SECRET=JBSWY3DPEHPK3PXP\n")
        #expect(draft.issuer == "ACME")
        #expect(draft.label == "bob")
    }

    @Test func leavesDisplayNameAndLinkEmpty() throws {
        let draft = try OTPAuthURI.parse("otpauth://totp/ACME:bob?secret=JBSWY3DPEHPK3PXP&issuer=ACME")
        #expect(draft.displayName == nil)
        #expect(draft.link == nil)
    }

    @Test func defaultsToSHA1SixDigitsThirtySeconds() throws {
        let draft = try OTPAuthURI.parse("otpauth://totp/alice?secret=JBSWY3DPEHPK3PXP")
        #expect(draft.algorithm == .sha1)
        #expect(draft.digits == 6)
        #expect(draft.period == 30)
    }

    @Test func readsAlgorithmDigitsAndPeriod() throws {
        let draft = try OTPAuthURI.parse(
            "otpauth://totp/ACME:bob?secret=JBSWY3DPEHPK3PXP&algorithm=SHA256&digits=8&period=60"
        )
        #expect(draft.algorithm == .sha256)
        #expect(draft.digits == 8)
        #expect(draft.period == 60)
    }

    @Test func matchesAlgorithmCaseInsensitively() throws {
        #expect(try OTPAuthURI.parse("otpauth://totp/a?secret=JBSWY3DPEHPK3PXP&algorithm=sha512").algorithm == .sha512)
    }

    @Test func rejectsHOTP() {
        #expect(throws: OTPAuthURIError.hotpUnsupported) {
            try OTPAuthURI.parse("otpauth://hotp/ACME:bob?secret=JBSWY3DPEHPK3PXP&counter=4")
        }
    }

    @Test(arguments: [
        "https://example.com/?secret=JBSWY3DPEHPK3PXP",
        "JBSWY3DPEHPK3PXP",
        "otpauth-migration://offline?data=CjEKCkhlbGxv",
        "otpauth://unknown/a?secret=JBSWY3DPEHPK3PXP",
    ])
    func rejectsStringsThatAreNotTOTPURIs(text: String) {
        #expect(throws: OTPAuthURIError.notOTPAuth) { try OTPAuthURI.parse(text) }
    }

    @Test(arguments: ["", "   \n"])
    func rejectsEmptyText(text: String) {
        #expect(throws: OTPAuthURIError.empty) { try OTPAuthURI.parse(text) }
    }

    @Test(arguments: ["otpauth://totp/ACME:bob?issuer=ACME", "otpauth://totp/ACME:bob?secret=&issuer=ACME"])
    func rejectsMissingSecret(text: String) {
        #expect(throws: OTPAuthURIError.missingSecret) { try OTPAuthURI.parse(text) }
    }

    @Test func rejectsInvalidSecretWithTheSecretsReason() {
        #expect(throws: OTPAuthURIError.invalidSecret(.invalidCharacter("1"))) {
            try OTPAuthURI.parse("otpauth://totp/ACME:bob?secret=JBSW1Y3D")
        }
    }

    @Test func everyReasonHasAMessage() {
        let reasons: [OTPAuthURIError] = [
            .empty, .notOTPAuth, .hotpUnsupported, .missingSecret, .invalidSecret(.invalidLength),
            .unsupportedAlgorithm("MD5"), .unsupportedDigits("7"), .invalidPeriod("0"),
        ]
        for reason in reasons {
            #expect(reason.errorDescription?.isEmpty == false, "\(reason)")
        }
        #expect(OTPAuthURIError.hotpUnsupported.errorDescription == "HOTP (counter-based) Accounts aren’t supported.")
    }

    @Test(arguments: [
        ("algorithm=MD5", OTPAuthURIError.unsupportedAlgorithm("MD5")),
        ("digits=7", .unsupportedDigits("7")),
        ("digits=six", .unsupportedDigits("six")),
        ("period=0", .invalidPeriod("0")),
        ("period=-30", .invalidPeriod("-30")),
        ("period=abc", .invalidPeriod("abc")),
    ])
    func rejectsUnsupportedParameters(parameter: String, expected: OTPAuthURIError) {
        #expect(throws: expected) {
            try OTPAuthURI.parse("otpauth://totp/a?secret=JBSWY3DPEHPK3PXP&\(parameter)")
        }
    }
}
