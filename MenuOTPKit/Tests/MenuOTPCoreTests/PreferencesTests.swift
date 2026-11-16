import Foundation
import Testing
import MenuOTPCore

/// Each test gets its own defaults domain, removed afterwards (tests run in parallel).
private func withDefaults(_ body: (UserDefaults) throws -> Void) rethrows {
    let suite = "MenuOTPCoreTests-\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    try body(defaults)
}

@Suite("Preferences")
struct PreferencesTests {
    @Test func clipboardClearDelayIs30SecondsByDefault() {
        withDefaults { defaults in
            #expect(Preferences(defaults: defaults).clipboardClearSeconds == 30)
        }
    }

    @Test func clipboardClearDelayIsRememberedAcrossLaunches() {
        withDefaults { defaults in
            Preferences(defaults: defaults).clipboardClearSeconds = 45
            #expect(Preferences(defaults: defaults).clipboardClearSeconds == 45)
        }
    }

    @Test func clipboardClearDelayStaysBetween5And120Seconds() {
        withDefaults { defaults in
            let preferences = Preferences(defaults: defaults)
            preferences.clipboardClearSeconds = 1
            #expect(preferences.clipboardClearSeconds == 5)
            preferences.clipboardClearSeconds = 600
            #expect(preferences.clipboardClearSeconds == 120)
        }
    }

    @Test func closeOnCopyIsOnByDefault() {
        withDefaults { defaults in
            #expect(Preferences(defaults: defaults).closeOnCopy)
        }
    }

    @Test func closeOnCopyIsRememberedAcrossLaunches() {
        withDefaults { defaults in
            Preferences(defaults: defaults).closeOnCopy = false
            #expect(Preferences(defaults: defaults).closeOnCopy == false)
        }
    }
}
