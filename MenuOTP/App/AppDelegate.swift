import AppKit
import MenuOTPAdapters
import MenuOTPCore
import os

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()
    private(set) lazy var manageWindow: ManageWindowController = ManageWindowController(model: model) { [weak self] in
        self?.statusItem.close()
    }
    private(set) lazy var statusItem: StatusItemController = StatusItemController(model: model) { [weak self] action in
        guard let self else { return }
        switch action {
        case .add(let addAction): self.manageWindow.show(adding: addAction)
        case .edit(let id): self.manageWindow.show(editing: id)
        case nil: self.manageWindow.show()
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem.install()
        GlobalHotkey.onOpenPopover { [weak self] in self?.statusItem.show() }
        applyLaunchAtLoginDefault()
    }

    /// Quitting before the clear delay must not leave a Code on the clipboard.
    func applicationWillTerminate(_ notification: Notification) {
        Clipboard.clearIfStillOurs()
        model.savePendingEdit()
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
