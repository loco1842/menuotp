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

    /// Clears the clipboard now if it still holds the last Code copied (called on Quit).
    static func clearIfStillOurs() {
        clearer.clearNowIfStillOurs()
    }

    /// The clipboard's text, if it holds any (read by Paste URI).
    static func string() -> String? {
        NSPasteboard.general.string(forType: .string)
    }
}
