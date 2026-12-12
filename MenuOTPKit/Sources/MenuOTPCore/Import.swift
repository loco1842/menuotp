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
        /// A Backup file's bytes and the password to open it with; its Accounts are imported
        /// with their Display Names, Links, added dates and order.
        case backup(Data, password: String)
        /// A Backup's Accounts, already decoded with `Backup.decode` (e.g. while checking the password
        /// off the main actor), so Import never derives the Backup key again. Imported like `.backup`.
        case backupAccounts([Account], folders: [Folder] = [])
        /// Export Secrets' JSON (`SecretsExport`); its Accounts keep their fields, Folders and added dates.
        case secretsExport(Data)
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

/// Why something wasn't added. Grows as Import learns new sources.
public enum ImportSkipReason: Equatable, Sendable, LocalizedError {
    /// A Backup couldn't be opened (wrong password, damaged file, newer format).
    case backup(BackupError)
    /// The Backup's password prompt was cancelled, so the file wasn't opened.
    case backupPasswordNotEntered
    /// An Account in a Backup with a digit count other than 6 or 8, or a Period that isn't a positive
    /// number of seconds (reported by name through `ImportSkip.name`).
    case unsupportedBackupParameters
    /// The file couldn't be read as an image.
    case unreadableImage
    /// The image holds no readable QR code.
    case noQRCode
    /// The payload isn't an `otpauth://` URI or any other format Import understands.
    case unsupportedPayload
    /// The payload is an `otpauth://` URI that can't become an Account (HOTP, invalid Secret, …).
    case invalidURI(OTPAuthURIError)
    // Google Authenticator exports (`otpauth-migration://`): their Accounts are reported by Issuer and
    // Label through `ImportSkip.name`.
    /// A Google Authenticator export that can't be decoded; none of its Accounts were added.
    case malformedMigration
    /// An HOTP (counter-based) Account in a Google Authenticator export.
    case hotpAccount
    /// An Account in a Google Authenticator export that is neither TOTP nor HOTP.
    case unknownOTPType
    /// An Account in a Google Authenticator export with an algorithm or digit count MenuOTP can't use.
    case unsupportedMigrationParameters
    /// An Account in a Google Authenticator export without a Secret.
    case emptySecret
    /// A JSON file that isn't a MenuOTP Export Secrets file, or is damaged.
    case malformedSecretsExport
    /// An Export Secrets file from a newer MenuOTP.
    case unsupportedSecretsExportVersion(Int)
    /// A zip that couldn't be opened (damaged, or a kind of zip MenuOTP can't read).
    case unreadableZip
    /// The zip's password prompt was cancelled.
    case zipPasswordNotEntered
    /// The zip holds no Export Secrets JSON file.
    case noExportInZip

    public var errorDescription: String? {
        switch self {
        case .backup(let error): error.errorDescription
        case .backupPasswordNotEntered: "The Backup’s password wasn’t entered."
        case .unsupportedBackupParameters: "This Account’s digit count or Period isn’t supported."
        case .unreadableImage: "The file couldn’t be read as an image."
        case .noQRCode: "No readable QR code was found."
        case .unsupportedPayload: "The QR code isn’t an otpauth:// link."
        case .invalidURI(let error): error.errorDescription
        case .malformedMigration: "The Google Authenticator export couldn’t be read."
        case .hotpAccount: "HOTP (counter-based) Accounts aren’t supported."
        case .unknownOTPType: "This isn’t a TOTP Account."
        case .unsupportedMigrationParameters: "This Account uses an algorithm or digit count that isn’t supported."
        case .emptySecret: "This Account has no Secret."
        case .malformedSecretsExport: "The file isn’t a MenuOTP Export Secrets file, or it is damaged."
        case .unsupportedSecretsExportVersion(let version):
            "This export was made by a newer version of MenuOTP (format \(version))."
        case .unreadableZip: "The zip couldn’t be opened. It may be damaged, or use a format MenuOTP can’t read."
        case .zipPasswordNotEntered: "The zip’s password wasn’t entered."
        case .noExportInZip: "The zip doesn’t contain a MenuOTP Export Secrets file."
        }
    }
}

/// Something Import skipped, with where it came from and why.
public struct ImportSkip: Equatable, Sendable {
    /// The input's source, e.g. a file name.
    public var source: String
    /// The name of what was skipped within the source, when the source holds several Accounts
    /// (e.g. "GitHub (alice)" for an Account in a Google Authenticator export).
    public var name: String?
    public var reason: ImportSkipReason

    public init(source: String, name: String? = nil, reason: ImportSkipReason) {
        self.source = source
        self.name = name
        self.reason = reason
    }
}

/// What an Import did: shown to the user after every Import.
public struct ImportSummary: Equatable, Sendable {
    /// The Accounts added, in the order they were appended.
    public var added: [Account]
    public var skipped: [ImportSkip]
    /// How many of the added Accounts are Duplicates (of each other or of Accounts already in the Vault).
    public var duplicateCount: Int

    public init(added: [Account], skipped: [ImportSkip], duplicateCount: Int) {
        self.added = added
        self.skipped = skipped
        self.duplicateCount = duplicateCount
    }
}

extension Vault {
    /// Imports every Account found in `inputs`, appending them after the existing Accounts in one save.
    /// Import only ever appends: it never replaces, merges or removes an existing Account.
    /// New Accounts (from links, QR codes and Google Authenticator exports) go into `folder`; Accounts
    /// from a Backup keep their own Folders, matched to existing Folders by name or created.
    @discardableResult
    public mutating func importAccounts(from inputs: [ImportInput], at date: Date, into folder: Folder.ID? = nil) throws -> ImportSummary {
        try requireFolder(folder)
        var added: [Account] = []
        var skipped: [ImportSkip] = []
        var mergedFolders = folders
        for input in inputs {
            let result = ImportPayload.read(input, at: date)
            added += result.drafts.map { draft in
                var draft = draft
                draft.folderID = folder
                return Account(draft: draft, addedAt: date)
            }
            // Each Backup's Folder IDs are its own: map them onto this Vault's Folders.
            let (merged, mapping) = Vault.merging(result.folders, into: mergedFolders)
            mergedFolders = merged
            added += result.imported.map { account in
                var account = account
                account.folderID = account.folderID.flatMap { mapping[$0] }
                return account
            }
            skipped += result.skipped
        }

        if !added.isEmpty { try commit(accounts + added, folders: mergedFolders) }

        let duplicates = duplicateIDs
        return ImportSummary(
            added: added,
            skipped: skipped,
            duplicateCount: added.filter { duplicates.contains($0.id) }.count
        )
    }
}

/// Classifies one input and turns it into drafts, Backup Accounts and skips.
enum ImportPayload {
    struct Result {
        var drafts: [AccountDraft] = []
        var skipped: [ImportSkip] = []
        /// Accounts brought in from a Backup, keeping their fields and added dates (with new IDs).
        var imported: [Account] = []
        /// The Backup's Folders, which `imported` Accounts' Folder IDs refer to.
        var folders: [Folder] = []

        /// The whole input skipped for `reason`.
        static func skipped(_ input: ImportInput, _ reason: ImportSkipReason) -> Result {
            skipped(input.source, reason)
        }

        static func skipped(_ source: String, _ reason: ImportSkipReason) -> Result {
            Result(skipped: [ImportSkip(source: source, reason: reason)])
        }
    }

    static func read(_ input: ImportInput, at date: Date) -> Result {
        switch input.content {
        case .secretsExport(let data):
            return SecretsExport.read(data, source: input.source, at: date)
        case .backup(let data, let password):
            do {
                let contents = try Backup.open(data, password: password)
                return backupResult(contents.accounts, folders: contents.folders, source: input.source)
            } catch {
                return .skipped(input, .backup(error))
            }
        case .backupAccounts(let accounts, let folders):
            return backupResult(accounts, folders: folders, source: input.source)
        case .failed(let reason):
            return .skipped(input, reason)
        case .payload(let text):
            switch Kind(text) {
            case .otpauth:
                do {
                    return Result(drafts: [try OTPAuthURI.parse(text)])
                } catch {
                    return .skipped(input, .invalidURI(error))
                }
            case .migration:
                return GoogleAuthenticatorMigration.read(text, source: input.source)
            case .unsupported:
                return .skipped(input, .unsupportedPayload)
            }
        }
    }

    /// A Backup's Accounts under new IDs, skipping any whose digits or Period can't produce Codes.
    /// Every Period an `otpauth://` link can add is accepted, so a Backup always restores what it saved.
    private static func backupResult(_ accounts: [Account], folders: [Folder], source: String) -> Result {
        var result = Result(folders: folders)
        for account in accounts {
            if [6, 8].contains(account.digits), Period.isSupported(account.period) {
                result.imported.append(account.importedCopy)
            } else {
                result.skipped.append(ImportSkip(source: source, name: account.summaryName,
                                                 reason: .unsupportedBackupParameters))
            }
        }
        return result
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
