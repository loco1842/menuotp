import AppKit
import CryptoKit
import MenuOTPCore
import Observation

/// Finds a newer MenuOTP release on GitHub and installs it (ADR-0007, the app's one network request):
/// a few seconds after launch and once a day while Check for updates automatically is on, and
/// whenever asked. A release found is offered in the update window; installing downloads its zip,
/// checks it against the release's `SHA256SUMS.txt`, swaps it in for the running app and relaunches.
/// Anything wrong leaves the installed app as it was.
@MainActor
@Observable
final class Updater {
    enum State: Equatable {
        case idle
        case checking
        /// After a check that was asked for: nothing newer.
        case upToDate
        case available(Release)
        case installing(Release, step: String)
        /// After a check that was asked for, or an install: what went wrong, and where to download by hand.
        case failed(String, page: URL?)
    }

    static let latestRelease = URL(string: "https://api.github.com/repos/loco1842/menuotp/releases/latest")!
    static let releasesPage = URL(string: "https://github.com/loco1842/menuotp/releases")!

    private(set) var state = State.idle
    /// The running version; nil when the bundle has none.
    let current: AppVersion?
    /// The app bundle an update replaces.
    let appURL: URL
    let bundleIdentifier: String?

    @ObservationIgnored private let preferences = Preferences()
    @ObservationIgnored private var timers: [Timer] = []
    @ObservationIgnored private var isUserInitiated = false
    /// Shows the update window; `activating` brings MenuOTP forward (a check that was asked for).
    @ObservationIgnored var show: (_ activating: Bool) -> Void = { _ in }

    init(bundle: Bundle = .main) {
        current = (bundle.infoDictionary?["CFBundleShortVersionString"] as? String).flatMap(AppVersion.init)
        appURL = bundle.bundleURL
        bundleIdentifier = bundle.bundleIdentifier
    }

    /// Why an update can't be installed here, when it can't.
    var installProblem: String? {
        guard appURL.pathExtension == "app", current != nil else {
            return "MenuOTP isn’t running from its app, so it can’t replace itself."
        }
        // Opened without clearing the quarantine flag, macOS runs a read-only copy.
        if appURL.path.contains("/AppTranslocation/") {
            return "macOS is running MenuOTP from a temporary copy because its quarantine flag wasn’t cleared. "
                + "Download the new version from the release page and follow its install steps."
        }
        let folder = appURL.deletingLastPathComponent()
        if !FileManager.default.isWritableFile(atPath: folder.path) {
            return "MenuOTP can’t write to \(folder.path), so it can’t replace itself there."
        }
        return nil
    }

    // MARK: Checking

    /// Starts the automatic checks: one a few seconds after launch, then each hour one that goes
    /// ahead when a day has passed since the last that reached GitHub.
    func start() {
        let launch = Timer(timeInterval: 5, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkAutomatically() }
        }
        let hourly = Timer(timeInterval: 3600, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, isUpdateCheckDue(lastCheck: self.preferences.lastUpdateCheck, now: .now) else { return }
                self.checkAutomatically()
            }
        }
        for timer in [launch, hourly] {
            RunLoop.main.add(timer, forMode: .common)
            timers.append(timer)
        }
    }

    /// A check MenuOTP makes by itself: only while the setting is on, and quietly unless it finds a release.
    func checkAutomatically() {
        // A Debug build is a development copy: don't offer to replace it with a release.
        #if DEBUG
        return
        #else
        guard preferences.checkForUpdates, current != nil, state == .idle else { return }
        check(userInitiated: false)
        #endif
    }

    /// Asks GitHub for the latest release. One that was asked for shows the window at once and
    /// whatever it finds; an automatic one shows only a release to offer.
    func check(userInitiated: Bool) {
        switch state {
        case .checking, .installing:
            if userInitiated {
                isUserInitiated = true
                show(true)
            }
            return
        default:
            break
        }
        isUserInitiated = userInitiated
        state = .checking
        if userInitiated { show(true) }
        Task {
            do {
                let data = try await Self.fetch(Self.latestRelease)
                guard let release = Release(gitHubJSON: data) else { throw UpdateError.notARelease }
                finishCheck(.success(release))
            } catch {
                finishCheck(.failure(error))
            }
        }
    }

    private func finishCheck(_ result: Result<Release, any Error>) {
        guard state == .checking else { return }
        switch result {
        case .success(let release):
            preferences.lastUpdateCheck = .now
            // A build without a version counts as older than any release.
            let current = current ?? AppVersion("0.0.0-dev")!
            switch updateCheck(current: current, latest: release,
                               skipped: isUserInitiated ? nil : preferences.skippedUpdateVersion) {
            case .available(let release):
                state = .available(release)
                show(isUserInitiated)
            case .upToDate:
                state = isUserInitiated ? .upToDate : .idle
            case .skipped:
                state = .idle
            }
        case .failure(let error):
            // An automatic check tries again within the hour, quietly.
            state = isUserInitiated ? .failed(Self.describe(error), page: Self.releasesPage) : .idle
        }
    }

    // MARK: Answering an offer

    func skip(_ release: Release) {
        preferences.skippedUpdateVersion = release.version
        state = .idle
    }

    /// Later, OK, or the window closed: nothing until the next check.
    func dismiss() {
        if case .installing = state { return }
        state = .idle
    }

    /// Downloads `release`, checks it, swaps it in for the app and relaunches.
    func install(_ release: Release) {
        guard installProblem == nil, let identifier = bundleIdentifier else {
            state = .failed(installProblem ?? "MenuOTP can’t replace itself here.", page: release.page)
            return
        }
        state = .installing(release, step: "Downloading MenuOTP \(release.version)…")
        let appURL = appURL
        Task {
            do {
                try await Self.replace(appURL, with: release, identifier: identifier) { [weak self] step in
                    guard let self, case .installing(let installing, _) = self.state, installing == release else { return }
                    self.state = .installing(release, step: step)
                }
                state = .installing(release, step: "Relaunching…")
                // A Code on the clipboard and an edit waiting to save are handled by quitting normally.
                Self.relaunch(appURL)
            } catch {
                state = .failed(Self.describe(error), page: release.page)
            }
        }
    }

    // MARK: Installing

    /// Downloads the release's zip and checksums, checks and unzips it off the main actor, and swaps it
    /// in for the app at `appURL`; throws, leaving the app as it was, when any step fails.
    private static func replace(
        _ appURL: URL, with release: Release, identifier: String, step: @MainActor (String) -> Void
    ) async throws {
        guard let archive = release.archive, let sumsURL = release.checksums else { throw UpdateError.noArchive }
        let sums = String(decoding: try await fetch(sumsURL), as: UTF8.self)
        guard let expected = checksum(of: archive.name, in: sums) else { throw UpdateError.noChecksum(archive.name) }
        let zip = try await fetch(archive.url)
        step("Checking the download…")
        let actual = SHA256.hash(data: zip).map { String(format: "%02x", $0) }.joined()
        guard actual == expected else { throw UpdateError.checksumMismatch }
        step("Installing…")
        try await Task.detached {
            try unpackAndSwap(zip, named: archive.name, over: appURL, identifier: identifier, version: release.version)
        }.value
    }

    nonisolated private static func unpackAndSwap(
        _ zip: Data, named name: String, over appURL: URL, identifier: String, version: AppVersion
    ) throws {
        // Staged on the app's volume, so the swap is a rename.
        let files = FileManager.default
        let staging = try files.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: appURL, create: true)
        defer { try? files.removeItem(at: staging) }
        let zipURL = staging.appending(path: name)
        try zip.write(to: zipURL)
        let unzipped = staging.appending(path: "unzipped")
        guard try run("/usr/bin/ditto", ["-x", "-k", zipURL.path, unzipped.path]) == 0,
              let newApp = try files.contentsOfDirectory(at: unzipped, includingPropertiesForKeys: nil)
                .first(where: { $0.pathExtension == "app" })
        else { throw UpdateError.unzip }
        let info = NSDictionary(contentsOf: newApp.appending(path: "Contents/Info.plist")) as? [String: Any]
        guard info?["CFBundleIdentifier"] as? String == identifier,
              (info?["CFBundleShortVersionString"] as? String).flatMap(AppVersion.init) == version
        else { throw UpdateError.notMenuOTP(version) }
        // Downloaded by MenuOTP rather than a browser it shouldn't be quarantined; made sure.
        _ = try? run("/usr/bin/xattr", ["-dr", "com.apple.quarantine", newApp.path])
        do {
            _ = try files.replaceItemAt(appURL, withItemAt: newApp)
        } catch {
            throw UpdateError.replace(path: appURL.path, reason: error.localizedDescription)
        }
    }

    nonisolated private static func run(_ tool: String, _ arguments: [String]) throws -> Int32 {
        let process = Process()
        process.executableURL = URL(filePath: tool)
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        return process.terminationStatus
    }

    /// A URL's contents over HTTPS, uncached.
    nonisolated private static func fetch(_ url: URL) async throws -> Data {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 60)
        // GitHub's API turns away requests without one.
        request.setValue("MenuOTP", forHTTPHeaderField: "User-Agent")
        if url.host() == "api.github.com" { request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept") }
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw UpdateError.network(error.localizedDescription)
        }
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw UpdateError.network(http.statusCode == 404 ? "no release has been published yet" : "GitHub answered \(http.statusCode)")
        }
        return data
    }

    /// Opens the app at `url` once this one has quit, then quits.
    private static func relaunch(_ url: URL) {
        let process = Process()
        process.executableURL = URL(filePath: "/bin/sh")
        process.arguments = [
            "-c", #"while /bin/kill -0 "$1" 2>/dev/null; do /bin/sleep 0.2; done; /usr/bin/open "$2""#,
            "sh", String(ProcessInfo.processInfo.processIdentifier), url.path,
        ]
        try? process.run()
        NSApp.terminate(nil)
    }

    nonisolated private static func describe(_ error: any Error) -> String {
        (error as? UpdateError)?.description ?? error.localizedDescription
    }
}

/// Why a check or an install failed, as the update window says it.
enum UpdateError: Error, CustomStringConvertible {
    case network(String)
    case notARelease
    case noArchive
    case noChecksum(String)
    case checksumMismatch
    case unzip
    case notMenuOTP(AppVersion)
    case replace(path: String, reason: String)

    var description: String {
        switch self {
        case .network(let reason): "Couldn’t reach GitHub: \(reason)."
        case .notARelease: "GitHub’s answer wasn’t a MenuOTP release."
        case .noArchive: "The release has no MenuOTP zip to install."
        case .noChecksum(let name): "The release’s SHA256SUMS.txt has no checksum for \(name)."
        case .checksumMismatch: "The download didn’t match its checksum, so it wasn’t installed."
        case .unzip: "The download couldn’t be unzipped."
        case .notMenuOTP(let version): "The download isn’t MenuOTP \(version)."
        case .replace(let path, let reason): "MenuOTP couldn’t replace itself at \(path): \(reason)"
        }
    }
}
