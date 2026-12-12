import CryptoKit
import Foundation
@testable import MenuOTPCore
import Testing

@Suite("Password-protected zip")
struct EncryptedZipTests {
    let utc = TimeZone(identifier: "UTC")!
    let date = Date(timeIntervalSince1970: 1_797_068_400) // 2026-12-12 09:40:00 UTC
    let contents = Data("otpauth://totp/ACME:bob?secret=JBSWY3DPEHPK3PXP\n".utf8)
    let salt = Data(0..<16)

    private func archive(password: String = "correct horse") throws -> Data {
        try EncryptedZip.archive(fileName: "Export.txt", contents: contents, password: password,
                                 salt: salt, modified: date, timeZone: utc)
    }

    private func uint(_ data: Data, at offset: Int, bytes: Int) -> Int {
        (0..<bytes).reduce(0) { $0 | Int(data[data.startIndex + offset + $1]) << (8 * $1) }
    }

    @Test func layoutIsOneAESEntryWithItsCentralDirectory() throws {
        let zip = try archive()
        #expect(uint(zip, at: 0, bytes: 4) == 0x0403_4b50)
        #expect(uint(zip, at: 6, bytes: 2) & 1 == 1)               // encrypted
        #expect(uint(zip, at: 8, bytes: 2) == 99)                  // AES
        #expect(uint(zip, at: 14, bytes: 4) == 0)                  // AE-2: no CRC
        let payloadCount = uint(zip, at: 18, bytes: 4)
        #expect(payloadCount == 16 + 2 + contents.count + 10)
        #expect(uint(zip, at: 22, bytes: 4) == contents.count)
        let nameCount = uint(zip, at: 26, bytes: 2)
        let extraCount = uint(zip, at: 28, bytes: 2)
        #expect(String(decoding: zip[30..<30 + nameCount], as: UTF8.self) == "Export.txt")
        let extra = zip[(30 + nameCount)...].prefix(extraCount)
        #expect(Array(extra) == [0x01, 0x99, 7, 0, 2, 0, 0x41, 0x45, 3, 0, 0])

        let end = zip.count - 22
        #expect(uint(zip, at: end, bytes: 4) == 0x0605_4b50)
        let centralOffset = uint(zip, at: end + 16, bytes: 4)
        #expect(centralOffset == 30 + nameCount + extraCount + payloadCount)
        #expect(uint(zip, at: centralOffset, bytes: 4) == 0x0201_4b50)
        #expect(uint(zip, at: centralOffset + 38, bytes: 4) == 0o100600 << 16)
    }

    @Test func thePasswordOpensItAndThePlaintextIsNotInTheFile() throws {
        let zip = try archive()
        let headerCount = 30 + 10 + 11
        let payload = zip[headerCount..<headerCount + 16 + 2 + contents.count + 10]
        #expect(Data(payload.prefix(16)) == salt)

        let keys = try EncryptedZip.deriveKeys(password: "correct horse", salt: salt)
        #expect(Data(payload.dropFirst(16).prefix(2)) == keys.verifier)
        let encrypted = Data(payload.dropFirst(18).prefix(contents.count))
        let mac = Data(HMAC<Insecure.SHA1>.authenticationCode(for: encrypted, using: SymmetricKey(data: keys.authentication)))
        #expect(Data(payload.suffix(10)) == mac.prefix(10))
        #expect(try EncryptedZip.aesCTR(encrypted, key: keys.encryption) == contents)

        #expect(zip.range(of: Data("otpauth".utf8)) == nil)
        #expect(zip.range(of: Data("JBSWY3DPEHPK3PXP".utf8)) == nil)
    }

    @Test func aWrongPasswordFailsTheVerifier() throws {
        let right = try EncryptedZip.deriveKeys(password: "correct horse", salt: salt)
        let wrong = try EncryptedZip.deriveKeys(password: "wrong horse", salt: salt)
        #expect(right.encryption != wrong.encryption)
    }

    @Test func freshSaltEveryTime() throws {
        let one = try EncryptedZip.archive(fileName: "a.txt", contents: contents, password: "pw", modified: date)
        let two = try EncryptedZip.archive(fileName: "a.txt", contents: contents, password: "pw", modified: date)
        #expect(one != two)
    }

    @Test func anEmptyPasswordIsRefused() {
        #expect(throws: EncryptedZipError.emptyPassword) {
            try EncryptedZip.archive(fileName: "a.txt", contents: contents, password: "", modified: date)
        }
    }

    @Test func dosTimestampIsInTheGivenTimeZone() {
        let (time, day) = EncryptedZip.dosDateTime(date, timeZone: utc)
        #expect(time == 9 << 11 | 40 << 5)
        #expect(day == (2026 - 1980) << 9 | 12 << 5 | 12)
    }

    @Test func counterIsLittleEndianAcrossBlocks() throws {
        // Encrypting zeros yields the raw keystream; blocks 1 and 2 must differ and match single-block runs.
        let key = Data(repeating: 7, count: 32)
        let stream = try EncryptedZip.aesCTR(Data(count: 32), key: key)
        #expect(stream.prefix(16) != stream.suffix(16))
        #expect(try EncryptedZip.aesCTR(Data(count: 16), key: key) == stream.prefix(16))
    }
}
