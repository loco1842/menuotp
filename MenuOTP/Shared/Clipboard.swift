import AppKit
import MenuOTPCore

/// Writes Codes to the general pasteboard. (Clearing after a delay arrives with Settings, ticket 09.)
@MainActor
enum Clipboard {
    static func copy(_ code: Code) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(code.value, forType: .string)
    }

    /// The clipboard's text, if it holds any (read by Paste URI).
    static func string() -> String? {
        NSPasteboard.general.string(forType: .string)
    }
}
