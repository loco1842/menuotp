import KeyboardShortcuts
import SwiftUI

extension KeyboardShortcuts.Name {
    /// Opens the popover from any app. ⌥⌘T until the user records another one in Settings.
    public static let openPopover = Self("openPopover", initial: .init(.t, modifiers: [.command, .option]))
}

/// The global hotkey, wrapped so the app target needn't link `KeyboardShortcuts` itself.
@MainActor
public enum GlobalHotkey {
    /// Calls `action` every time the open-popover shortcut is pressed, from any app.
    public static func onOpenPopover(_ action: @escaping @MainActor () -> Void) {
        KeyboardShortcuts.onKeyUp(for: .openPopover) { action() }
    }
}

/// Records a new open-popover shortcut (Settings tab). KeyboardShortcuts persists it, and the
/// `onOpenPopover` listener follows the name, so the new shortcut takes effect immediately.
public struct GlobalHotkeyRecorder: View {
    private let title: String

    public init(_ title: String = "Open popover:") {
        self.title = title
    }

    public var body: some View {
        KeyboardShortcuts.Recorder(title, name: .openPopover)
    }
}
