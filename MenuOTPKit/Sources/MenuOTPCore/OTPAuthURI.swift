import Foundation

/// Parses a single `otpauth://totp/…` URI into an ``AccountDraft``.
///
/// Used by Paste URI, Scan from screen and Import, so the rejection reasons are generic.
public enum OTPAuthURI {
    public static func parse(_ text: String) throws(OTPAuthURIError) -> AccountDraft {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw .empty }
        let scheme = "otpauth://"
        guard text.lowercased().hasPrefix(scheme) else { throw .notOTPAuth }
        let rest = text.dropFirst(scheme.count)

        let (beforeQuery, query) = rest.splitOnce("?")
        let (type, path) = beforeQuery.splitOnce("/")
        switch type.lowercased() {
        case "totp": break
        case "hotp": throw .hotpUnsupported
        default: throw .notOTPAuth
        }

        var parameters: [String: String] = [:]
        for pair in (query ?? "").split(separator: "&") {
            let (key, value) = pair.splitOnce("=")
            parameters[key.lowercased()] = value.map(decodeQueryValue)
        }

        let labelPath = (path.map(String.init) ?? "").removingPercentEncoding ?? ""
        var issuer: String?
        var label: String? = labelPath
        let (prefix, remainder) = labelPath.splitOnce(":")
        if let remainder {
            issuer = String(prefix)
            label = String(remainder)
        }
        if let parameter = parameters["issuer"].nonEmpty { issuer = parameter }

        guard let secretText = parameters["secret"],
              !secretText.trimmingCharacters(in: .whitespaces).isEmpty
        else { throw .missingSecret }
        let secret: Secret
        do {
            secret = try Secret(base32: secretText)
        } catch {
            throw .invalidSecret(error)
        }

        var algorithm = Algorithm.sha1
        if let value = parameters["algorithm"] {
            guard let parsed = Algorithm(rawValue: value.uppercased()) else { throw .unsupportedAlgorithm(value) }
            algorithm = parsed
        }
        var digits = 6
        if let value = parameters["digits"] {
            guard let parsed = Int(value), [6, 8].contains(parsed) else { throw .unsupportedDigits(value) }
            digits = parsed
        }
        var period = 30
        if let value = parameters["period"] {
            guard let parsed = Int(value), parsed > 0 else { throw .invalidPeriod(value) }
            period = parsed
        }

        return AccountDraft(
            issuer: issuer.nonEmpty,
            label: label.nonEmpty,
            secret: secret,
            algorithm: algorithm,
            digits: digits,
            period: period
        )
    }

    private static func decodeQueryValue(_ value: Substring) -> String {
        let spaced = value.replacingOccurrences(of: "+", with: " ")
        return spaced.removingPercentEncoding ?? spaced
    }
}

/// Why a string couldn't be read as an `otpauth://totp/…` URI.
public enum OTPAuthURIError: Error, Equatable, Sendable, LocalizedError {
    case empty
    case notOTPAuth
    case hotpUnsupported
    case missingSecret
    case invalidSecret(SecretError)
    case unsupportedAlgorithm(String)
    case unsupportedDigits(String)
    case invalidPeriod(String)

    public var errorDescription: String? {
        switch self {
        case .empty:
            "There’s no text to read an otpauth:// link from."
        case .hotpUnsupported:
            "HOTP (counter-based) Accounts aren’t supported."
        case .unsupportedAlgorithm(let value):
            "The algorithm “\(value)” isn’t supported. Only SHA1, SHA256 and SHA512 are."
        case .unsupportedDigits(let value):
            "Codes with “\(value)” digits aren’t supported. Only 6 or 8 digits are."
        case .invalidPeriod(let value):
            "The Period “\(value)” isn’t a positive number of seconds."
        case .notOTPAuth:
            "This isn’t an otpauth:// link."
        case .missingSecret:
            "The link has no Secret."
        case .invalidSecret(let error):
            error.errorDescription
        }
    }
}

private extension StringProtocol {
    /// Splits at the first `separator`; the second half is nil when it doesn't occur.
    func splitOnce(_ separator: Character) -> (SubSequence, SubSequence?) {
        guard let index = firstIndex(of: separator) else { return (self[...], nil) }
        return (self[..<index], self[self.index(after: index)...])
    }
}
