import Foundation

/// Scan from screen: turns the QR payloads decoded from a captured screen region into the draft
/// that pre-fills the review form, or the reason there is nothing to review.
public enum ScreenScan {
    /// The first payload that parses as an `otpauth://` URI wins. When none does, the reason favours
    /// an `otpauth://` link that couldn't become an Account over a QR that isn't a link at all.
    public static func draft(fromPayloads payloads: [String]) -> Result<AccountDraft, ImportSkipReason> {
        var reason = ImportSkipReason.noQRCode
        for payload in payloads {
            do {
                return .success(try OTPAuthURI.parse(payload))
            } catch .notOTPAuth, .empty {
                if reason == .noQRCode { reason = .unsupportedPayload }
            } catch {
                if case .invalidURI = reason { continue }
                reason = .invalidURI(error)
            }
        }
        return .failure(reason)
    }
}
