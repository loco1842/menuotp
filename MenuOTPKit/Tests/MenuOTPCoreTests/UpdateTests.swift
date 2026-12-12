import Foundation
import Testing
@testable import MenuOTPCore

@Suite("Updates")
struct UpdateTests {
    private func version(_ text: String) throws -> AppVersion { try #require(AppVersion(text)) }

    @Test func versionsParseTagsAndShortForms() throws {
        #expect(try version("v1.2.3").description == "1.2.3")
        #expect(try version("1.2").description == "1.2.0")
        #expect(try version(" 2 ").description == "2.0.0")
        #expect(try version("1.0.0-dev.7+abc").description == "1.0.0-dev.7")
        for bad in ["", "v", "1.x", "1.2.3.4", "-1.0", "1.0-", "1..2", "1.0-a..b"] {
            #expect(AppVersion(bad) == nil, "\(bad)")
        }
    }

    @Test func versionsOrderAsSemanticVersions() throws {
        let ordered = ["0.9", "1.0.0-dev.2", "1.0.0-dev.10", "1.0.0-rc.1", "1.0", "1.0.1", "1.2", "1.10"]
        let versions = try ordered.map(version)
        for (a, b) in zip(versions, versions.dropFirst()) {
            #expect(a < b, "\(a) < \(b)")
            #expect(!(b < a))
        }
        #expect(try version("1.0") == version("v1.0.0"))
    }

    private let latest = """
    {"tag_name":"v1.2.0","html_url":"https://github.com/loco1842/menuotp/releases/tag/v1.2.0",
     "draft":false,"prerelease":false,"body":"- Folders",
     "assets":[
       {"name":"MenuOTP-1.2.0.dmg","browser_download_url":"https://github.com/x/MenuOTP-1.2.0.dmg"},
       {"name":"MenuOTP-1.2.0.zip","browser_download_url":"https://github.com/x/MenuOTP-1.2.0.zip"},
       {"name":"SHA256SUMS.txt","browser_download_url":"https://github.com/x/SHA256SUMS.txt"}]}
    """

    @Test func aGitHubReleaseIsRead() throws {
        let release = try #require(Release(gitHubJSON: Data(latest.utf8)))
        #expect(release.version == (try version("1.2.0")))
        #expect(release.notes == "- Folders")
        #expect(release.page.absoluteString == "https://github.com/loco1842/menuotp/releases/tag/v1.2.0")
        #expect(release.archive?.name == "MenuOTP-1.2.0.zip")
        #expect(release.checksums?.absoluteString == "https://github.com/x/SHA256SUMS.txt")
    }

    @Test func draftsPrereleasesAndOtherTagsAreNotReleases() {
        let draft = latest.replacingOccurrences(of: #""draft":false"#, with: #""draft":true"#)
        let pre = latest.replacingOccurrences(of: #""prerelease":false"#, with: #""prerelease":true"#)
        let tag = latest.replacingOccurrences(of: "v1.2.0\",\"html", with: "nightly\",\"html")
        for text in [draft, pre, tag, "{}", "not json"] {
            #expect(Release(gitHubJSON: Data(text.utf8)) == nil)
        }
    }

    @Test func aReleaseWithoutAZipHasNoArchive() throws {
        let text = latest.replacingOccurrences(of: "MenuOTP-1.2.0.zip", with: "Other.tar.gz")
        #expect(try #require(Release(gitHubJSON: Data(text.utf8))).archive == nil)
    }

    @Test func checkingComparesAndHonoursASkippedVersion() throws {
        let release = try #require(Release(gitHubJSON: Data(latest.utf8)))
        #expect(updateCheck(current: try version("1.1.9"), latest: release, skipped: nil) == .available(release))
        #expect(updateCheck(current: try version("1.2.0"), latest: release, skipped: nil) == .upToDate)
        #expect(updateCheck(current: try version("1.3.0"), latest: release, skipped: nil) == .upToDate)
        #expect(updateCheck(current: try version("1.1.9"), latest: release, skipped: try version("1.2")) == .skipped)
        #expect(updateCheck(current: try version("1.1.9"), latest: release, skipped: try version("1.1.9")) == .available(release))
    }

    @Test func checksumsAreFoundByFileName() {
        let hash = String(repeating: "aB", count: 32)
        let sums = """
        \(String(repeating: "0", count: 64))  MenuOTP-1.2.0.dmg
        \(hash) *MenuOTP-1.2.0.zip
        short  other.zip
        """
        #expect(checksum(of: "MenuOTP-1.2.0.zip", in: sums) == hash.lowercased())
        #expect(checksum(of: "MenuOTP-1.2.0.dmg", in: sums) == String(repeating: "0", count: 64))
        #expect(checksum(of: "other.zip", in: sums) == nil)
        #expect(checksum(of: "missing.zip", in: sums) == nil)
    }

    @Test func aCheckIsDueDailyOrWhenTheClockWentBack() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(isUpdateCheckDue(lastCheck: nil, now: now))
        #expect(!isUpdateCheckDue(lastCheck: now.addingTimeInterval(-3600), now: now))
        #expect(isUpdateCheckDue(lastCheck: now.addingTimeInterval(-86_400), now: now))
        #expect(isUpdateCheckDue(lastCheck: now.addingTimeInterval(600), now: now))
    }

    @Test func updatePreferencesDefaultToAutomaticChecks() throws {
        let defaults = try #require(UserDefaults(suiteName: "UpdateTests-\(UUID())"))
        let preferences = Preferences(defaults: defaults)
        #expect(preferences.checkForUpdates)
        #expect(preferences.lastUpdateCheck == nil)
        #expect(preferences.skippedUpdateVersion == nil)

        preferences.checkForUpdates = false
        preferences.lastUpdateCheck = Date(timeIntervalSince1970: 5)
        preferences.skippedUpdateVersion = try version("1.2.0")
        #expect(!Preferences(defaults: defaults).checkForUpdates)
        #expect(Preferences(defaults: defaults).lastUpdateCheck == Date(timeIntervalSince1970: 5))
        #expect(Preferences(defaults: defaults).skippedUpdateVersion == (try version("1.2.0")))
    }
}
