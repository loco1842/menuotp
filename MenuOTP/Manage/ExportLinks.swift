import AppKit
import MenuOTPCore
import SwiftUI
import UniformTypeIdentifiers

/// Export Secrets: after the owner authenticates, saves every Account (plain Secret, `otpauth://` link,
/// names, Folder, Link, parameters) as a JSON file inside a zip encrypted with a password (AES-256),
/// so the Secrets never sit on disk in plain text. Import from files… reads the zip or the JSON back.
@MainActor
enum ExportLinks {
    /// True when the owner confirmed it's them (Touch ID, Apple Watch or the login password).
    static func authenticate() async -> Bool {
        await OwnerAuthentication.confirm(reason: "export the Secrets of all your Accounts")
    }

    /// Asks where to save, then writes the encrypted zip. Returns a message when saving fails;
    /// nil when it succeeded or the save panel was cancelled.
    static func save(accounts: [Account], folders: [Folder], password: String) -> ExportOutcome {
        let day = Date.now.formatted(.iso8601.year().month().day())
        let panel = NSSavePanel()
        panel.title = "Export Secrets"
        panel.message = "The zip is encrypted with your password. Open it with Keka, The Unarchiver or 7-Zip."
        panel.prompt = "Export"
        panel.nameFieldStringValue = "MenuOTP Export \(day).zip"
        panel.allowedContentTypes = [.zip]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return .cancelled }
        do {
            let zip = try EncryptedZip.archive(
                fileName: "MenuOTP Export \(day).\(SecretsExport.fileExtension)",
                contents: try SecretsExport.encode(accounts, folders: folders, exportedAt: .now),
                password: password,
                modified: .now
            )
            try writeOwnerOnly(zip, to: url)
            return .saved(url)
        } catch {
            return .failed("The export couldn’t be saved: \(error.localizedDescription)")
        }
    }

    enum ExportOutcome: Equatable {
        case saved(URL)
        case cancelled
        case failed(String)
    }

    /// Writes `data` to a file readable by this user only from the start (an atomic write would
    /// publish it with default permissions before a chmod). A failed write removes the file.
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

/// Export Secrets: asks for the zip's password twice, then saves the encrypted zip.
struct ExportSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(ToastCenter.self) private var toasts
    @Environment(\.dismiss) private var dismiss

    @State private var password = ""
    @State private var confirmation = ""
    @State private var saveError: String?

    private var rule: BackupPasswordRule { BackupPasswordRule(password: password, confirmation: confirmation) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Export Secrets").font(.title2.weight(.semibold))
            Text("Saves all \(model.accounts.count) Accounts as a JSON file (each with its plain Secret, "
                + "otpauth:// link, names, Folder and parameters) inside a zip encrypted with this password "
                + "(AES-256). Import from files… reads it back. To open it yourself, use Keka, The Unarchiver "
                + "or 7-Zip; Finder’s Archive Utility can’t.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Form {
                SecureField("Password", text: $password)
                SecureField("Confirm password", text: $confirmation)
            }
            .formStyle(.columns)

            if let problem = rule.problem, !password.isEmpty || !confirmation.isEmpty {
                Text(problem).font(.caption).foregroundStyle(.secondary)
            }

            Label("Once unzipped, the JSON file isn’t encrypted: anyone who opens it gets all your Codes. "
                + "Delete it once you’ve imported it.",
                  systemImage: "exclamationmark.triangle")
                .foregroundStyle(.orange)
                .fixedSize(horizontal: false, vertical: true)

            if let saveError {
                Label(saveError, systemImage: "xmark.octagon").foregroundStyle(.red)
            }

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Save Zip…") {
                    switch ExportLinks.save(accounts: model.accounts, folders: model.folders, password: password) {
                    case .saved(let url):
                        let count = model.accounts.count
                        toasts.show("Exported \(count) \(count == 1 ? "Account" : "Accounts")", revealing: url)
                        dismiss()
                    case .cancelled: break
                    case .failed(let message): saveError = message
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(rule.problem != nil)
            }
        }
        .padding(20)
        .frame(width: 440)
    }
}
