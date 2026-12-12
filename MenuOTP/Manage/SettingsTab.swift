import MenuOTPAdapters
import MenuOTPCore
import SwiftUI

/// The Manage window's Settings tab: global hotkey, launch at login, close on copy, clipboard-clear delay,
/// Backup & Export, Automatic Backup.
struct SettingsTab: View {
    @State private var clearSeconds = Preferences().clipboardClearSeconds
    @State private var closeOnCopy = Preferences().closeOnCopy
    @State private var launchAtLogin = false
    @State private var requiresApproval = false
    @State private var launchError: String?

    private let loginItem = MainAppLoginItem()

    var body: some View {
        Form {
            Section {
                GlobalHotkeyRecorder("Open popover:")
            } footer: {
                Text("Opens the popover from any app.")
            }

            Section {
                Toggle("Launch at login", isOn: Binding(get: { launchAtLogin }, set: { setLaunchAtLogin($0) }))
                if requiresApproval {
                    HStack {
                        Text("Needs approval in System Settings.").foregroundStyle(.secondary)
                        Button("Open Login Items…") { MainAppLoginItem.openSystemSettings() }
                    }
                }
                if let launchError {
                    Text(launchError).foregroundStyle(.red).font(.callout)
                }
            }

            Section {
                Toggle("Close on copy", isOn: $closeOnCopy)
            } footer: {
                Text("Close the popover after clicking an Account to copy its Code.")
            }

            Section {
                Stepper(
                    "Clear clipboard after \(clearSeconds)s",
                    value: $clearSeconds,
                    in: Preferences.clipboardClearRange,
                    step: 5
                )
            } footer: {
                Text("Only if the clipboard still holds the copied Code.")
            }

            BackupExportSettings()

            AutoBackupSettings()

            UpdateSettings()
        }
        .formStyle(.grouped)
        .frame(maxWidth: 480)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onAppear(perform: refreshLaunchAtLogin)
        .onChange(of: clearSeconds) { _, seconds in Preferences().clipboardClearSeconds = seconds }
        .onChange(of: closeOnCopy) { _, close in Preferences().closeOnCopy = close }
    }

    /// Re-read the live status: the user can change it in System Settings.
    private func refreshLaunchAtLogin() {
        launchAtLogin = loginItem.isEnabled
        requiresApproval = loginItem.requiresApproval
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            try LaunchAtLogin(service: loginItem, preferences: Preferences()).setEnabled(enabled)
            launchError = nil
        } catch {
            launchError = "Couldn’t \(enabled ? "turn on" : "turn off") launch at login: \(error.localizedDescription)"
        }
        refreshLaunchAtLogin()
    }
}

/// Settings › Backup & Export: an encrypted Backup of the whole Vault, or every Account as
/// otpauth:// links in a password-protected zip (after Touch ID or the password).
private struct BackupExportSettings: View {
    @Environment(AppModel.self) private var model
    @Environment(ToastCenter.self) private var toasts
    @State private var showsBackup = false
    @State private var showsExport = false
    @State private var exportProblem: String?

    var body: some View {
        Section {
            LabeledContent {
                Button("Back Up…") { showsBackup = true }
            } label: {
                Text("Encrypted Backup")
                Text("Save the whole Vault to a password-protected file.")
            }
            LabeledContent {
                Button("Export…") {
                    Task {
                        if await ExportLinks.authenticate() {
                            showsExport = true
                        } else {
                            exportProblem = "Nothing was exported: MenuOTP couldn’t confirm it’s you."
                        }
                    }
                }
            } label: {
                Text("Export Secrets")
                Text("Save every Account as JSON (Secrets and otpauth:// links) in a password-protected zip.")
            }
        } header: {
            Text("Backup & Export")
        } footer: {
            if model.accounts.isEmpty {
                Text("Add an Account first.")
            }
        }
        .disabled(model.accounts.isEmpty)
        .sheet(isPresented: $showsBackup) {
            BackupSheet()
                .environment(model)
                .environment(toasts)
        }
        .sheet(isPresented: $showsExport) {
            ExportSheet()
                .environment(model)
                .environment(toasts)
        }
        .alert("Export Failed", isPresented: Binding(get: { exportProblem != nil }, set: { if !$0 { exportProblem = nil } })) {
            Button("OK") {}
        } message: {
            Text(exportProblem ?? "")
        }
    }
}

/// Settings › Updates: the automatic check (the app's one network request, ADR-0007) and Check Now.
private struct UpdateSettings: View {
    @Environment(Updater.self) private var updater
    @State private var checksAutomatically = Preferences().checkForUpdates

    var body: some View {
        Section {
            Toggle("Check for updates automatically", isOn: $checksAutomatically)
            LabeledContent("Version") {
                HStack(spacing: 8) {
                    Text(updater.current?.description ?? "unknown").monospacedDigit()
                    Button("Check Now") { updater.check(userInitiated: true) }
                        .disabled(updater.state == .checking)
                }
            }
        } header: {
            Text("Updates")
        } footer: {
            Text("Once a day MenuOTP asks GitHub whether a newer release exists. "
                + "Nothing about your Accounts is sent; it’s the only time MenuOTP uses the network.")
        }
        .onChange(of: checksAutomatically) { _, on in Preferences().checkForUpdates = on }
    }
}
