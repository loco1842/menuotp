import AppKit
import SwiftUI

/// Owns the Manage window, created on first use and reused afterwards.
@MainActor
final class ManageWindowController {
    private let model: AppModel
    private var window: NSWindow?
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

    func show() {
        let window = window ?? makeWindow()
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(
            rootView: ManageWindow().environment(model).environment(screenScanner)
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
