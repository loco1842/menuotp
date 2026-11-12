import AppKit
import MenuOTPCore
import Observation
import SwiftUI

enum ManageTab: Hashable {
    case accounts, settings
}

/// What the popover asks the Manage window to do when it opens it.
enum ManageRequest {
    case add(AddAction)
    case edit(Account.ID)
}

/// Which Manage tab is showing, so ⌘, (Settings…) can switch to the Settings tab.
@MainActor
@Observable
final class ManageNavigation {
    var tab: ManageTab = .accounts
    /// An Add action requested from outside the window (the popover's + menu); run once, then cleared.
    var pendingAdd: AddAction?
    /// An Account to select for editing, requested from the popover; applied once, then cleared.
    var pendingEdit: Account.ID?
}

/// Owns the Manage window, created on first use and reused afterwards.
@MainActor
final class ManageWindowController {
    private let model: AppModel
    private var window: NSWindow?
    private let navigation = ManageNavigation()
    private lazy var screenScanner = ScreenScanner(
        closePopover: closePopover,
        hideManage: { [weak self] in self?.window?.orderOut(nil) },
        showManage: { [weak self] in self?.show() }
    )
    private let closePopover: () -> Void

    init(model: AppModel, closePopover: @escaping () -> Void = {}) {
        self.model = model
        self.closePopover = closePopover
    }

    /// Shows the window on `tab`, or on whichever tab it was left on.
    func show(tab: ManageTab? = nil) {
        if let tab { navigation.tab = tab }
        showWindow()
    }

    /// Shows the Accounts tab and starts an Add action there.
    func show(adding action: AddAction) {
        navigation.tab = .accounts
        showWindow()
        navigation.pendingAdd = action
    }

    /// Shows the Accounts tab with `id` selected, so its edit form is open.
    func show(editing id: Account.ID) {
        navigation.tab = .accounts
        showWindow()
        navigation.pendingEdit = id
    }

    private func showWindow() {
        let window = window ?? makeWindow()
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(
            rootView: ManageWindow().environment(model).environment(navigation).environment(screenScanner)
        ))
        window.title = "MenuOTP"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 760, height: 520))
        window.center()
        window.setFrameAutosaveName("ManageWindow")
        return window
    }
}
