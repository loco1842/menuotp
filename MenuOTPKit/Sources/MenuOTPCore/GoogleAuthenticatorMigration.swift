import Foundation

/// Reads a Google Authenticator export, `otpauth-migration://offline?data=…`, into drafts and skipped entries.
///
/// `data` is a Base64 protobuf `MigrationPayload` (field numbers below). Exports carry no Period,
/// so every Account gets 30 seconds, which is all Google Authenticator exports. A multi-QR export is
/// several independent payloads; each is read on its own.
enum GoogleAuthenticatorMigration {
    static func read(_ text: String, source: String) -> ImportPayload.Result {
        guard let bytes = payloadBytes(text), let entries = try? Self.entries(of: bytes) else {
            return ImportPayload.Result(skipped: [ImportSkippedEntry(source: source, reason: .malformedMigration)])
        }

        var result = ImportPayload.Result()
        for entry in entries {
            switch entry.draft() {
            case .success(let draft):
                result.drafts.append(draft)
            case .failure(let reason):
                result.skipped.append(ImportSkippedEntry(source: source, entry: entry.summaryName, reason: reason))
            }
        }
        return result
    }

    /// The `otp_parameters` (field 1) of a `MigrationPayload`; version and batch fields are ignored.
    private static func entries(of bytes: [UInt8]) throws(ProtobufReader.Malformed) -> [Entry] {
        var entries: [Entry] = []
        for field in try ProtobufReader.fields(of: bytes) where field.number == 1 {
            guard case .bytes(_, let value) = field else { throw ProtobufReader.Malformed() }
            entries.append(try Entry(value))
        }
        return entries
    }

    /// The protobuf bytes in the `data` parameter: standard or URL-safe Base64, padding optional.
    private static func payloadBytes(_ text: String) -> [UInt8]? {
        // URLComponents percent-decodes but, unlike form decoding, leaves a raw `+` alone.
        guard let components = URLComponents(string: text.trimmingCharacters(in: .whitespacesAndNewlines)),
              let data = components.queryItems?.first(where: { $0.name == "data" })?.value,
              !data.isEmpty
        else { return nil }
        var base64 = data.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while base64.count % 4 != 0 { base64.append("=") }
        return Data(base64Encoded: base64).map(Array.init)
    }

    /// One `OtpParameters` message.
    private struct Entry {
        var secret: [UInt8] = []
        var name = ""
        var issuer = ""
        var algorithm: UInt64 = 0
        var digits: UInt64 = 0
        var type: UInt64 = 0

        init(_ bytes: [UInt8]) throws(ProtobufReader.Malformed) {
            for field in try ProtobufReader.fields(of: bytes) {
                switch field {
                case .bytes(1, let value): secret = value
                case .bytes(2, let value): name = try Self.string(value)
                case .bytes(3, let value): issuer = try Self.string(value)
                case .varint(4, let value): algorithm = value
                case .varint(5, let value): digits = value
                case .varint(6, let value): type = value
                case .bytes(1...6, _), .varint(1...6, _), .fixed(1...6): throw ProtobufReader.Malformed()
                default: break // counter (7), unique_id (8) and anything newer
                }
            }
        }

        private static func string(_ bytes: [UInt8]) throws(ProtobufReader.Malformed) -> String {
            guard let string = String(bytes: bytes, encoding: .utf8) else { throw ProtobufReader.Malformed() }
            return string
        }

        /// Issuer and Label the way `otpauth://` URIs split them: an `Issuer:` prefix on the name,
        /// overridden by the issuer field when that is set.
        var issuerAndLabel: (issuer: String?, label: String?) {
            var issuer: String?
            var label = name
            if let colon = name.firstIndex(of: ":") {
                issuer = String(name[..<colon])
                label = String(name[name.index(after: colon)...])
            }
            if let field = Self.nonEmpty(self.issuer) { issuer = field }
            return (issuer.flatMap(Self.nonEmpty), Self.nonEmpty(label))
        }

        private static func nonEmpty(_ text: String) -> String? {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }

        /// How the summary names a skipped entry: "Issuer (Label)", or whichever of the two exists.
        var summaryName: String? {
            switch issuerAndLabel {
            case (let issuer?, let label?): "\(issuer) (\(label))"
            case (let issuer?, nil): issuer
            case (nil, let label?): label
            case (nil, nil): nil
            }
        }

        func draft() -> Result<AccountDraft, ImportSkipReason> {
            switch type {
            case 2: break
            case 1: return .failure(.hotpAccount)
            default: return .failure(.unknownOTPType)
            }
            let algorithm: Algorithm
            switch self.algorithm {
            case 0, 1: algorithm = .sha1
            case 2: algorithm = .sha256
            case 3: algorithm = .sha512
            default: return .failure(.unsupportedMigrationParameters)
            }
            let digits: Int
            switch self.digits {
            case 0, 1: digits = 6
            case 2: digits = 8
            default: return .failure(.unsupportedMigrationParameters)
            }
            guard !secret.isEmpty else { return .failure(.emptySecret) }
            let (issuer, label) = issuerAndLabel
            return .success(AccountDraft(
                issuer: issuer,
                label: label,
                secret: Secret(bytes: Data(secret)),
                algorithm: algorithm,
                digits: digits,
                period: 30
            ))
        }
    }
}
