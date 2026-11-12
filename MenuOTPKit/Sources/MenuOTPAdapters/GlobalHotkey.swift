import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    /// Opens the popover from any app. ⌥⌘T until the user records another one (Settings, ticket 09).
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
