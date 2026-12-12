import MenuOTPAdapters
import MenuOTPCore
import SwiftUI

/// The Manage window's Settings tab: global hotkey, launch at login, close on copy, clipboard-clear delay,
/// Automatic Backup.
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
                Toggle("Launch at login", isOn: Binding(get: { launchAtLogin }, set: setLaunchAtLogin))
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

            AutoBackupSettings()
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
