import Foundation

/// The app's settings, stored in `UserDefaults` so they're remembered across launches.
/// (The hotkey is stored by KeyboardShortcuts itself.)
public final class Preferences {
    public enum Key {
        public static let clipboardClearSeconds = "clipboardClearSeconds"
        public static let didApplyLaunchAtLoginDefault = "didApplyLaunchAtLoginDefault"
        public static let closeOnCopy = "closeOnCopy"
    }

    /// Allowed clipboard-clear delays, in seconds.
    public static let clipboardClearRange = 5...120
    public static let defaultClipboardClearSeconds = 30

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Seconds after copying a Code before the clipboard is cleared. 30 by default, kept within 5…120.
    public var clipboardClearSeconds: Int {
        get {
            guard defaults.object(forKey: Key.clipboardClearSeconds) != nil else { return Self.defaultClipboardClearSeconds }
            return Self.clamped(defaults.integer(forKey: Key.clipboardClearSeconds))
        }
        set { defaults.set(Self.clamped(newValue), forKey: Key.clipboardClearSeconds) }
    }

    /// Whether clicking an Account in the popover closes it after copying the Code. On by default.
    public var closeOnCopy: Bool {
        get { defaults.object(forKey: Key.closeOnCopy) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Key.closeOnCopy) }
    }

    /// Whether launch at login's on-by-default has been applied (on first launch).
    public var didApplyLaunchAtLoginDefault: Bool {
        get { defaults.bool(forKey: Key.didApplyLaunchAtLoginDefault) }
        set { defaults.set(newValue, forKey: Key.didApplyLaunchAtLoginDefault) }
    }

    private static func clamped(_ seconds: Int) -> Int {
        min(max(seconds, clipboardClearRange.lowerBound), clipboardClearRange.upperBound)
    }
}
