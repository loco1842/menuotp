import SwiftUI

@main
struct MenuOTPApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        // The popover (NSStatusItem + NSPopover) and the Manage window are owned by AppDelegate,
        // so the popover can be opened programmatically (global hotkey, ticket 03).
        // SwiftUI requires at least one scene; this one is never shown.
        Settings { EmptyView() }
    }
}
