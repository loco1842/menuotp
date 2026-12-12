import Foundation

/// An Account that hasn't been added to the Vault yet: what a form, a URI or an import produces.
public struct AccountDraft: Hashable, Sendable {
    public var issuer: String?
    public var label: String?
    public var displayName: String?
    public var link: URL?
    public var secret: Secret
    public var algorithm: Algorithm
    public var digits: Int
    public var period: Int
    /// The Folder the new Account goes into, or nil for none.
    public var folderID: Folder.ID?

    public init(
        issuer: String? = nil,
        label: String? = nil,
        displayName: String? = nil,
        link: URL? = nil,
        secret: Secret,
        algorithm: Algorithm = .sha1,
        digits: Int = 6,
        period: Int = 30,
        folderID: Folder.ID? = nil
    ) {
        self.issuer = issuer
        self.label = label
        self.displayName = displayName
        self.link = link
        self.secret = secret
        self.algorithm = algorithm
        self.digits = digits
        self.period = period
        self.folderID = folderID
    }
}
