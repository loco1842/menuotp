import Foundation

/// Export Secrets' JSON document: every Account with everything MenuOTP knows about it, including
/// the plain Base32 Secret and the `otpauth://` link other authenticators read. Import reads it back.
///
/// ```json
/// { "format": "menuotp-secrets", "version": 1, "exportedAt": "2026-12-12T09:40:00Z",
///   "folders": [{ "name": "Work" }],
///   "accounts": [{ "issuer": "GitHub", "label": "alice", "displayName": null, "link": null,
///                  "folder": "Work", "secret": "JBSWY3DPEHPK3PXP",
///                  "otpauth": "otpauth://totp/GitHub:alice?secret=…", "algorithm": "SHA1",
///                  "digits": 6, "period": 30, "addedAt": "2026-11-12T14:07:16Z" }] }
/// ```
public enum SecretsExport {
    public static let format = "menuotp-secrets"
    public static let currentVersion = 1
    public static let fileExtension = "json"

    struct Document: Codable {
        var format: String
        var version: Int
        var exportedAt: Date?
        var folders: [FolderEntry]?
        var accounts: [Entry]
    }

    struct FolderEntry: Codable {
        var name: String
    }

    struct Entry: Codable {
        var issuer: String?
        var label: String?
        var displayName: String?
        var link: String?
        var folder: String?
        var secret: String?
        var otpauth: String?
        var algorithm: String?
        var digits: Int?
        var period: Int?
        var addedAt: Date?

        // Nulls are written out, so every field is visible to someone reading the file.
        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(issuer, forKey: .issuer)
            try container.encode(label, forKey: .label)
            try container.encode(displayName, forKey: .displayName)
            try container.encode(link, forKey: .link)
            try container.encode(folder, forKey: .folder)
            try container.encode(secret, forKey: .secret)
            try container.encode(otpauth, forKey: .otpauth)
            try container.encode(algorithm, forKey: .algorithm)
            try container.encode(digits, forKey: .digits)
            try container.encode(period, forKey: .period)
            try container.encode(addedAt, forKey: .addedAt)
        }
    }

    /// The JSON for `accounts` (in order) and `folders`, pretty-printed for reading.
    public static func encode(_ accounts: [Account], folders: [Folder], exportedAt date: Date) throws -> Data {
        let names = Dictionary(folders.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        let document = Document(
            format: format,
            version: currentVersion,
            exportedAt: date,
            folders: folders.map { FolderEntry(name: $0.name) },
            accounts: accounts.map { account in
                Entry(
                    issuer: account.issuer,
                    label: account.label,
                    displayName: account.displayName,
                    link: account.link?.absoluteString,
                    folder: account.folderID.flatMap { names[$0] },
                    secret: account.secret.base32,
                    otpauth: OTPAuthURI.string(for: account),
                    algorithm: account.algorithm.rawValue,
                    digits: account.digits,
                    period: account.period,
                    addedAt: account.addedAt
                )
            }
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(document)
    }

    /// Whether `data` looks like this format (so Import can tell it from other JSON).
    public static func isExport(_ data: Data) -> Bool {
        struct Header: Decodable { var format: String? }
        return (try? JSONDecoder().decode(Header.self, from: data))?.format == format
    }

    /// Reads an export into Accounts (with Folders by name) and the entries that can't be used.
    static func read(_ data: Data, source: String, at date: Date) -> ImportPayload.Result {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let document = try? decoder.decode(Document.self, from: data), document.format == format else {
            return .skipped(source, .malformedSecretsExport)
        }
        guard document.version <= currentVersion else { return .skipped(source, .unsupportedSecretsExportVersion(document.version)) }

        // Folders by name; the export's own folder list keeps their order, entries can add more.
        var folders: [Folder] = []
        func folderID(named name: String?) -> Folder.ID? {
            guard let name = name.nonEmpty else { return nil }
            if let existing = folders.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
                return existing.id
            }
            let folder = Folder(name: name)
            folders.append(folder)
            return folder.id
        }
        for folder in document.folders ?? [] { _ = folderID(named: folder.name) }

        var result = ImportPayload.Result()
        for entry in document.accounts {
            switch account(from: entry, importedAt: date) {
            case .success(var account):
                account.folderID = folderID(named: entry.folder)
                result.imported.append(account)
            case .failure(let reason):
                result.skipped.append(ImportSkip(source: source, name: entry.summaryName, reason: reason))
            }
        }
        result.folders = folders
        return result
    }

    /// The Account an entry describes. The `secret` and explicit parameters win; the `otpauth` link
    /// fills in anything missing (so a hand-edited file with only links still imports).
    private static func account(from entry: Entry, importedAt date: Date) -> Result<Account, ImportSkipReason> {
        var fromLink: AccountDraft?
        if let link = entry.otpauth.nonEmpty {
            do { fromLink = try OTPAuthURI.parse(link) } catch {
                if entry.secret.nonEmpty == nil { return .failure(.invalidURI(error)) }
            }
        }

        let secret: Secret
        if let text = entry.secret.nonEmpty {
            do { secret = try Secret(base32: text) } catch { return .failure(.invalidURI(.invalidSecret(error))) }
        } else if let linked = fromLink?.secret {
            secret = linked
        } else {
            return .failure(.invalidURI(.missingSecret))
        }

        let algorithm: Algorithm
        if let name = entry.algorithm.nonEmpty {
            guard let parsed = Algorithm(rawValue: name.uppercased().replacingOccurrences(of: "-", with: ""))
            else { return .failure(.invalidURI(.unsupportedAlgorithm(name))) }
            algorithm = parsed
        } else {
            algorithm = fromLink?.algorithm ?? .sha1
        }
        let digits = entry.digits ?? fromLink?.digits ?? 6
        guard [6, 8].contains(digits) else { return .failure(.invalidURI(.unsupportedDigits(String(digits)))) }
        let period = entry.period ?? fromLink?.period ?? 30
        guard Period.isSupported(period) else { return .failure(.invalidURI(.invalidPeriod(String(period)))) }

        let link = entry.link.nonEmpty.flatMap(URL.init(string:))
        return .success(Account(
            issuer: entry.issuer.nonEmpty ?? fromLink?.issuer,
            label: entry.label.nonEmpty ?? fromLink?.label,
            displayName: entry.displayName.nonEmpty,
            link: link,
            secret: secret,
            algorithm: algorithm,
            digits: digits,
            period: period,
            addedAt: entry.addedAt ?? date
        ))
    }
}

private extension SecretsExport.Entry {
    /// "Issuer (Label)" or whichever exists, for the import summary.
    var summaryName: String? {
        switch (issuer.nonEmpty ?? displayName.nonEmpty, label.nonEmpty) {
        case (let main?, let label?): "\(main) (\(label))"
        case (let main?, nil): main
        case (nil, let label?): label
        case (nil, nil): nil
        }
    }
}
