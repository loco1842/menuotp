import AppKit
import MenuOTPCore
import Observation
import SwiftUI

/// Owns the menubar icon and the popover. `show()`, `close()` and `toggle()` are the only ways
/// the popover opens or closes: the icon calls `toggle()`, the global hotkey (ticket 03) calls `show()`,
/// and the popover view calls `close()` after copying a Code.
@MainActor
@Observable
final class StatusItemController {
    @ObservationIgnored private let model: AppModel
    @ObservationIgnored private let onOpenManage: (ManageRequest?) -> Void
    @ObservationIgnored private var statusItem: NSStatusItem?
    @ObservationIgnored private lazy var popover: NSPopover = makePopover()
    /// Check for Updates… in the right-click menu (ADR-0007).
    @ObservationIgnored var checkForUpdates: () -> Void = {}

    init(model: AppModel, onOpenManage: @escaping (ManageRequest?) -> Void) {
        self.model = model
        self.onOpenManage = onOpenManage
    }

    var isShown: Bool { popover.isShown }

    /// Bumped every time the popover opens, so the view can reset its filter and focus the field.
    private(set) var openCount = 0

    /// Whether the popover is on screen. Its once-a-second content is only built while it is:
    /// NSPopover keeps the closed content alive, and a ticking TimelineView there costs idle CPU.
    private(set) var isOpen = false

    func install() {
        guard statusItem == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.setAccessibilityLabel("MenuOTP")
            button.target = self
            button.action = #selector(statusItemClicked)
            // Right-click opens the context menu (Manage…, Quit) instead of the popover.
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        statusItem = item
        // A countdown ring for the shared 30s Period; never a Code (story 16).
        updateIcon()
        startIconTimer()
    }

    /// The seconds the menubar icon currently shows, so unchanged ticks don't reassign the image.
    @ObservationIgnored private var shownSecondsRemaining: Int?

    /// Redraws the menubar ring once a second, aligned to whole seconds so it changes exactly
    /// when the Period rolls over.
    private func startIconTimer() {
        let now = Date.now
        let nextSecond = Date(timeIntervalSince1970: now.timeIntervalSince1970.rounded(.down) + 1)
        let timer = Timer(fire: nextSecond, interval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateIcon() }
        }
        timer.tolerance = 0.2
        // .common keeps it ticking while a menu (e.g. the right-click menu) is tracking. The run loop
        // keeps the timer alive for the app's lifetime, like the status item itself.
        RunLoop.main.add(timer, forMode: .common)
    }

    private func updateIcon() {
        let secondsRemaining = Period.secondsRemaining(period: Period.shared, at: .now)
        guard secondsRemaining != shownSecondsRemaining else { return }
        shownSecondsRemaining = secondsRemaining
        statusItem?.button?.image = CountdownIcon.image(secondsRemaining: secondsRemaining, period: Period.shared)
    }

    func show() {
        guard let button = statusItem?.button, !popover.isShown else { return }
        // The app has no Dock icon, so it must activate itself for the popover to take keyboard focus.
        NSApp.activate(ignoringOtherApps: true)
        openCount += 1
        isOpen = true
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        if let window = popover.contentViewController?.view.window {
            window.makeKey()
            // Key, so Esc and clicks work, but with nothing focused: the filter waits for a click.
            window.makeFirstResponder(nil)
        }
    }

    func close() {
        popover.performClose(nil)
    }

    #if DEBUG
    /// The popover's window, for the README demo's frames.
    var popoverWindow: NSWindow? { popover.contentViewController?.view.window }
    #endif

    /// Closes the popover after a Code was copied and briefly shows "Copied" under the menubar icon,
    /// since the popover itself is gone by then.
    func closeAfterCopy() {
        close()
        // show() activated MenuOTP to take keyboard focus; hand it back to the app the Code is pasted into.
        NSApp.deactivate()
        guard let button = statusItem?.button, let buttonWindow = button.window else { return }
        copiedBubble.show(below: buttonWindow.convertToScreen(button.convert(button.bounds, to: nil)))
    }

    @ObservationIgnored private lazy var copiedBubble = CopiedBubble()

    func toggle() {
        popover.isShown ? close() : show()
    }

    /// Closes the popover and brings up the Manage window.
    func openManage() {
        close()
        onOpenManage(nil)
    }

    /// Closes the popover and opens the Quick Code tab (a Code from a pasted Secret, nothing saved).
    func openQuickCode() {
        close()
        onOpenManage(.quickCode)
    }

    /// Closes the popover and starts adding an Account in the Manage window.
    func add(_ action: AddAction) {
        close()
        onOpenManage(.add(action))
    }

    /// Closes the popover and opens the Account's edit form in the Manage window.
    func edit(_ id: Account.ID) {
        close()
        onOpenManage(.edit(id))
    }

    @objc private func statusItemClicked() {
        let event = NSApp.currentEvent
        let isContextClick = event?.type == .rightMouseUp
            || (event?.type == .leftMouseUp && event?.modifierFlags.contains(.control) == true)
        if isContextClick {
            showContextMenu()
        } else {
            toggle()
        }
    }

    private func showContextMenu() {
        guard let button = statusItem?.button else { return }
        close()
        let menu = NSMenu()
        let manage = NSMenuItem(title: "Manage…", action: #selector(manageChosen), keyEquivalent: "")
        manage.target = self
        menu.addItem(manage)
        let quickCode = NSMenuItem(title: "Quick Code…", action: #selector(quickCodeChosen), keyEquivalent: "")
        quickCode.target = self
        menu.addItem(quickCode)
        menu.addItem(.separator())
        let updates = NSMenuItem(title: "Check for Updates…", action: #selector(checkForUpdatesChosen), keyEquivalent: "")
        updates.target = self
        menu.addItem(updates)
        menu.addItem(NSMenuItem(title: "Quit MenuOTP", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.height + 4), in: button)
    }

    @objc private func checkForUpdatesChosen() {
        checkForUpdates()
    }

    @objc private func quickCodeChosen() {
        openQuickCode()
    }

    @objc private func manageChosen() {
        openManage()
    }

    private func makePopover() -> NSPopover {
        let popover = NSPopover()
        popover.behavior = .transient
        popover.animates = false
        popover.contentSize = PopoverView.size
        popover.contentViewController = NSHostingController(
            rootView: PopoverView()
                .environment(model)
                .environment(self)
        )
        // Also covers closes the app doesn't start, like a click outside the transient popover.
        NotificationCenter.default.addObserver(forName: NSPopover.didCloseNotification, object: popover, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.isOpen = false }
        }
        return popover
    }
}
