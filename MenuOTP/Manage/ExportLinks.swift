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
            try writeOwnerOnly(Data(OTPAuthURI.exportText(for: accounts).utf8), to: url)
            return nil
        } catch {
            return "The export couldn’t be saved: \(error.localizedDescription)"
        }
    }

    /// Writes `data` to a file readable by this user only from the moment it holds any Secret
    /// (an atomic write would publish it with default permissions before a chmod). A failed write
    /// removes the file rather than leave part of the plaintext behind.
    private static func writeOwnerOnly(_ data: Data, to url: URL) throws {
        let descriptor = open(url.path, O_WRONLY | O_CREAT | O_TRUNC | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard descriptor >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        do {
            // An existing file chosen in the save panel keeps its old mode; tighten it before writing.
            guard fchmod(descriptor, 0o600) == 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
            try handle.write(contentsOf: data)
            try handle.close()
        } catch {
            try? handle.close()
            try? FileManager.default.removeItem(at: url)
            throw error
        }
    }
}
