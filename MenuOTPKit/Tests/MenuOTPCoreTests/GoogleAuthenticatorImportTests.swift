import Foundation
import Testing
import MenuOTPCore

private let monday = Date(timeIntervalSince1970: 1_700_000_000)
private let at59 = Date(timeIntervalSince1970: 59)

// Published fixtures (see the ticket's research notes for their sources).

/// dim13/otpauth README: algorithm and digits UNSPECIFIED; the README gives the equivalent URI below.
private let dim13Export = "otpauth-migration://offline?data=CjEKCkhlbGxvId6tvu8SGEV4YW1wbGU6YWxpY2VAZ29vZ2xlLmNvbRoHRXhhbXBsZTAC"
private let dim13URI = "otpauth://totp/Example:alice@google.com?issuer=Example&secret=JBSWY3DPEHPK3PXP"

/// Proton Pass `it_can_import`: MYISSUER / MYLABEL, SHA-256, 8 digits, plus a `unique_id` field (8).
private let protonExport = "otpauth-migration://offline?data=CjUKBWYkQUSTEgdNWUxBQkVMGghNWUlTU1VFUiACKAIwAkITNjE5NGJjMTczNzcyNzc5ODc5MxACGAEgAA%3D%3D"

/// Proton Pass `can_import_skipping_hotp`: five TOTP entries (SHA-1 and SHA-256) and two HOTP entries.
private let protonMixedExport = "otpauth-migration://offline?data=CisKD23SMN0jCOSRhDdt0huEQRISY29kZSAxIGdvb2dsZSBhdXRoIAEoATACCikKCkhlbGxvId6tvu8SDEdvb2dsZTQgY29kZRoHVGVzdEFwcCACKAEwAgotCgpIZWxsbyHerb7vEhB1c2VyQGV4YW1wbGUuY29tGgdUZXN0QXBwIAIoATACCi0KCkhlbGxvId6tvu8SEHVzZXJAZXhhbXBsZS5jb20aB1Rlc3RBcHAgAigBMAIKLQoKSGVsbG8h3q2%2B7xIQdXNlckBleGFtcGxlLmNvbRoHVGVzdEFwcCABKAEwAgojCg8JUlSVJWySNI0hGEbRpGkSCGhvdHBpdGVtIAEoATABOAEKLgoZfJQ0DaM4zlOOg0jScbbhGEoS3Cm4giOkRRIJaG90cGl0ZW0yIAEoATABOAEQAhgBIAA%3D"

// scito/extract_otp_secrets `example_export.txt`: each export's comment there gives its original URI.
// They carry a negative batch_id, a 10-byte varint.
private let scitoExport = "otpauth-migration://offline?data=CjUKEPqlBekzoNEukL7qlsjBCDYSDnBpQHJhc3BiZXJyeXBpGgtyYXNwYmVycnlwaSABKAEwAhABGAEgACjr4JKK%2B%2F%2F%2F%2F%2F8B"
private let scitoURI = "otpauth://totp/pi@raspberrypi?secret=7KSQL2JTUDIS5EF65KLMRQIIGY&issuer=raspberrypi"
/// `otpauth://hotp/hotp%20demo?secret=7KSQL2JTUDIS5EF65KLMRQIIGY&counter=4`
private let scitoHOTPExport = "otpauth-migration://offline?data=CiUKEPqlBekzoNEukL7qlsjBCDYSCWhvdHAgZGVtbyABKAEwATgEEAEYASAAKNuv15j6%2F%2F%2F%2F%2FwE%3D"
/// Name "encoding: ¿äÄéÉ? (demo)", no issuer field.
private let scitoEncodingExport = "otpauth-migration://offline?data=CjYKEPqlBekzoNEukL7qlsjBCDYSHGVuY29kaW5nOiDCv8Okw4TDqcOJPyAoZGVtbykgASgBMAIQARgBIAAorfCurv%2F%2F%2F%2F%2F%2FAQ%3D%3D"

/// scito `tests/data/test_plus_problem_export.txt`, verbatim: raw `+`, `/` and `=` that a form decoder
/// would turn into spaces.
private let scitoPlusExport = "otpauth-migration://offline?data=ClEKFAciUeGF4aS6IDCvMv99ySZ1ekKsEiVTZXJlbml0eUxhYnM6dGVzdDFAc2VyZW5pdHlsYWJzLmNvLnVrGgxTZXJlbml0eUxhYnMgASgBMAIKUQoUkIY8/fbrHZWTb4CBln18lvqt0HcSJVNlcmVuaXR5TGFiczp0ZXN0MkBzZXJlbml0eWxhYnMuY28udWsaDFNlcmVuaXR5TGFicyABKAEwAgpRChScf+1/Ua4d4gCY0W/7fj9VBkM9PBIlU2VyZW5pdHlMYWJzOnRlc3QzQHNlcmVuaXR5bGFicy5jby51axoMU2VyZW5pdHlMYWJzIAEoATACClEKFG6Qu0ryTSFA/l5rmvTIXtNeb5LtEiVTZXJlbml0eUxhYnM6dGVzdDRAc2VyZW5pdHlsYWJzLmNvLnVrGgxTZXJlbml0eUxhYnMgASgBMAIQARgBIAAogtTa1vz/////AQ=="

/// The Code `uri` produces at `date`, parsed independently of the migration reader.
private func code(ofURI uri: String, at date: Date) throws -> String {
    var vault = try Vault(store: InMemoryVaultStore())
    return try vault.add(OTPAuthURI.parse(uri), at: monday).code(at: date).value
}

@Suite("Google Authenticator import")
struct GoogleAuthenticatorImportTests {
    @Test func anExportWithUnspecifiedAlgorithmAndDigitsImportsAsSHA1SixDigitsThirtySeconds() throws {
        var vault = try Vault(store: InMemoryVaultStore())

        let summary = try vault.importAccounts(from: [ImportInput(source: "ga.png", payload: dim13Export)], at: monday)

        #expect(summary.skipped.isEmpty)
        let account = try #require(summary.added.first)
        #expect(summary.added.count == 1)
        #expect(account.issuer == "Example")
        #expect(account.label == "alice@google.com")
        #expect(account.secret.base32 == "JBSWY3DPEHPK3PXP")
        #expect(account.algorithm == .sha1)
        #expect(account.digits == 6)
        #expect(account.period == 30)
        #expect(account.code(at: at59).value == (try code(ofURI: dim13URI, at: at59)))
        #expect(vault.accounts == summary.added)
    }

    @Test func anEightDigitSHA256EntryKeepsItsParametersAndProducesTheRightCodes() throws {
        var vault = try Vault(store: InMemoryVaultStore())

        let summary = try vault.importAccounts(from: [ImportInput(source: "ga.png", payload: protonExport)], at: monday)

        #expect(summary.skipped.isEmpty)
        let account = try #require(summary.added.first)
        #expect(summary.added.count == 1)
        #expect(account.issuer == "MYISSUER")
        #expect(account.label == "MYLABEL")
        #expect(account.secret.base32 == "MYSECRET")
        #expect(account.algorithm == .sha256)
        #expect(account.digits == 8)
        #expect(account.period == 30)
        let uri = "otpauth://totp/MYISSUER:MYLABEL?secret=MYSECRET&algorithm=SHA256&digits=8"
        #expect(account.code(at: at59).value == (try code(ofURI: uri, at: at59)))
        #expect(account.code(at: at59).value == "77909736")
    }

    @Test func aMixedExportImportsEveryTOTPEntryAndReportsHOTPEntriesByName() throws {
        var vault = try Vault(store: InMemoryVaultStore())

        let summary = try vault.importAccounts(from: [ImportInput(source: "ga.png", payload: protonMixedExport)], at: monday)

        #expect(summary.added.map(\.issuer) == [nil, "TestApp", "TestApp", "TestApp", "TestApp"])
        #expect(summary.added.map(\.label) == [
            "code 1 google auth", "Google4 code", "user@example.com", "user@example.com", "user@example.com",
        ])
        #expect(summary.added.map(\.algorithm) == [.sha1, .sha256, .sha256, .sha256, .sha1])
        #expect(summary.added.allSatisfy { $0.digits == 6 && $0.period == 30 })
        #expect(summary.added[0].secret.base32 == "NXJDBXJDBDSJDBBXNXJBXBCB")
        #expect(summary.added[1].code(at: at59).value == "344551")
        #expect(summary.added[4].code(at: at59).value == "996554")
        // Entries 2–5 share a Secret.
        #expect(summary.duplicateCount == 4)

        #expect(summary.skipped == [
            ImportSkippedEntry(source: "ga.png", entry: "hotpitem", reason: .hotpAccount),
            ImportSkippedEntry(source: "ga.png", entry: "hotpitem2", reason: .hotpAccount),
        ])
        #expect(vault.accounts == summary.added)
    }

    @Test func percentEncodedDataAndATenByteBatchIDAreRead() throws {
        var vault = try Vault(store: InMemoryVaultStore())

        let summary = try vault.importAccounts(from: [
            ImportInput(source: "pi.png", payload: scitoExport),
            ImportInput(source: "hotp.png", payload: scitoHOTPExport),
            ImportInput(source: "encoding.png", payload: scitoEncodingExport),
        ], at: monday)

        #expect(summary.added.map(\.issuer) == ["raspberrypi", "encoding"])
        #expect(summary.added.map(\.label) == ["pi@raspberrypi", "¿äÄéÉ? (demo)"])
        for account in summary.added {
            #expect(account.secret.base32 == "7KSQL2JTUDIS5EF65KLMRQIIGY")
            #expect(account.code(at: at59).value == (try code(ofURI: scitoURI, at: at59)))
        }
        #expect(summary.skipped == [ImportSkippedEntry(source: "hotp.png", entry: "hotp demo", reason: .hotpAccount)])
    }

    @Test func aRawPlusInTheDataIsNotReadAsASpace() throws {
        var vault = try Vault(store: InMemoryVaultStore())

        let summary = try vault.importAccounts(from: [ImportInput(source: "ga.png", payload: scitoPlusExport)], at: monday)

        #expect(summary.skipped.isEmpty)
        #expect(summary.added.map(\.issuer) == Array(repeating: "SerenityLabs", count: 4))
        #expect(summary.added.map(\.label) == (1...4).map { "test\($0)@serenitylabs.co.uk" })
        #expect(summary.added.map(\.secret.base32) == [
            "A4RFDYMF4GSLUIBQV4ZP67OJEZ2XUQVM",
            "SCDDZ7PW5MOZLE3PQCAZM7L4S35K3UDX",
            "TR76272RVYO6EAEY2FX7W7R7KUDEGPJ4",
            "N2ILWSXSJUQUB7S6NONPJSC62NPG7EXN",
        ])
    }

    @Test func urlSafeBase64WithoutPaddingIsAccepted() throws {
        let data = String(scitoPlusExport.split(separator: "=", maxSplits: 1)[1])
        let urlSafe = data.replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
        #expect(urlSafe.contains("-") && urlSafe.contains("_"))
        var vault = try Vault(store: InMemoryVaultStore())

        let summary = try vault.importAccounts(from: [
            ImportInput(source: "ga.png", payload: "otpauth-migration://offline?data=\(urlSafe)"),
        ], at: monday)

        #expect(summary.skipped.isEmpty)
        #expect(summary.added.count == 4)
        #expect(summary.added.first?.secret.base32 == "A4RFDYMF4GSLUIBQV4ZP67OJEZ2XUQVM")
    }

    @Test func entriesOfUnspecifiedOrUnknownTypeAreReportedByIssuerAndLabel() throws {
        let secret: [UInt8] = [0x0A, 0x0A, 0x48, 0x65, 0x6C, 0x6C, 0x6F, 0x21, 0xDE, 0xAD, 0xBE, 0xEF]
        // OtpParameters { secret, name: "Acme:carol", type: 0 (UNSPECIFIED) }
        let unspecified = secret + [0x12, 0x0A] + Array("Acme:carol".utf8) + [0x30, 0x00]
        // OtpParameters { secret, name: "dave", issuer: "Acme", type: 3 (not in the schema) }
        let unknown = secret + [0x12, 0x04] + Array("dave".utf8) + [0x1A, 0x04] + Array("Acme".utf8) + [0x30, 0x03]
        let payload = [0x0A, UInt8(unspecified.count)] + unspecified + [0x0A, UInt8(unknown.count)] + unknown
        var vault = try Vault(store: InMemoryVaultStore())

        let summary = try vault.importAccounts(from: [ImportInput(source: "ga.png", payload: migrationURI(payload))], at: monday)

        #expect(summary.added.isEmpty)
        #expect(summary.skipped == [
            ImportSkippedEntry(source: "ga.png", entry: "Acme (carol)", reason: .unknownOTPType),
            ImportSkippedEntry(source: "ga.png", entry: "Acme (dave)", reason: .unknownOTPType),
        ])
    }

    @Test func aMultiPartExportImportsInOneImport() throws {
        let store = InMemoryVaultStore()
        var vault = try Vault(store: store)

        let summary = try vault.importAccounts(from: [
            ImportInput(source: "part 1.png", payload: protonExport),
            ImportInput(source: "part 2.png", payload: protonMixedExport),
        ], at: monday)

        #expect(summary.added.count == 6)
        #expect(summary.added.first?.issuer == "MYISSUER")
        #expect(summary.skipped.map(\.source) == ["part 2.png", "part 2.png"])
        #expect(try Vault(store: store).accounts.count == 6)
    }

    @Test func aMalformedExportIsSkippedWithoutAbortingTheRestOfTheImport() throws {
        // The first 20 bytes of the dim13 export: its entry claims 49 bytes but is cut short.
        let truncated = "otpauth-migration://offline?data=CjEKCkhlbGxvId6tvu8SGEV4YW0%3D"
        var vault = try Vault(store: InMemoryVaultStore())

        let summary = try vault.importAccounts(from: [
            ImportInput(source: "garbled.png", payload: "otpauth-migration://offline?data=%%%not-base64!"),
            ImportInput(source: "no-data.png", payload: "otpauth-migration://offline"),
            ImportInput(source: "truncated.png", payload: truncated),
            ImportInput(source: "garbage.png", payload: migrationURI([0x0F, 0xFF, 0xFF])),
            ImportInput(source: "ok.png", payload: dim13Export),
        ], at: monday)

        #expect(summary.added.map(\.issuer) == ["Example"])
        #expect(summary.skipped == ["garbled.png", "no-data.png", "truncated.png", "garbage.png"].map {
            ImportSkippedEntry(source: $0, reason: .malformedMigration)
        })
        #expect(summary.skipped.allSatisfy { $0.reason.errorDescription?.isEmpty == false })
    }
}

/// An export URI for hand-built `MigrationPayload` bytes, percent-encoded like Google Authenticator's.
private func migrationURI(_ payload: [UInt8]) -> String {
    let base64 = Data(payload).base64EncodedString()
    let allowed = CharacterSet.alphanumerics
    return "otpauth-migration://offline?data=" + base64.addingPercentEncoding(withAllowedCharacters: allowed)!
}
