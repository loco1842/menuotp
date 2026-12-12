// CommonCrypto supplies PBKDF2 and the raw AES block cipher (for the format's little-endian CTR mode),
// the same documented exception Backup makes to "Foundation + CryptoKit only".
import CommonCrypto
import CryptoKit
import Foundation

/// Why a password-protected zip couldn't be made.
public enum EncryptedZipError: Error, Equatable, Sendable, LocalizedError {
    case emptyPassword
    /// The file is too large for a plain (non-Zip64) archive.
    case tooLarge
    case cryptoFailure

    public var errorDescription: String? {
        switch self {
        case .emptyPassword: "Enter a password for the zip."
        case .tooLarge: "The file is too large to zip."
        case .cryptoFailure: "The zip couldn’t be encrypted."
        }
    }
}

/// A zip archive holding one file encrypted with a password, using WinZip AES-256 (AE-2).
///
/// The format is the one 7-Zip, Keka, The Unarchiver and WinRAR open. Finder's Archive Utility
/// and the `unzip` tool don't support it. The entry is stored uncompressed. AE-2 leaves the CRC
/// at zero, so nothing about the plaintext is visible outside the encrypted data. The format
/// fixes PBKDF2-HMAC-SHA1 at 1000 iterations, so the password must carry the strength.
public enum EncryptedZip {
    static let saltLength = 16
    static let keyLength = 32
    static let iterations = 1000
    static let authenticationCodeLength = 10

    /// A zip containing `contents` as `fileName`, encrypted with `password`.
    public static func archive(
        fileName: String,
        contents: Data,
        password: String,
        modified date: Date,
        timeZone: TimeZone = .current
    ) throws(EncryptedZipError) -> Data {
        guard !password.isEmpty else { throw .emptyPassword }
        let salt = SymmetricKey(size: SymmetricKeySize(bitCount: saltLength * 8)).withUnsafeBytes { Data($0) }
        return try archive(fileName: fileName, contents: contents, password: password, salt: salt,
                           modified: date, timeZone: timeZone)
    }

    /// `salt` is only passed in by tests, for reproducible output.
    static func archive(
        fileName: String,
        contents: Data,
        password: String,
        salt: Data,
        modified date: Date,
        timeZone: TimeZone
    ) throws(EncryptedZipError) -> Data {
        guard !password.isEmpty else { throw .emptyPassword }
        let keys = try deriveKeys(password: password, salt: salt)
        let encrypted = try aesCTR(contents, key: keys.encryption)
        let mac = Data(HMAC<Insecure.SHA1>.authenticationCode(for: encrypted, using: SymmetricKey(data: keys.authentication)))
            .prefix(authenticationCodeLength)
        let payload = salt + keys.verifier + encrypted + mac

        let name = Data(fileName.utf8)
        guard payload.count < Int(UInt32.max), contents.count < Int(UInt32.max), name.count <= Int(UInt16.max)
        else { throw .tooLarge }
        let (dosTime, dosDate) = dosDateTime(date, timeZone: timeZone)

        // AES extra field (0x9901): AE-2, vendor "AE", strength 3 = AES-256, real method 0 = stored.
        var extra = Data()
        extra.appendLittleEndian(0x9901, bytes: 2)
        extra.appendLittleEndian(7, bytes: 2)
        extra.appendLittleEndian(2, bytes: 2)
        extra.append(contentsOf: Array("AE".utf8))
        extra.append(3)
        extra.appendLittleEndian(0, bytes: 2)

        // Bit 0: encrypted. Bit 11: the name is UTF-8.
        let flags = 0x0001 | 0x0800
        let versionNeeded = 51
        let aesMethod = 99

        var local = Data()
        local.appendLittleEndian(0x0403_4b50, bytes: 4)
        local.appendLittleEndian(versionNeeded, bytes: 2)
        local.appendLittleEndian(flags, bytes: 2)
        local.appendLittleEndian(aesMethod, bytes: 2)
        local.appendLittleEndian(dosTime, bytes: 2)
        local.appendLittleEndian(dosDate, bytes: 2)
        local.appendLittleEndian(0, bytes: 4)                 // CRC-32: zero in AE-2
        local.appendLittleEndian(payload.count, bytes: 4)
        local.appendLittleEndian(contents.count, bytes: 4)
        local.appendLittleEndian(name.count, bytes: 2)
        local.appendLittleEndian(extra.count, bytes: 2)
        local.append(name)
        local.append(extra)

        var central = Data()
        central.appendLittleEndian(0x0201_4b50, bytes: 4)
        central.appendLittleEndian(3 << 8 | 63, bytes: 2)     // made by: Unix, spec 6.3 (keeps the mode)
        central.appendLittleEndian(versionNeeded, bytes: 2)
        central.appendLittleEndian(flags, bytes: 2)
        central.appendLittleEndian(aesMethod, bytes: 2)
        central.appendLittleEndian(dosTime, bytes: 2)
        central.appendLittleEndian(dosDate, bytes: 2)
        central.appendLittleEndian(0, bytes: 4)
        central.appendLittleEndian(payload.count, bytes: 4)
        central.appendLittleEndian(contents.count, bytes: 4)
        central.appendLittleEndian(name.count, bytes: 2)
        central.appendLittleEndian(extra.count, bytes: 2)
        central.appendLittleEndian(0, bytes: 2)                // comment
        central.appendLittleEndian(0, bytes: 2)                // disk
        central.appendLittleEndian(0, bytes: 2)                // internal attributes
        central.appendLittleEndian(0o100600 << 16, bytes: 4)   // a regular file, owner read/write only
        central.appendLittleEndian(0, bytes: 4)                // local header offset
        central.append(name)
        central.append(extra)

        let centralOffset = local.count + payload.count
        var end = Data()
        end.appendLittleEndian(0x0605_4b50, bytes: 4)
        end.appendLittleEndian(0, bytes: 2)
        end.appendLittleEndian(0, bytes: 2)
        end.appendLittleEndian(1, bytes: 2)
        end.appendLittleEndian(1, bytes: 2)
        end.appendLittleEndian(central.count, bytes: 4)
        end.appendLittleEndian(centralOffset, bytes: 4)
        end.appendLittleEndian(0, bytes: 2)

        return local + payload + central + end
    }

    /// PBKDF2-HMAC-SHA1 → AES key, HMAC key and the 2-byte password verifier, in that order.
    static func deriveKeys(password: String, salt: Data, keyLength: Int = EncryptedZip.keyLength) throws(EncryptedZipError)
        -> (encryption: Data, authentication: Data, verifier: Data) {
        let passwordBytes = Array(password.precomposedStringWithCanonicalMapping.utf8)
        let length = keyLength * 2 + 2
        var derived = Data(count: length)
        let status = derived.withUnsafeMutableBytes { out in
            salt.withUnsafeBytes { saltBytes in
                passwordBytes.withUnsafeBufferPointer { pw in
                    pw.withMemoryRebound(to: CChar.self) { pwChars in
                        CCKeyDerivationPBKDF(
                            CCPBKDFAlgorithm(kCCPBKDF2),
                            pwChars.baseAddress, pwChars.count,
                            saltBytes.bindMemory(to: UInt8.self).baseAddress, salt.count,
                            CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA1), UInt32(iterations),
                            out.bindMemory(to: UInt8.self).baseAddress, length
                        )
                    }
                }
            }
        }
        guard status == kCCSuccess else { throw .cryptoFailure }
        return (derived.prefix(keyLength), derived.dropFirst(keyLength).prefix(keyLength), derived.suffix(2))
    }

    /// AES in CTR mode with the WinZip counter: a 16-byte little-endian integer starting at 1.
    /// CommonCrypto's CTR mode counts big-endian, so the keystream is made with single-block ECB.
    static func aesCTR(_ input: Data, key: Data) throws(EncryptedZipError) -> Data {
        var cryptor: CCCryptorRef?
        let created = key.withUnsafeBytes { keyBytes in
            CCCryptorCreate(CCOperation(kCCEncrypt), CCAlgorithm(kCCAlgorithmAES), CCOptions(kCCOptionECBMode),
                            keyBytes.baseAddress, key.count, nil, &cryptor)
        }
        guard created == kCCSuccess, let cryptor else { throw .cryptoFailure }
        defer { CCCryptorRelease(cryptor) }

        var output = [UInt8](input)
        var counter = [UInt8](repeating: 0, count: kCCBlockSizeAES128)
        var keystream = [UInt8](repeating: 0, count: kCCBlockSizeAES128)
        var offset = 0
        while offset < output.count {
            // Increment the little-endian counter (first block uses 1).
            for index in counter.indices {
                counter[index] &+= 1
                if counter[index] != 0 { break }
            }
            var moved = 0
            let status = CCCryptorUpdate(cryptor, counter, counter.count, &keystream, keystream.count, &moved)
            guard status == kCCSuccess, moved == keystream.count else { throw .cryptoFailure }
            for index in 0..<min(kCCBlockSizeAES128, output.count - offset) {
                output[offset + index] ^= keystream[index]
            }
            offset += kCCBlockSizeAES128
        }
        return Data(output)
    }

    /// MS-DOS time and date fields, in `timeZone` (zip stores local time). Years before 1980 clamp to 1980.
    static func dosDateTime(_ date: Date, timeZone: TimeZone) -> (time: Int, date: Int) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let year = min(max((parts.year ?? 1980) - 1980, 0), 127)
        let time = (parts.hour ?? 0) << 11 | (parts.minute ?? 0) << 5 | (parts.second ?? 0) / 2
        let day = year << 9 | (parts.month ?? 1) << 5 | (parts.day ?? 1)
        return (time, day)
    }
}

private extension Data {
    mutating func appendLittleEndian(_ value: Int, bytes: Int) {
        for shift in stride(from: 0, to: bytes * 8, by: 8) {
            append(UInt8(truncatingIfNeeded: value >> shift))
        }
    }
}
