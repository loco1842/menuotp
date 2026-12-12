// Compression inflates into a buffer of the declared size, so a crafted zip can't expand past it.
import Compression
import CryptoKit
import Foundation

/// Why a zip couldn't be read.
public enum ZipReadError: Error, Equatable, Sendable {
    /// Not a zip, or truncated or damaged.
    case malformed
    /// A zip feature MenuOTP doesn't read: Zip64, the old ZipCrypto encryption, a compression
    /// method other than stored or deflate, or an entry larger than ``ZipReader/maximumEntrySize``.
    case unsupported
    /// The entry is encrypted and no password was given.
    case passwordRequired
    /// The password doesn't open the entry.
    case wrongPassword
}

/// Reads zip archives well enough for Import: unencrypted or WinZip AES (AES-128/192/256, AE-1 or AE-2)
/// entries, stored or deflated. That covers MenuOTP's own Export Secrets zip and the zips Keka and
/// 7-Zip make with AES.
public enum ZipReader {
    /// Entries larger than this (compressed or not) aren't read: an export of thousands of Accounts
    /// is well under 2 MB, and the cap keeps a crafted zip from exhausting memory.
    public static let maximumEntrySize = 16 << 20

    public struct Entry: Equatable, Sendable {
        public let name: String
        public let isEncrypted: Bool
        let method: Int
        let flags: Int
        let crc: UInt32
        let compressedSize: Int
        let uncompressedSize: Int
        let localHeaderOffset: Int
        /// WinZip AES: (vendor version, strength 1–3, real compression method).
        let aes: (version: Int, strength: Int, method: Int)?

        public static func == (lhs: Entry, rhs: Entry) -> Bool {
            lhs.name == rhs.name && lhs.localHeaderOffset == rhs.localHeaderOffset
        }
    }

    /// Every file in the archive, from its central directory.
    public static func entries(in data: Data) throws(ZipReadError) -> [Entry] {
        let bytes = [UInt8](data)
        guard let end = endOfCentralDirectory(bytes) else { throw .malformed }
        let count = bytes.uint(at: end + 10, 2)
        let directoryOffset = bytes.uint(at: end + 16, 4)
        guard count != 0xFFFF, directoryOffset != 0xFFFF_FFFF else { throw .unsupported }

        var entries: [Entry] = []
        var offset = directoryOffset
        for _ in 0..<count {
            guard bytes.has(offset, 46), bytes.uint(at: offset, 4) == 0x0201_4b50 else { throw .malformed }
            let flags = bytes.uint(at: offset + 8, 2)
            let method = bytes.uint(at: offset + 10, 2)
            let nameCount = bytes.uint(at: offset + 28, 2)
            let extraCount = bytes.uint(at: offset + 30, 2)
            let commentCount = bytes.uint(at: offset + 32, 2)
            guard bytes.has(offset + 46, nameCount + extraCount + commentCount) else { throw .malformed }
            let nameBytes = Array(bytes[offset + 46 ..< offset + 46 + nameCount])
            let extra = Array(bytes[offset + 46 + nameCount ..< offset + 46 + nameCount + extraCount])
            let compressedSize = bytes.uint(at: offset + 20, 4)
            let uncompressedSize = bytes.uint(at: offset + 24, 4)
            let localOffset = bytes.uint(at: offset + 42, 4)
            guard compressedSize != 0xFFFF_FFFF, uncompressedSize != 0xFFFF_FFFF, localOffset != 0xFFFF_FFFF
            else { throw .unsupported }
            entries.append(Entry(
                name: String(decoding: nameBytes, as: UTF8.self),
                isEncrypted: flags & 1 != 0,
                method: method,
                flags: flags,
                crc: UInt32(bytes.uint(at: offset + 16, 4)),
                compressedSize: compressedSize,
                uncompressedSize: uncompressedSize,
                localHeaderOffset: localOffset,
                aes: aesField(in: extra)
            ))
            offset += 46 + nameCount + extraCount + commentCount
        }
        return entries
    }

    /// The decrypted, decompressed contents of `entry`. `password` is needed only when it's encrypted.
    public static func contents(of entry: Entry, in data: Data, password: String?) throws(ZipReadError) -> Data {
        guard entry.compressedSize <= maximumEntrySize, entry.uncompressedSize <= maximumEntrySize else { throw .unsupported }
        let bytes = [UInt8](data)
        let local = entry.localHeaderOffset
        guard bytes.has(local, 30), bytes.uint(at: local, 4) == 0x0403_4b50 else { throw .malformed }
        let start = local + 30 + bytes.uint(at: local + 26, 2) + bytes.uint(at: local + 28, 2)
        guard bytes.has(start, entry.compressedSize) else { throw .malformed }
        let stored = Data(bytes[start ..< start + entry.compressedSize])

        let compressed: Data
        let method: Int
        var checkCRC = true
        if entry.isEncrypted {
            guard entry.method == 99, let aes = entry.aes else { throw .unsupported }   // ZipCrypto
            guard let password, !password.isEmpty else { throw .passwordRequired }
            compressed = try decryptAES(stored, password: password, strength: aes.strength)
            method = aes.method
            checkCRC = aes.version == 1   // AE-2 leaves the CRC at zero
        } else {
            compressed = stored
            method = entry.method
        }

        let plain: Data
        switch method {
        case 0: plain = compressed
        case 8:
            plain = try inflate(compressed, expectedSize: entry.uncompressedSize)
        default: throw .unsupported
        }
        guard plain.count == entry.uncompressedSize else { throw .malformed }
        if checkCRC, CRC32.checksum(plain) != entry.crc { throw .malformed }
        return plain
    }

    private static func decryptAES(_ payload: Data, password: String, strength: Int) throws(ZipReadError) -> Data {
        guard (1...3).contains(strength) else { throw .unsupported }
        let keyLength = 8 + 8 * strength          // 16, 24, 32 bytes
        let saltLength = keyLength / 2
        let macLength = EncryptedZip.authenticationCodeLength
        guard payload.count >= saltLength + 2 + macLength else { throw .malformed }
        let salt = payload.prefix(saltLength)
        let verifier = payload.dropFirst(saltLength).prefix(2)
        let encrypted = payload.dropFirst(saltLength + 2).dropLast(macLength)
        let mac = payload.suffix(macLength)

        guard let keys = try? EncryptedZip.deriveKeys(password: password, salt: Data(salt), keyLength: keyLength)
        else { throw .malformed }
        guard Data(verifier) == keys.verifier else { throw .wrongPassword }
        let expected = Data(HMAC<Insecure.SHA1>.authenticationCode(for: Data(encrypted), using: SymmetricKey(data: keys.authentication)))
            .prefix(macLength)
        // The verifier matched, so the password is almost certainly right: a bad MAC means damage.
        guard Data(mac) == expected else { throw .malformed }
        guard let plain = try? EncryptedZip.aesCTR(Data(encrypted), key: keys.encryption) else { throw .malformed }
        return plain
    }

    /// Raw DEFLATE (RFC 1951, what zip stores; Compression's ZLIB is raw DEFLATE) into a buffer one
    /// byte larger than `expectedSize`, so a stream that's longer than declared is caught, not followed.
    private static func inflate(_ compressed: Data, expectedSize: Int) throws(ZipReadError) -> Data {
        guard expectedSize > 0 else { return compressed.isEmpty ? Data() : try inflateEmpty(compressed) }
        guard !compressed.isEmpty else { throw .malformed }
        var output = [UInt8](repeating: 0, count: expectedSize + 1)
        let written = compressed.withUnsafeBytes { source in
            compression_decode_buffer(&output, output.count, source.bindMemory(to: UInt8.self).baseAddress!,
                                      compressed.count, nil, COMPRESSION_ZLIB)
        }
        guard written == expectedSize else { throw .malformed }
        return Data(output.prefix(written))
    }

    /// An empty file deflates to a few bytes; anything that inflates to more is damaged.
    private static func inflateEmpty(_ compressed: Data) throws(ZipReadError) -> Data {
        var probe = [UInt8](repeating: 0, count: 1)
        let written = compressed.withUnsafeBytes { source in
            compression_decode_buffer(&probe, 1, source.bindMemory(to: UInt8.self).baseAddress!,
                                      compressed.count, nil, COMPRESSION_ZLIB)
        }
        guard written == 0 else { throw .malformed }
        return Data()
    }

    private static func aesField(in extra: [UInt8]) -> (version: Int, strength: Int, method: Int)? {
        var offset = 0
        while extra.has(offset, 4) {
            let id = extra.uint(at: offset, 2)
            let size = extra.uint(at: offset + 2, 2)
            guard extra.has(offset + 4, size) else { return nil }
            if id == 0x9901, size >= 7 {
                return (extra.uint(at: offset + 4, 2), Int(extra[offset + 8]), extra.uint(at: offset + 9, 2))
            }
            offset += 4 + size
        }
        return nil
    }

    /// The end-of-central-directory record, searched from the end (it may be followed by a comment).
    private static func endOfCentralDirectory(_ bytes: [UInt8]) -> Int? {
        guard bytes.count >= 22 else { return nil }
        let lowest = max(0, bytes.count - 22 - 0xFFFF)
        for offset in stride(from: bytes.count - 22, through: lowest, by: -1)
        where bytes.uint(at: offset, 4) == 0x0605_4b50 {
            return offset
        }
        return nil
    }
}

/// CRC-32 (IEEE), as zip uses to check unencrypted and AE-1 entries.
enum CRC32 {
    private static let table: [UInt32] = (0..<256).map { index in
        (0..<8).reduce(UInt32(index)) { crc, _ in crc & 1 == 1 ? 0xEDB8_8320 ^ (crc >> 1) : crc >> 1 }
    }

    static func checksum(_ data: Data) -> UInt32 {
        ~data.reduce(~UInt32(0)) { crc, byte in table[Int((crc ^ UInt32(byte)) & 0xFF)] ^ (crc >> 8) }
    }
}

private extension Array where Element == UInt8 {
    func has(_ offset: Int, _ count: Int) -> Bool {
        offset >= 0 && count >= 0 && offset <= self.count && self.count - offset >= count
    }

    /// A little-endian unsigned integer of `bytes` bytes; 0 when out of range (callers check `has` first).
    func uint(at offset: Int, _ bytes: Int) -> Int {
        guard has(offset, bytes) else { return 0 }
        return (0..<bytes).reduce(0) { $0 | Int(self[offset + $1]) << (8 * $1) }
    }
}
