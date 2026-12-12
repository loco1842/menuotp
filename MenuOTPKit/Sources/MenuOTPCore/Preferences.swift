import Foundation

/// The app's settings, stored in `UserDefaults` so they're remembered across launches.
/// (The hotkey is stored by KeyboardShortcuts itself.)
public final class Preferences {
    public enum Key {
        public static let clipboardClearSeconds = "clipboardClearSeconds"
        public static let didApplyLaunchAtLoginDefault = "didApplyLaunchAtLoginDefault"
        public static let closeOnCopy = "closeOnCopy"
        public static let autoBackupEnabled = "autoBackupEnabled"
        public static let autoBackupFolder = "autoBackupFolder"
        public static let lastAutoBackupAt = "lastAutoBackupAt"
        public static let popoverFolderID = "popoverFolderID"
        public static let checkForUpdates = "checkForUpdates"
        public static let lastUpdateCheck = "lastUpdateCheck"
        public static let skippedUpdateVersion = "skippedUpdateVersion"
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

    /// Whether Automatic Backup is on. Off by default; its password lives in the Keychain.
    public var autoBackupEnabled: Bool {
        get { defaults.bool(forKey: Key.autoBackupEnabled) }
        set { defaults.set(newValue, forKey: Key.autoBackupEnabled) }
    }

    /// The folder Automatic Backups are written to, or nil before one is chosen.
    public var autoBackupFolder: URL? {
        get { defaults.string(forKey: Key.autoBackupFolder).map { URL(filePath: $0, directoryHint: .isDirectory) } }
        set { defaults.set(newValue?.path, forKey: Key.autoBackupFolder) }
    }

    /// When the last Automatic Backup was written.
    public var lastAutoBackupAt: Date? {
        get { defaults.object(forKey: Key.lastAutoBackupAt) as? Date }
        set { defaults.set(newValue, forKey: Key.lastAutoBackupAt) }
    }

    /// The Folder the popover showed last, or nil for All.
    public var popoverFolderID: UUID? {
        get { defaults.string(forKey: Key.popoverFolderID).flatMap(UUID.init(uuidString:)) }
        set { defaults.set(newValue?.uuidString, forKey: Key.popoverFolderID) }
    }

    /// Whether MenuOTP checks GitHub for a new release by itself (ADR-0007). On by default.
    public var checkForUpdates: Bool {
        get { defaults.object(forKey: Key.checkForUpdates) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Key.checkForUpdates) }
    }

    /// When a check last reached GitHub.
    public var lastUpdateCheck: Date? {
        get { defaults.object(forKey: Key.lastUpdateCheck) as? Date }
        set { defaults.set(newValue, forKey: Key.lastUpdateCheck) }
    }

    /// The release the user chose to skip: automatic checks don't offer it again.
    public var skippedUpdateVersion: AppVersion? {
        get { defaults.string(forKey: Key.skippedUpdateVersion).flatMap(AppVersion.init) }
        set { defaults.set(newValue?.description, forKey: Key.skippedUpdateVersion) }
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
