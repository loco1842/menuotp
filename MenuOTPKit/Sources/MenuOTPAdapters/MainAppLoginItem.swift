import MenuOTPCore
import ServiceManagement

/// The app's own login item, via `SMAppService.mainApp`.
@MainActor
public final class MainAppLoginItem: LoginItemService {
    public init() {}

    public var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    /// Whether the user must approve the login item in System Settings ▸ General ▸ Login Items.
    public var requiresApproval: Bool { SMAppService.mainApp.status == .requiresApproval }

    public func register() throws { try SMAppService.mainApp.register() }

    public func unregister() throws { try SMAppService.mainApp.unregister() }

    public static func openSystemSettings() { SMAppService.openSystemSettingsLoginItems() }
}
