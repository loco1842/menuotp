import AppKit
import LocalAuthentication

/// Asks the Mac's owner to confirm it's them (Touch ID, Apple Watch or the login password) before
/// something sensitive, like revealing an Account's Secret, is shown.
@MainActor
enum OwnerAuthentication {
    /// True only when the owner authenticated. `reason` completes macOS's prompt
    /// ("MenuOTP is trying to …"), so it starts with a verb.
    static func confirm(reason: String) async -> Bool {
        // macOS's prompt takes focus, and when it closes another app comes forward. MenuOTP has no
        // Dock icon to click, so bring back the window that asked once the prompt is done.
        let window = NSApp.keyWindow
        defer {
            NSApp.activate(ignoringOtherApps: true)
            window?.makeKeyAndOrderFront(nil)
        }
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else { return false }
        return (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)) ?? false
    }
}
