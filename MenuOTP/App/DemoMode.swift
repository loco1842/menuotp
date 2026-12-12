#if DEBUG
import AppKit
import MenuOTPCore
import Observation

/// The README demo's frames (scripts/make-demo.sh). A Debug build launched with
/// `MENUOTP_DEMO_FRAMES=<folder>` runs on an in-memory Vault of made-up Accounts (never the Keychain),
/// starts nothing in the background, drives the popover and the Manage window, writes a PNG of each
/// shot into the folder and quits.
@MainActor
enum DemoMode {
    static let frames: URL? = ProcessInfo.processInfo.environment["MENUOTP_DEMO_FRAMES"].map { URL(filePath: $0) }
    static var isOn: Bool { frames != nil }

    /// Set by the demo; the popover follows it (`PopoverView`).
    @MainActor @Observable
    final class Driver {
        static let shared = Driver()
        var query: String?
        var folder: FolderSelection?
    }

    /// A Vault of made-up Accounts in Work, Personal and Testing Folders. The Secrets are random-looking
    /// Base32 that belongs to nobody.
    static func store() -> InMemoryVaultStore {
        let store = InMemoryVaultStore()
        do {
            var vault = try Vault(store: store)
            let work = try vault.addFolder(named: "Work")
            let personal = try vault.addFolder(named: "Personal")
            let testing = try vault.addFolder(named: "Testing")
            let accounts: [(String, String, Folder?, String?)] = [
                ("GitHub", "octocat@example.com", work, "https://github.com"),
                ("AWS", "admin@example-corp", work, "https://console.aws.amazon.com"),
                ("Google", "me@example.com", work, "https://accounts.google.com"),
                ("Slack", "example-corp", work, nil),
                ("Cloudflare", "me@example.com", personal, "https://dash.cloudflare.com"),
                ("Proton", "me@proton.example", personal, nil),
                ("Discord", "octocat", personal, nil),
                ("Stripe", "test-mode@example.com", testing, nil),
                ("Okta", "staging@example.com", testing, nil),
                ("Dropbox", "me@example.com", nil, nil),
            ]
            for (index, (issuer, label, folder, link)) in accounts.enumerated() {
                let secret = try Secret(base32: String("JBSWY3DPEHPK3PXPMZXW6YTBOI4TCMRT".shuffledDeterministically(seed: index).prefix(32)))
                _ = try vault.add(AccountDraft(issuer: issuer, label: label, link: link.flatMap(URL.init(string:)),
                                               secret: secret, folderID: folder?.id), at: .now)
            }
        } catch {
            fatalError("Couldn’t build the demo Vault: \(error)")
        }
        return store
    }

    /// Records the shots, then quits.
    static func run(model: AppModel, statusItem: StatusItemController, manage: ManageWindowController) {
        guard let frames else { return }
        try? FileManager.default.createDirectory(at: frames, withIntermediateDirectories: true)
        let driver = Driver.shared
        let work = model.folders.first { $0.name == "Work" }
        let github = model.accounts.first { $0.issuer == "GitHub" }
        Task { @MainActor in
            @MainActor func pause(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }
            @MainActor func shoot(_ name: String, _ window: NSWindow?) { snapshot(window, to: frames.appending(path: name + ".png")) }

            let backdrop = makeBackdrop()
            await pause(1.5)
            driver.folder = .all
            statusItem.show()
            await pause(1.5)
            shoot("popover-1-all", statusItem.popoverWindow)
            driver.folder = work.map { .folder($0.id) }
            await pause(0.8)
            shoot("popover-2-folder", statusItem.popoverWindow)
            driver.folder = .all
            for (step, text) in ["g", "gi", "git"].enumerated() {
                driver.query = text
                await pause(0.6)
                shoot("popover-3-filter-\(step + 1)", statusItem.popoverWindow)
            }
            driver.query = ""
            statusItem.close()
            await pause(0.6)

            manage.demoShow(folder: work.map { .folder($0.id) } ?? .all, select: github?.id)
            await pause(1.5)
            shoot("manage-1-accounts", manage.demoWindow)
            manage.demoQuickCode("otpauth://totp/Example:me@example.com?secret=JBSWY3DPEHPK3PXP&issuer=Example")
            await pause(1.2)
            shoot("manage-2-quickcode", manage.demoWindow)
            manage.show(tab: .settings)
            await pause(1.2)
            shoot("manage-3-settings", manage.demoWindow)
            backdrop.close()
            NSApp.terminate(nil)
        }
    }
}

/// A PNG of `window` as it looks on screen, glass and blur included (`screencapture -l`, which needs
/// Screen Recording for the app or terminal that launched the demo).
@MainActor
private func snapshot(_ window: NSWindow?, to url: URL) {
    guard let window else { return }
    let process = Process()
    process.executableURL = URL(filePath: "/usr/sbin/screencapture")
    process.arguments = ["-x", "-o", "-l\(window.windowNumber)", url.path]
    try? process.run()
    process.waitUntilExit()
}

/// A plain backdrop over the whole screen, behind the demo's windows, so their blur shows it rather
/// than whatever else is on screen.
@MainActor
private func makeBackdrop() -> NSWindow {
    let frame = NSScreen.main?.frame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
    let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
    window.backgroundColor = NSColor(srgbRed: 0.12, green: 0.13, blue: 0.17, alpha: 1)
    window.isReleasedWhenClosed = false
    window.ignoresMouseEvents = true
    window.orderFrontRegardless()
    return window
}

private extension String {
    /// The same "random" order every run, so the demo's Secrets don't change.
    func shuffledDeterministically(seed: Int) -> String {
        var generator = SplitMix(state: UInt64(seed + 1))
        return String(shuffled(using: &generator))
    }
}

private struct SplitMix: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
#endif
