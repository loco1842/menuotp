import Foundation

extension Vault {
    /// The Accounts whose Display Name, Issuer or Label contains `query`, ignoring case, in Vault order.
    /// A blank query matches every Account.
    public func accounts(matching query: String) -> [Account] {
        accounts.matching(query)
    }
}

extension Array where Element == Account {
    /// Filters by Display Name, Issuer or Label, ignoring case and keeping order. A blank query keeps everything.
    public func matching(_ query: String) -> [Account] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return self }
        return filter { account in
            [account.displayName, account.issuer, account.label].contains { field in
                field?.localizedCaseInsensitiveContains(needle) ?? false
            }
        }
    }
}

extension Array where Element: Equatable {
    /// The element `offset` places away from `current`, clamped to the ends.
    /// If `current` isn't in the list, the first element is selected.
    public func selection(movingFrom current: Element?, by offset: Int) -> Element? {
        guard let current, let index = firstIndex(of: current) else { return first }
        return self[Swift.min(Swift.max(index + offset, 0), count - 1)]
    }
}
