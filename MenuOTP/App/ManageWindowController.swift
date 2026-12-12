import AppKit
import MenuOTPCore
import Observation
import SwiftUI

enum ManageTab: Hashable {
    case accounts, quickCode, settings
}

/// What the popover asks the Manage window to do when it opens it.
enum ManageRequest: Equatable {
    case add(AddAction)
    case edit(Account.ID)
    /// Open the Quick Code tab (a Code from a pasted Secret, nothing saved).
    case quickCode
}

/// Which Manage tab is showing, so ⌘, (Settings…) can switch to the Settings tab.
@MainActor
@Observable
final class ManageNavigation {
    var tab: ManageTab = .accounts
    /// The Folder the Accounts tab shows; new Accounts added there go into it.
    var folder: FolderSelection = .all
    /// A request from the popover (Add action or Edit); handled once by the window, then cleared.
    var pendingRequest: ManageRequest?
}

/// Owns the Manage window, created on first use and reused afterwards.
@MainActor
final class ManageWindowController {
    private let model: AppModel
    private var window: NSWindow?
    private let navigation = ManageNavigation()
    private let quickCodeInput = QuickCodeInput()
    private let toasts = ToastCenter()
    private lazy var screenScanner = ScreenScanner(
        closePopover: closePopover,
        hideManage: { [weak self] in self?.window?.orderOut(nil) },
        showManage: { [weak self] in self?.show() }
    )
    private let closePopover: () -> Void
    private let autoBackup: AutoBackupController
    private let updater: Updater

    init(model: AppModel, autoBackup: AutoBackupController, updater: Updater, closePopover: @escaping () -> Void = {}) {
        self.model = model
        self.autoBackup = autoBackup
        self.updater = updater
        self.closePopover = closePopover
    }

    /// Shows the window on `tab`, or on whichever tab it was left on.
    func show(tab: ManageTab? = nil) {
        if let tab { navigation.tab = tab }
        showWindow()
    }

    /// Shows the Accounts tab and handles `request` there (start an Add action, or select an Account to edit).
    func show(_ request: ManageRequest) {
        if request == .quickCode {
            show(tab: .quickCode)
            return
        }
        navigation.tab = .accounts
        showWindow()
        navigation.pendingRequest = request
    }

    #if DEBUG
    /// For the README demo (DemoMode): the window, a Folder and Account shown, a Quick Code entered.
    var demoWindow: NSWindow? { window }

    func demoShow(folder: FolderSelection, select id: Account.ID?) {
        navigation.folder = folder
        if let id { show(.edit(id)) } else { show(tab: .accounts) }
    }

    func demoQuickCode(_ text: String) {
        quickCodeInput.secretText = text
        show(tab: .quickCode)
    }
    #endif

    private func showWindow() {
        let window = window ?? makeWindow()
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(
            rootView: ManageWindow().environment(model).environment(navigation).environment(screenScanner)
                .environment(quickCodeInput).environment(autoBackup).environment(toasts)
                .environment(updater)
        ))
        window.title = "MenuOTP"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.isReleasedWhenClosed = false
        // The Quick Code Secret lives only while the window is open.
        NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification, object: window, queue: .main
        ) { [quickCodeInput] _ in
            MainActor.assumeIsolated { quickCodeInput.clear() }
        }
        window.setContentSize(NSSize(width: 900, height: 540))
        window.center()
        window.setFrameAutosaveName("ManageWindow")
        return window
    }
}
