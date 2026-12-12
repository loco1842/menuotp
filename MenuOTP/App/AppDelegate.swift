import AppKit
import MenuOTPAdapters
import MenuOTPCore
import os

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    #if DEBUG
    let model = DemoMode.isOn ? AppModel(store: DemoMode.store()) : AppModel()
    #else
    let model = AppModel()
    #endif
    private(set) lazy var autoBackup = AutoBackupController(model: model)
    /// The one network request: GitHub's latest release (ADR-0007).
    let updater = Updater()
    private lazy var updateWindow = UpdateWindowController(updater: updater)
    private(set) lazy var manageWindow: ManageWindowController = ManageWindowController(
        model: model, autoBackup: autoBackup, updater: updater
    ) { [weak self] in
        self?.statusItem.close()
    }
    private(set) lazy var statusItem: StatusItemController = StatusItemController(model: model) { [weak self] action in
        guard let self else { return }
        if let action { self.manageWindow.show(action) } else { self.manageWindow.show() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem.install()
        #if DEBUG
        // The README demo: made-up Accounts, nothing started in the background (scripts/make-demo.sh).
        if DemoMode.isOn {
            DemoMode.run(model: model, statusItem: statusItem, manage: manageWindow)
            return
        }
        #endif
        statusItem.checkForUpdates = { [weak self] in self?.updater.check(userInitiated: true) }
        updater.show = { [weak self] activating in self?.updateWindow.show(activating: activating) }
        updater.start()
        GlobalHotkey.onOpenPopover { [weak self] in self?.statusItem.show() }
        applyLaunchAtLoginDefault()
        autoBackup.start()
    }

    /// Quitting before the clear delay must not leave a Code on the clipboard.
    func applicationWillTerminate(_ notification: Notification) {
        Clipboard.clearIfStillOurs()
        model.savePendingEdit()
        autoBackup.flushOnQuit()
    }

    /// Launch at login is on by default: registered on first launch only, so a later opt-out sticks.
    private func applyLaunchAtLoginDefault() {
        do {
            try LaunchAtLogin(service: MainAppLoginItem(), preferences: Preferences()).applyDefaultOnFirstLaunch()
        } catch {
            Logger(subsystem: "dev.loco.menuotp", category: "launch-at-login")
                .error("Couldn’t register the login item: \(error.localizedDescription, privacy: .public)")
        }
    }
}
