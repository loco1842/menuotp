import Foundation

/// The shared key from which an Account's Codes are derived, held as raw bytes.
///
/// `description` is masked so a Secret never leaks into logs by accident.
public struct Secret: Hashable, Sendable, Codable, CustomStringConvertible {
    public let bytes: Data

    public init(bytes: Data) {
        self.bytes = bytes
    }

    /// Parses Base32 (RFC 4648) as sites show it: any case, spaces allowed, padding optional.
    public init(base32 text: String) throws(SecretError) {
        var cleaned = text.uppercased().filter { !$0.isWhitespace }
        while cleaned.hasSuffix("=") { cleaned.removeLast() }
        guard !cleaned.isEmpty else { throw .empty }

        var output = Data()
        output.reserveCapacity(cleaned.count * 5 / 8)
        var buffer: UInt32 = 0
        var bitCount = 0
        for character in cleaned {
            guard let value = Self.alphabet[character] else { throw .invalidCharacter(character) }
            buffer = (buffer << 5) | UInt32(value)
            bitCount += 5
            if bitCount >= 8 {
                bitCount -= 8
                output.append(UInt8(truncatingIfNeeded: buffer >> UInt32(bitCount)))
            }
        }
        // Valid Base32 groups end after 2, 4, 5 or 7 characters (mod 8).
        guard ![1, 3, 6].contains(cleaned.count % 8) else { throw .invalidLength }
        self.bytes = output
    }

    public var description: String { "Secret(\(bytes.count) bytes)" }

    /// The Secret as unpadded uppercase Base32, e.g. to pre-fill the review form.
    public var base32: String {
        let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567")
        var output = ""
        var buffer: UInt32 = 0
        var bitCount = 0
        for byte in bytes {
            buffer = (buffer << 8) | UInt32(byte)
            bitCount += 8
            while bitCount >= 5 {
                bitCount -= 5
                output.append(alphabet[Int((buffer >> UInt32(bitCount)) & 0x1F)])
            }
        }
        if bitCount > 0 {
            output.append(alphabet[Int((buffer << UInt32(5 - bitCount)) & 0x1F)])
        }
        return output
    }

    private static let alphabet: [Character: UInt8] = {
        var map: [Character: UInt8] = [:]
        for (index, character) in "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567".enumerated() {
            map[character] = UInt8(index)
        }
        return map
    }()
}

public enum SecretError: Error, Equatable, Sendable, LocalizedError {
    case empty
    case invalidCharacter(Character)
    case invalidLength

    public var errorDescription: String? {
        switch self {
        case .empty:
            "Enter the Secret shown by the site."
        case .invalidCharacter(let character):
            "“\(character)” isn’t valid Base32. Only the letters A–Z and the digits 2–7 are allowed."
        case .invalidLength:
            "This Secret has the wrong length. Check that it was copied completely."
        }
    }
}
