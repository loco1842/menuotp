import Foundation

/// A Link as typed into a form: trimmed, with `https://` assumed when no scheme is given.
struct LinkText {
    /// The typed text without surrounding whitespace.
    let text: String

    init(_ typed: String) {
        text = typed.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The Link, or nil when the field is empty or isn't a web address.
    var url: URL? {
        guard !text.isEmpty else { return nil }
        if let url = URL(string: text), url.scheme != nil { return url }
        return URL(string: "https://" + text)
    }

    /// Why the text can't be used as a Link, or nil when it can (an empty field is fine).
    var problem: String? {
        !text.isEmpty && url == nil ? "This doesn’t look like a web address." : nil
    }
}
