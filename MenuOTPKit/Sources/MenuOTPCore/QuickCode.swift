import Foundation

/// A throwaway Account for showing Codes from a pasted Secret without adding it to the Vault.
public enum QuickCode {
    /// Reads `text` as an `otpauth://` link (its own parameters win) or as a Base32 Secret
    /// (using `algorithm`, `digits` and `period`). Throws ``SecretError`` or ``OTPAuthURIError``.
    public static func account(
        from text: String,
        algorithm: Algorithm = .sha1,
        digits: Int = 6,
        period: Int = 30
    ) throws -> Account {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let draft: AccountDraft
        if trimmed.lowercased().hasPrefix("otpauth://") {
            draft = try OTPAuthURI.parse(trimmed)
        } else {
            draft = AccountDraft(secret: try Secret(base32: trimmed), algorithm: algorithm, digits: digits, period: period)
        }
        return Account(
            issuer: draft.issuer, label: draft.label, secret: draft.secret,
            algorithm: draft.algorithm, digits: draft.digits, period: draft.period,
            addedAt: Date(timeIntervalSince1970: 0)
        )
    }
}
