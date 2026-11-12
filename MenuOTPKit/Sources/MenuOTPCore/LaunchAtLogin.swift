/// The system login item for the app (`SMAppService.mainApp` in the app; a fake in tests).
@MainActor
public protocol LoginItemService: AnyObject {
    /// The live state; the user can also change it in System Settings.
    var isEnabled: Bool { get }
    func register() throws
    func unregister() throws
}

/// Launch at login: on by default, applied once on first launch, so a later opt-out is never overridden.
@MainActor
public struct LaunchAtLogin {
    private let service: any LoginItemService
    private let preferences: Preferences

    public init(service: any LoginItemService, preferences: Preferences) {
        self.service = service
        self.preferences = preferences
    }

    public var isEnabled: Bool { service.isEnabled }

    /// Registers the app the first time it launches. Remembered even if registering fails,
    /// so a failure isn't retried (and surfaced) on every launch.
    public func applyDefaultOnFirstLaunch() throws {
        let key = Preferences.Key.didApplyLaunchAtLoginDefault
        guard !preferences.defaults.bool(forKey: key) else { return }
        preferences.defaults.set(true, forKey: key)
        try service.register()
    }

    public func setEnabled(_ enabled: Bool) throws {
        if enabled { try service.register() } else { try service.unregister() }
    }
}
