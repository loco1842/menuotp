import Foundation

/// One thing handed to Import: a payload string decoded from somewhere (a QR in an image, the
/// clipboard), or a note that its source yielded nothing usable (an unreadable image, no QR).
public struct ImportInput: Equatable, Sendable {
    /// Where the input came from, shown in the import summary (e.g. a file name).
    public var source: String
    public var content: Content

    public enum Content: Equatable, Sendable {
        /// A decoded payload: an `otpauth://` URI or a Google Authenticator `otpauth-migration://` export.
        case payload(String)
        /// The source produced no payload; reported in the summary as skipped.
        case failed(ImportSkipReason)
        /// A Backup file's bytes and the password to open it with; its Accounts are restored
        /// with their Display Names, Links, added dates and order.
        case backup(Data, password: String)
    }

    public init(source: String, content: Content) {
        self.source = source
        self.content = content
    }

    public init(source: String, payload: String) {
        self.init(source: source, content: .payload(payload))
    }

    public init(source: String, failure: ImportSkipReason) {
        self.init(source: source, content: .failed(failure))
    }
}

/// Why an entry wasn't added. Grows as Import learns new sources.
public enum ImportSkipReason: Equatable, Sendable, LocalizedError {
    /// A Backup couldn't be opened (wrong password, damaged file, newer format).
    case backup(BackupError)
    /// The file couldn't be read as an image.
    case unreadableImage
    /// The image holds no readable QR code.
    case noQRCode
    /// The payload isn't an `otpauth://` URI or any other format Import understands.
    case unsupportedPayload
    /// The payload is an `otpauth://` URI that can't become an Account (HOTP, invalid Secret, …).
    case invalidURI(OTPAuthURIError)
    // Google Authenticator exports (`otpauth-migration://`): entries are reported by Issuer and
    // Label through `ImportSkippedEntry.entry`.
    /// A Google Authenticator export that can't be decoded; none of its entries were added.
    case malformedMigration
    /// An HOTP (counter-based) entry of a Google Authenticator export.
    case hotpAccount
    /// An entry of a Google Authenticator export that is neither TOTP nor HOTP.
    case unknownOTPType
    /// An entry of a Google Authenticator export with an algorithm or digit count MenuOTP can't use.
    case unsupportedMigrationParameters
    /// An entry of a Google Authenticator export without a Secret.
    case emptySecret

    public var errorDescription: String? {
        switch self {
        case .backup(let error): error.errorDescription
        case .unreadableImage: "The file couldn’t be read as an image."
        case .noQRCode: "No readable QR code was found."
        case .unsupportedPayload: "The QR code isn’t an otpauth:// link."
        case .invalidURI(let error): error.errorDescription
        case .malformedMigration: "The Google Authenticator export couldn’t be read."
        case .hotpAccount: "HOTP (counter-based) Accounts aren’t supported."
        case .unknownOTPType: "This entry isn’t a TOTP Account."
        case .unsupportedMigrationParameters: "This entry uses an algorithm or digit count that isn’t supported."
        case .emptySecret: "This entry has no Secret."
        }
    }
}

/// An entry Import skipped, with where it came from and why.
public struct ImportSkippedEntry: Equatable, Sendable {
    /// The input's source, e.g. a file name.
    public var source: String
    /// What was skipped within the source, when the source holds several entries
    /// (e.g. "GitHub (alice)" for an entry of a Google Authenticator export).
    public var entry: String?
    public var reason: ImportSkipReason

    public init(source: String, entry: String? = nil, reason: ImportSkipReason) {
        self.source = source
        self.entry = entry
        self.reason = reason
    }
}

/// What an Import did: shown to the user after every Import.
public struct ImportSummary: Equatable, Sendable {
    /// The Accounts added, in the order they were appended.
    public var added: [Account]
    public var skipped: [ImportSkippedEntry]
    /// How many of the added Accounts are Duplicates (of each other or of Accounts already in the Vault).
    public var duplicateCount: Int

    public init(added: [Account], skipped: [ImportSkippedEntry], duplicateCount: Int) {
        self.added = added
        self.skipped = skipped
        self.duplicateCount = duplicateCount
    }
}

extension Vault {
    /// Imports every Account found in `inputs`, appending them after the existing Accounts in one save.
    /// Import only ever appends: it never replaces, merges or removes an existing Account.
    @discardableResult
    public mutating func importAccounts(from inputs: [ImportInput], at date: Date) throws -> ImportSummary {
        var added: [Account] = []
        var skipped: [ImportSkippedEntry] = []
        for input in inputs {
            let result = ImportPayload.read(input)
            added += result.drafts.map { Account(draft: $0, addedAt: date) } + result.restored
            skipped += result.skipped
        }

        if !added.isEmpty { try commit(accounts + added) }

        let duplicates = duplicateIDs
        return ImportSummary(
            added: added,
            skipped: skipped,
            duplicateCount: added.filter { duplicates.contains($0.id) }.count
        )
    }
}

/// Classifies one input and turns it into drafts and skipped entries.
enum ImportPayload {
    struct Result {
        var drafts: [AccountDraft] = []
        var skipped: [ImportSkippedEntry] = []
        /// Accounts restored from a Backup, keeping their fields and added dates (with new IDs).
        var restored: [Account] = []
    }

    static func read(_ input: ImportInput) -> Result {
        switch input.content {
        case .backup(let data, let password):
            do {
                return Result(restored: try Backup.decode(data, password: password).map(\.restoredCopy))
            } catch {
                return Result(skipped: [ImportSkippedEntry(source: input.source, reason: .backup(error))])
            }
        case .failed(let reason):
            return Result(skipped: [ImportSkippedEntry(source: input.source, reason: reason)])
        case .payload(let text):
            switch Kind(text) {
            case .otpauth:
                do {
                    return Result(drafts: [try OTPAuthURI.parse(text)])
                } catch {
                    return Result(skipped: [ImportSkippedEntry(source: input.source, reason: .invalidURI(error))])
                }
            case .migration:
                return GoogleAuthenticatorMigration.read(text, source: input.source)
            case .unsupported:
                return Result(skipped: [ImportSkippedEntry(source: input.source, reason: .unsupportedPayload)])
            }
        }
    }

    /// What kind of payload a string is, by its scheme.
    enum Kind {
        case otpauth
        /// A Google Authenticator export, `otpauth-migration://`.
        case migration
        case unsupported

        init(_ text: String) {
            let scheme = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if scheme.hasPrefix("otpauth://") {
                self = .otpauth
            } else if scheme.hasPrefix("otpauth-migration://") {
                self = .migration
            } else {
                self = .unsupported
            }
        }
    }
}
