import Foundation

/// The HMAC algorithm an Account's Codes are generated with.
public enum Algorithm: String, Hashable, Sendable, Codable, CaseIterable {
    case sha1 = "SHA1"
    case sha256 = "SHA256"
    case sha512 = "SHA512"

    public var displayName: String {
        switch self {
        case .sha1: "SHA-1"
        case .sha256: "SHA-256"
        case .sha512: "SHA-512"
        }
    }
}

/// One stored TOTP credential.
public struct Account: Identifiable, Hashable, Sendable, Codable {
    public let id: UUID
    public var issuer: String?
    public var label: String?
    public var displayName: String?
    public var link: URL?
    /// The Folder the Account is filed in, or nil for none (ADR-0006).
    public var folderID: Folder.ID?
    public let secret: Secret
    public let algorithm: Algorithm
    public let digits: Int
    public let period: Int
    public let addedAt: Date

    public init(
        id: UUID = UUID(),
        issuer: String? = nil,
        label: String? = nil,
        displayName: String? = nil,
        link: URL? = nil,
        secret: Secret,
        algorithm: Algorithm = .sha1,
        digits: Int = 6,
        period: Int = 30,
        folderID: Folder.ID? = nil,
        addedAt: Date
    ) {
        self.id = id
        self.issuer = issuer
        self.label = label
        self.displayName = displayName
        self.link = link
        self.secret = secret
        self.algorithm = algorithm
        self.digits = digits
        self.period = period
        self.folderID = folderID
        self.addedAt = addedAt
    }

    /// Display Name, then Issuer, then Label (ignoring empty values).
    public var mainLine: String {
        displayName.nonEmpty ?? issuer.nonEmpty ?? label.nonEmpty ?? ""
    }

    /// The Label, when it differs from the main line.
    public var secondLine: String? {
        guard let label = label.nonEmpty, label != mainLine else { return nil }
        return label
    }
}

extension String {
    /// The text trimmed of whitespace and newlines, or nil when nothing is left.
    public var nonEmpty: String? {
        let value = trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }
}

extension Optional where Wrapped == String {
    /// The text trimmed of whitespace and newlines, or nil when it's nil or nothing is left.
    public var nonEmpty: String? { self?.nonEmpty }
}
