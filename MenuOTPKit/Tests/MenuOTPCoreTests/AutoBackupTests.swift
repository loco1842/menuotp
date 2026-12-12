import Foundation
import Testing
import MenuOTPCore

@Suite("Automatic Backup")
struct AutoBackupTests {
    private let utc = TimeZone(identifier: "UTC")!

    @Test func namesFilesSoTheySortByTime() {
        let name = AutoBackup.fileName(at: Date(timeIntervalSince1970: 1_765_532_400), timeZone: utc)
        #expect(name == "MenuOTP Auto Backup 2025-12-12 094000.menuotpbackup")
    }

    @Test func keepsOnlyTheNewestAutomaticBackups() {
        let names = [
            "MenuOTP Auto Backup 2026-01-03 000000.menuotpbackup",
            "MenuOTP Auto Backup 2026-01-01 000000.menuotpbackup",
            "notes.txt",
            "MenuOTP Backup 2025-01-01.menuotpbackup", // a manual Backup is never touched
            "MenuOTP Auto Backup 2026-01-02 000000.menuotpbackup",
        ]
        #expect(AutoBackup.filesToRemove(from: names, keeping: 2) == [
            "MenuOTP Auto Backup 2026-01-01 000000.menuotpbackup",
        ])
        #expect(AutoBackup.filesToRemove(from: names, keeping: 5).isEmpty)
    }

    @Test func isDueAtLaunchWhenNoneOrOlderThanADay() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        #expect(AutoBackup.isDueAtLaunch(lastBackup: nil, now: now))
        #expect(AutoBackup.isDueAtLaunch(lastBackup: now.addingTimeInterval(-86_401), now: now))
        #expect(!AutoBackup.isDueAtLaunch(lastBackup: now.addingTimeInterval(-3_600), now: now))
    }

    @Test func rememberedSettings() {
        let preferences = Preferences(defaults: UserDefaults(suiteName: "AutoBackupTests-\(UUID())")!)
        #expect(preferences.autoBackupEnabled == false)
        #expect(preferences.autoBackupFolder == nil)
        #expect(preferences.lastAutoBackupAt == nil)

        let folder = URL(filePath: "/tmp/backups", directoryHint: .isDirectory)
        let date = Date(timeIntervalSince1970: 42)
        preferences.autoBackupEnabled = true
        preferences.autoBackupFolder = folder
        preferences.lastAutoBackupAt = date

        #expect(preferences.autoBackupEnabled)
        #expect(preferences.autoBackupFolder?.path == "/tmp/backups")
        #expect(preferences.lastAutoBackupAt == date)
    }
}
