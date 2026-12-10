import AppKit
import MenuOTPAdapters
import MenuOTPCore

/// Writes Codes to the general pasteboard and clears them again after the configured delay,
/// unless something else was copied since (see `ClipboardClearer`).
@MainActor
enum Clipboard {
    private static let clearer = makeClearer()

    private static func makeClearer() -> ClipboardClearer {
        ClipboardClearer(
            pasteboard: SystemPasteboard(),
            delay: { .seconds(Preferences().clipboardClearSeconds) },
            schedule: { delay, action in
                Task { @MainActor in
                    try? await Task.sleep(for: delay)
                    action()
                }
            }
        )
    }

    static func copy(_ code: Code) {
        clearer.copy(code.value)
    }

    /// Copies a revealed Secret (Base32, no spaces); cleared after the same delay as a Code.
    static func copySecret(_ secret: Secret) {
        clearer.copy(secret.base32)
    }

    /// Clears the clipboard now if it still holds the last Code copied (called on Quit).
    static func clearIfStillOurs() {
        clearer.clearNowIfStillOurs()
    }
}
