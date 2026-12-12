import CryptoKit
import Foundation

/// The one-time number an Account produces for one Period, plus how long it stays valid.
public struct Code: Hashable, Sendable {
    /// The digits with no separator, as they should be copied.
    public let value: String
    /// Whole seconds left in the Period, in `1...period`.
    public let secondsRemaining: Int
    public let period: Int

    /// `123 456` for 6 digits, `1234 5678` for 8.
    public var grouped: String {
        let half = value.count / 2
        return String(value.prefix(half)) + " " + String(value.dropFirst(half))
    }

    /// True in the last 5 seconds of the Period.
    public var isExpiringSoon: Bool { secondsRemaining <= 5 }
}

/// Period arithmetic shared by every Account and the popover's shared ring (T0 = 0).
public enum Period {
    /// The Period most Accounts use; the popover header's ring and the menubar icon count it down.
    public static let shared = 30

    /// Whether an Account may have this Period: any positive number of seconds. Adding (`otpauth://`)
    /// and restoring a Backup share this rule, so whatever the Vault holds restores from its Backup.
    public static func isSupported(_ period: Int) -> Bool { period >= 1 }

    /// Whole seconds left in the current Period at `date`, in `1...period`.
    /// A Period below 1 second (only from a damaged Vault) counts as 1 second rather than trapping.
    public static func secondsRemaining(period: Int, at date: Date) -> Int {
        let period = max(1, period)
        let periodSeconds = Double(period)
        let time = date.timeIntervalSince1970
        let elapsed = time - Double(counter(period: period, at: date)) * periodSeconds
        return max(1, min(period, Int((periodSeconds - elapsed).rounded(.up))))
    }

    static func counter(period: Int, at date: Date) -> UInt64 {
        UInt64(max(0, (date.timeIntervalSince1970 / Double(max(1, period))).rounded(.down)))
    }
}

extension Account {
    /// The Code at `date` (RFC 6238, T0 = 0). The core never reads the clock; callers pass the time in.
    public func code(at date: Date) -> Code {
        let counter = Period.counter(period: period, at: date)
        let remaining = Period.secondsRemaining(period: period, at: date)

        var bigEndian = counter.bigEndian
        let message = Data(bytes: &bigEndian, count: MemoryLayout<UInt64>.size)
        let key = SymmetricKey(data: secret.bytes)
        let mac: Data = switch algorithm {
        case .sha1: Data(HMAC<Insecure.SHA1>.authenticationCode(for: message, using: key))
        case .sha256: Data(HMAC<SHA256>.authenticationCode(for: message, using: key))
        case .sha512: Data(HMAC<SHA512>.authenticationCode(for: message, using: key))
        }

        // RFC 4226 dynamic truncation.
        let offset = Int(mac[mac.count - 1] & 0x0f)
        let binary = (UInt32(mac[offset] & 0x7f) << 24)
            | (UInt32(mac[offset + 1]) << 16)
            | (UInt32(mac[offset + 2]) << 8)
            | UInt32(mac[offset + 3])
        // Import only lets 6 or 8 through; clamping keeps a damaged Vault from trapping here.
        let digits = min(max(digits, 1), 9)
        var modulus: UInt32 = 1
        for _ in 0..<digits { modulus *= 10 }
        let number = String(binary % modulus)
        let padded = String(repeating: "0", count: max(0, digits - number.count)) + number

        return Code(value: padded, secondsRemaining: remaining, period: max(1, period))
    }
}
