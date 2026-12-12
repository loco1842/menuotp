import AppKit
import MenuOTPCore
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    /// A MenuOTP Backup file (`.menuotpbackup`).
    static let menuOTPBackup = UTType(filenameExtension: Backup.fileExtension, conformingTo: .data) ?? .data
}

/// The password rule for new Backups: at least 8 characters, entered twice.
struct BackupPasswordRule {
    static let minimumLength = 8

    var password: String
    var confirmation: String

    /// Why the passwords can't be used yet, or nil when they can.
    var problem: String? {
        if password.count < Self.minimumLength { return "Use at least \(Self.minimumLength) characters." }
        if password != confirmation { return "The passwords don’t match." }
        return nil
    }
}

/// Backup…: saves the whole Vault to a password-encrypted file. The password is never stored.
struct BackupSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(ToastCenter.self) private var toasts
    @Environment(\.dismiss) private var dismiss

    @State private var password = ""
    @State private var confirmation = ""
    @State private var isSaving = false
    @State private var saveError: String?

    private var rule: BackupPasswordRule { BackupPasswordRule(password: password, confirmation: confirmation) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Back Up Vault").font(.title2.weight(.semibold))
            Text("Saves all \(model.accounts.count) Accounts to a file encrypted with a password. "
                + "Import the file with Import from files… to bring them back.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Form {
                SecureField("Password", text: $password)
                SecureField("Confirm password", text: $confirmation)
            }
            .formStyle(.columns)
            .disabled(isSaving)

            if let problem = rule.problem, !password.isEmpty || !confirmation.isEmpty {
                Text(problem).font(.caption).foregroundStyle(.secondary)
            }

            Label("If you forget this password, the Backup can’t be opened. It can’t be recovered or reset, "
                + "and MenuOTP doesn’t keep a copy. Store it somewhere safe.",
                  systemImage: "exclamationmark.triangle")
                .foregroundStyle(.orange)
                .fixedSize(horizontal: false, vertical: true)

            if let saveError {
                Label(saveError, systemImage: "xmark.octagon").foregroundStyle(.red)
            }

            HStack {
                if isSaving { ProgressView().controlSize(.small) }
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Save Backup…") { Task { await save() } }
                    .keyboardShortcut(.defaultAction)
                    .disabled(rule.problem != nil || isSaving)
            }
        }
        .padding(20)
        .frame(width: 440)
    }

    private func save() async {
        let panel = NSSavePanel()
        panel.title = "Save Backup"
        panel.prompt = "Save"
        panel.nameFieldStringValue = "MenuOTP Backup \(Date.now.formatted(.iso8601.year().month().day())).\(Backup.fileExtension)"
        panel.allowedContentTypes = [.menuOTPBackup]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }

        isSaving = true
        defer { isSaving = false }
        do {
            let data = try await model.backup(password: password)
            try data.write(to: url, options: [.atomic])
            toasts.show("Backup saved", revealing: url)
            dismiss()
        } catch {
            saveError = "Couldn’t save the Backup: \(error.localizedDescription)"
        }
    }
}

/// Import from files… with a Backup: asks for each Backup's password, re-asking after a wrong one.
/// Each Backup is decoded once, off the main actor, while checking its password; Import receives the
/// decoded Accounts and never derives the key again.
@MainActor
enum BackupPasswordPrompt {
    /// One Import input per Backup file: its decoded Accounts, or why it was skipped (unreadable,
    /// damaged, newer format, or its password prompt cancelled).
    static func inputs(forBackupsAt urls: [URL]) async -> [ImportInput] {
        var inputs: [ImportInput] = []
        for url in urls {
            let source = url.lastPathComponent
            guard let data = try? Data(contentsOf: url) else {
                inputs.append(ImportInput(source: source, failure: .backup(.corrupt)))
                continue
            }
            switch await open(source, data: data) {
            case .success(let contents):
                inputs.append(ImportInput(source: source, content: .backupAccounts(contents.accounts, folders: contents.folders)))
            case .failure(let reason):
                inputs.append(ImportInput(source: source, failure: reason))
            }
        }
        return inputs
    }

    /// Asks until the password opens the Backup, the file turns out unusable, or the user cancels.
    private static func open(_ source: String, data: Data) async -> Result<BackupContents, ImportSkipReason> {
        var message = "Enter the password this Backup was saved with."
        while true {
            let alert = NSAlert()
            alert.messageText = "Open “\(source)”"
            alert.informativeText = message
            alert.addButton(withTitle: "Import")
            alert.addButton(withTitle: "Skip")
            let field = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
            alert.accessoryView = field
            alert.window.initialFirstResponder = field
            guard alert.runModal() == .alertFirstButtonReturn else { return .failure(.backupPasswordNotEntered) }

            let password = field.stringValue
            let result = await Task.detached { () -> Result<BackupContents, BackupError> in
                do {
                    return .success(try Backup.open(data, password: password))
                } catch let error as BackupError {
                    return .failure(error)
                } catch {
                    return .failure(.corrupt)
                }
            }.value
            switch result {
            case .success(let contents):
                return .success(contents)
            case .failure(let error) where error == .emptyPassword || error == .wrongPassword:
                message = (error.errorDescription ?? "") + " Try again."
            case .failure(let error):
                return .failure(.backup(error))
            }
        }
    }
}
