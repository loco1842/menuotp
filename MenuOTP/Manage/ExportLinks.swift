import AppKit
import MenuOTPCore
import UniformTypeIdentifiers

/// Export…: after the owner authenticates, saves every Account as an `otpauth://` link, one per
/// line, in a plain-text file other authenticators can import. Unlike a Backup it isn't encrypted.
@MainActor
enum ExportLinks {
    /// Returns a message to show when the export fails, or nil when it succeeded or was cancelled.
    static func run(accounts: [Account]) async -> String? {
        guard !accounts.isEmpty else { return nil }
        guard await OwnerAuthentication.confirm(reason: "export the Secrets of all your Accounts") else {
            return "Nothing was exported: MenuOTP couldn’t confirm it’s you."
        }
        let panel = NSSavePanel()
        panel.title = "Export Accounts"
        panel.message = "This file isn’t encrypted: anyone who opens it gets all your Codes. Delete it once you’ve imported it."
        panel.prompt = "Export"
        panel.nameFieldStringValue = "MenuOTP Export \(Date.now.formatted(.iso8601.year().month().day())).txt"
        panel.allowedContentTypes = [.plainText]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        do {
            try Data(OTPAuthURI.exportText(for: accounts).utf8).write(to: url, options: [.atomic])
            // Readable by this user only.
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
            return nil
        } catch {
            return "The export couldn’t be saved: \(error.localizedDescription)"
        }
    }
}
