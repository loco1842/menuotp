// CommonCrypto is imported for PBKDF2 only: CryptoKit has no PBKDF2. It is an Apple system
// library, so this is the one documented exception to "Foundation + CryptoKit only".
import CommonCrypto
import CryptoKit
import Foundation

/// Why a Backup couldn't be made or read.
public enum BackupError: Error, Equatable, Sendable, LocalizedError {
    /// Backups need a password; the core rejects an empty one.
    case emptyPassword
    /// The password doesn't open this Backup (or the encrypted part of the file is damaged).
    case wrongPassword
    /// The file isn't a Backup, or is truncated or damaged.
    case corrupt
    /// The Backup was written by a newer format version.
    case unsupportedVersion(Int)

    public var errorDescription: String? {
        switch self {
        case .emptyPassword: "Enter the Backup’s password."
        case .wrongPassword: "The password is wrong, or the Backup file is damaged."
        case .corrupt: "The file isn’t a MenuOTP Backup, or it is damaged."
        case .unsupportedVersion(let version):
            "This Backup was made by a newer version of MenuOTP (format \(version))."
        }
    }
}

/// What a Backup holds: the Vault's Accounts in order and its Folders.
public struct BackupContents: Equatable, Sendable {
    public var accounts: [Account]
    public var folders: [Folder]

    public init(accounts: [Account], folders: [Folder] = []) {
        self.accounts = accounts
        self.folders = folders
    }
}

/// A password-encrypted file holding an entire Vault.
///
/// File layout (all integers big-endian):
/// `magic (8) | format version (u16) | iterations (u32) | salt length (u8) | salt | AES-GCM sealed box`.
/// The key is PBKDF2-HMAC-SHA256 of the password (UTF-8, NFC); the sealed box holds the serialised
/// Vault and authenticates the header too.
public enum Backup {
    /// The file extension Backups are saved with.
    public static let fileExtension = "menuotpbackup"
    /// The PBKDF2 iteration count new Backups use.
    public static let defaultIterations = 600_000

    static let magic = Data("MENUOTPB".utf8)
    static let currentVersion = 1
    static let saltLength = 16
    /// Refuse to derive with absurd counts read from a damaged or hostile file.
    static let maximumIterations = 10_000_000

    /// Encrypts every Account in `vault` with `password`.
    public static func encode(_ vault: Vault, password: String, iterations: Int = defaultIterations) throws -> Data {
        try encode(vault.accounts, folders: vault.folders, password: password, iterations: iterations,
                   formatVersion: currentVersion)
    }

    /// Decrypts a Backup file, returning its Accounts in order.
    public static func decode(_ data: Data, password: String) throws(BackupError) -> [Account] {
        try open(data, password: password).accounts
    }

    /// Decrypts a Backup file, returning its Accounts in order and its Folders (none in older Backups).
    public static func open(_ data: Data, password: String) throws(BackupError) -> BackupContents {
        guard !password.isEmpty else { throw .emptyPassword }
        var reader = Reader(data)
        guard let header = reader.read(magic.count), header == magic else { throw .corrupt }
        guard let version = reader.readInt(bytes: 2) else { throw .corrupt }
        guard version == currentVersion else { throw .unsupportedVersion(version) }
        guard let iterations = reader.readInt(bytes: 4), (1...maximumIterations).contains(iterations),
              let saltCount = reader.readInt(bytes: 1), saltCount > 0,
              let salt = reader.read(saltCount)
        else { throw .corrupt }
        let headerBytes = data.prefix(reader.offset)
        guard let box = try? AES.GCM.SealedBox(combined: reader.rest) else { throw .corrupt }

        let key = try deriveKey(password: password, salt: salt, iterations: iterations)
        guard let plaintext = try? AES.GCM.open(box, using: key, authenticating: headerBytes) else {
            throw .wrongPassword
        }
        guard let vault = try? VaultFormat.decodeVault(plaintext) else { throw .corrupt }
        return BackupContents(accounts: vault.accounts, folders: vault.folders)
    }

    /// `formatVersion` is only overridden by tests, to make files from a future version.
    static func encode(_ accounts: [Account], folders: [Folder] = [], password: String, iterations: Int,
                       formatVersion: Int) throws -> Data {
        guard !password.isEmpty else { throw BackupError.emptyPassword }
        precondition((1...maximumIterations).contains(iterations), "iteration count out of range")
        // A fresh random key's bytes: CryptoKit's system CSPRNG, without reaching for Security.
        let salt = SymmetricKey(size: SymmetricKeySize(bitCount: saltLength * 8)).withUnsafeBytes { Data($0) }

        var header = magic
        header.appendBigEndian(formatVersion, bytes: 2)
        header.appendBigEndian(iterations, bytes: 4)
        header.appendBigEndian(saltLength, bytes: 1)
        header.append(salt)

        let key = try deriveKey(password: password, salt: salt, iterations: iterations)
        let box = try AES.GCM.seal(try VaultFormat.encode(accounts, folders: folders), using: key, authenticating: header)
        guard let combined = box.combined else { throw BackupError.corrupt }
        return header + combined
    }

    /// PBKDF2-HMAC-SHA256 → a 256-bit AES key.
    private static func deriveKey(password: String, salt: Data, iterations: Int) throws(BackupError) -> SymmetricKey {
        let passwordBytes = Array(password.precomposedStringWithCanonicalMapping.utf8)
        var derived = Data(count: 32)
        let status = derived.withUnsafeMutableBytes { out in
            salt.withUnsafeBytes { saltBytes in
                passwordBytes.withUnsafeBufferPointer { pw in
                    pw.withMemoryRebound(to: CChar.self) { pwChars in
                        CCKeyDerivationPBKDF(
                            CCPBKDFAlgorithm(kCCPBKDF2),
                            pwChars.baseAddress, pwChars.count,
                            saltBytes.bindMemory(to: UInt8.self).baseAddress, salt.count,
                            CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), UInt32(iterations),
                            out.bindMemory(to: UInt8.self).baseAddress, 32
                        )
                    }
                }
            }
        }
        guard status == kCCSuccess else { throw .corrupt }
        return SymmetricKey(data: derived)
    }

    /// Reads a Backup header front to back.
    private struct Reader {
        let data: Data
        var offset = 0

        init(_ data: Data) { self.data = Data(data) }

        mutating func read(_ count: Int) -> Data? {
            guard count >= 0, data.count - offset >= count else { return nil }
            defer { offset += count }
            return data.subdata(in: offset..<offset + count)
        }

        mutating func readInt(bytes: Int) -> Int? {
            read(bytes)?.reduce(0) { $0 << 8 | Int($1) }
        }

        var rest: Data { data.subdata(in: offset..<data.count) }
    }
}

private extension Data {
    mutating func appendBigEndian(_ value: Int, bytes: Int) {
        for shift in stride(from: (bytes - 1) * 8, through: 0, by: -8) {
            append(UInt8(truncatingIfNeeded: value >> shift))
        }
    }
}

extension Account {
    /// The same Account under a new ID, so an Account imported from a Backup never clashes with one already in the Vault.
    var importedCopy: Account {
        Account(issuer: issuer, label: label, displayName: displayName, link: link, secret: secret,
                algorithm: algorithm, digits: digits, period: period, folderID: folderID, addedAt: addedAt)
    }

    /// How the import summary names a skipped Account: "Main line (Label)", or the main line alone.
    var summaryName: String? {
        guard !mainLine.isEmpty else { return nil }
        return secondLine.map { "\(mainLine) (\($0))" } ?? mainLine
    }
}
