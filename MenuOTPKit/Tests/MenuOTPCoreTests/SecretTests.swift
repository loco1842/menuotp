import Foundation
import Testing
import MenuOTPCore

@Suite("Secret from Base32")
struct SecretTests {
    // RFC 4648 §10 test vectors.
    @Test(arguments: [
        ("MY======", "f"),
        ("MZXQ====", "fo"),
        ("MZXW6===", "foo"),
        ("MZXW6YQ=", "foob"),
        ("MZXW6YTB", "fooba"),
        ("MZXW6YTBOI======", "foobar"),
    ])
    func decodesRFC4648Vectors(base32: String, ascii: String) throws {
        #expect(try Secret(base32: base32).bytes == Data(ascii.utf8))
    }

    @Test func acceptsLowercaseSpacesAndMissingPadding() throws {
        #expect(try Secret(base32: "mzxw 6ytb oi").bytes == Data("foobar".utf8))
        #expect(try Secret(base32: "  MZXQ  ").bytes == Data("fo".utf8))
    }

    @Test func rejectsEmptyInput() {
        #expect(throws: SecretError.empty) { try Secret(base32: "   ") }
    }

    @Test(arguments: ["MZXW0YTB", "MZXW1YTB", "MZXW8YTB", "MZXW9YTB", "MZ-W6YTB"])
    func rejectsCharactersOutsideTheAlphabet(input: String) {
        #expect(throws: SecretError.self) { try Secret(base32: input) }
        do { _ = try Secret(base32: input) } catch let error as SecretError {
            guard case .invalidCharacter = error else {
                Issue.record("expected invalidCharacter, got \(error)")
                return
            }
        } catch { Issue.record("unexpected \(error)") }
    }

    @Test(arguments: ["M", "MZX", "MZXW6Y"])
    func rejectsImpossibleLengths(input: String) {
        #expect(throws: SecretError.invalidLength) { try Secret(base32: input) }
    }

    // RFC 4648 §10 test vectors, without the optional padding.
    @Test(arguments: [
        ("", ""),
        ("f", "MY"),
        ("fo", "MZXQ"),
        ("foo", "MZXW6"),
        ("foob", "MZXW6YQ"),
        ("fooba", "MZXW6YTB"),
        ("foobar", "MZXW6YTBOI"),
    ])
    func encodesBackToBase32(ascii: String, base32: String) {
        #expect(Secret(bytes: Data(ascii.utf8)).base32 == base32)
    }

    @Test func everyErrorExplainsItself() {
        let errors: [SecretError] = [.empty, .invalidCharacter("0"), .invalidLength]
        for error in errors {
            #expect(!(error.errorDescription ?? "").isEmpty)
        }
    }
}
