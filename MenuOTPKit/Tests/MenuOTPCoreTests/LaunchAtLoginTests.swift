import Foundation
import Testing
import MenuOTPCore

private struct RegistrationFailed: Error {}

@MainActor
private final class FakeLoginItem: LoginItemService {
    var isEnabled = false
    var failsToRegister = false
    private(set) var registerCalls = 0

    func register() throws {
        registerCalls += 1
        if failsToRegister { throw RegistrationFailed() }
        isEnabled = true
    }

    func unregister() throws { isEnabled = false }
}

@MainActor
@Suite("Launch at login")
struct LaunchAtLoginTests {
    private let suite = "MenuOTPCoreTests-\(UUID().uuidString)"

    private func preferences() -> Preferences {
        Preferences(defaults: UserDefaults(suiteName: suite)!)
    }

    private func cleanUp() { UserDefaults(suiteName: suite)!.removePersistentDomain(forName: suite) }

    @Test func isTurnedOnAtFirstLaunch() throws {
        defer { cleanUp() }
        let item = FakeLoginItem()
        try LaunchAtLogin(service: item, preferences: preferences()).applyDefaultOnFirstLaunch()

        #expect(item.isEnabled)
    }

    @Test func aLaterOptOutIsRespected() throws {
        defer { cleanUp() }
        let item = FakeLoginItem()
        try LaunchAtLogin(service: item, preferences: preferences()).applyDefaultOnFirstLaunch()
        try LaunchAtLogin(service: item, preferences: preferences()).setEnabled(false)

        try LaunchAtLogin(service: item, preferences: preferences()).applyDefaultOnFirstLaunch()

        #expect(!item.isEnabled)
        #expect(item.registerCalls == 1)
    }

    @Test func aFailedFirstRegistrationIsNotRetriedEveryLaunch() {
        defer { cleanUp() }
        let item = FakeLoginItem()
        item.failsToRegister = true
        #expect(throws: RegistrationFailed.self) {
            try LaunchAtLogin(service: item, preferences: preferences()).applyDefaultOnFirstLaunch()
        }

        try? LaunchAtLogin(service: item, preferences: preferences()).applyDefaultOnFirstLaunch()

        #expect(item.registerCalls == 1)
    }

    @Test func theToggleRegistersAndUnregisters() throws {
        defer { cleanUp() }
        let item = FakeLoginItem()
        let launchAtLogin = LaunchAtLogin(service: item, preferences: preferences())

        try launchAtLogin.setEnabled(true)
        #expect(launchAtLogin.isEnabled)
        try launchAtLogin.setEnabled(false)
        #expect(!launchAtLogin.isEnabled)
    }
}
