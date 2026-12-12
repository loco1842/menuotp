import AppKit
import MenuOTPCore
import SwiftUI

/// Settings › Automatic Backup: on/off, folder, last run, Back Up Now and Change Password.
struct AutoBackupSettings: View {
    @Environment(AutoBackupController.self) private var autoBackup
    @State private var passwordRequest: PasswordRequest?

    private enum PasswordRequest: Identifiable {
        case turnOn, change
        var id: Self { self }
    }

    var body: some View {
        Section {
            Toggle("Back up automatically", isOn: Binding(
                get: { autoBackup.isEnabled },
                set: { on in if on { passwordRequest = .turnOn } else { autoBackup.disable() } }
            ))
            if autoBackup.isEnabled {
                LabeledContent("Folder") {
                    HStack(spacing: 8) {
                        Text(autoBackup.folder.path(percentEncoded: false).replacingOccurrences(of: NSHomeDirectory(), with: "~"))
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .help(autoBackup.folder.path(percentEncoded: false))
                        Button("Choose…") { chooseFolder() }
                        Button {
                            NSWorkspace.shared.activateFileViewerSelecting([autoBackup.folder])
                        } label: {
                            Image(systemName: "folder")
                        }
                        .buttonStyle(.borderless)
                        .help("Show in Finder")
                    }
                }
                LabeledContent("Last backup") {
                    HStack(spacing: 8) {
                        if autoBackup.isRunning {
                            ProgressView().controlSize(.small)
                        }
                        Text(autoBackup.lastBackupAt.map { $0.formatted(date: .abbreviated, time: .shortened) } ?? "Not yet")
                    }
                }
                if let problem = autoBackup.problem {
                    Text(problem).font(.callout).foregroundStyle(.red)
                }
                HStack {
                    Button("Back Up Now") { Task { await autoBackup.backUpNow() } }
                        .disabled(autoBackup.isRunning)
                    Button("Change Password…") { passwordRequest = .change }
                }
            }
        } header: {
            Text("Automatic Backup")
        } footer: {
            Text("Saves an encrypted Backup after each change and at least once a day, keeping the newest \(AutoBackup.keepCount). "
                + "Restore one with Add › Import from Files….")
        }
        .sheet(item: $passwordRequest) { request in
            AutoBackupPasswordSheet(isTurningOn: request == .turnOn) { password in
                switch request {
                case .turnOn: try autoBackup.enable(password: password, folder: autoBackup.folder)
                case .change: try autoBackup.changePassword(password)
                }
            }
        }
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.title = "Choose a Folder for Automatic Backups"
        panel.prompt = "Choose"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.directoryURL = autoBackup.folder
        guard panel.runModal() == .OK, let url = panel.url else { return }
        autoBackup.changeFolder(url)
    }
}

/// Asks for the Automatic Backup password twice. It's stored in the Keychain so backups run unattended.
private struct AutoBackupPasswordSheet: View {
    let isTurningOn: Bool
    let onSave: (String) throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var password = ""
    @State private var confirmation = ""
    @State private var saveError: String?

    private var rule: BackupPasswordRule { BackupPasswordRule(password: password, confirmation: confirmation) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(isTurningOn ? "Turn On Automatic Backup" : "Change Backup Password").font(.title2.weight(.semibold))
            Text(isTurningOn
                 ? "Automatic Backups are encrypted with this password. MenuOTP keeps it in your Keychain so it can back up without asking."
                 : "New Automatic Backups use this password. Older ones still open with the password they were made with.")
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

            Label("You’ll need this password to restore a Backup, including on another Mac. Store it somewhere safe.",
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
                Button(isTurningOn ? "Turn On" : "Change") {
                    do {
                        try onSave(password)
                        dismiss()
                    } catch {
                        saveError = "Couldn’t store the password in the Keychain: \(error.localizedDescription)"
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
