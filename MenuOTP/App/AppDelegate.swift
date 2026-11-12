import AppKit
import MenuOTPAdapters

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()
    private(set) lazy var manageWindow: ManageWindowController = ManageWindowController(model: model) { [weak self] in
        self?.statusItem.close()
    }
    private(set) lazy var statusItem: StatusItemController = StatusItemController(model: model) { [weak self] in
        self?.manageWindow.show()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem.install()
        GlobalHotkey.onOpenPopover { [weak self] in self?.statusItem.show() }
    }
}
