import Foundation

/// Rules for Automatic Backup: file names, how many to keep, and when one is due.
/// The app writes the files; this decides what they're called and which old ones go.
public enum AutoBackup {
    /// Automatic Backups kept in the folder; older ones are deleted.
    public static let keepCount = 10
    /// A launch backs up when the last Automatic Backup is older than this.
    public static let maximumAge: TimeInterval = 24 * 60 * 60

    private static let prefix = "MenuOTP Auto Backup "

    /// e.g. `MenuOTP Auto Backup 2026-12-12 094000.menuotpbackup`; names sort in time order.
    public static func fileName(at date: Date, timeZone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy-MM-dd HHmmss"
        return prefix + formatter.string(from: date) + "." + Backup.fileExtension
    }

    /// The Automatic Backups among `names` beyond the newest `keeping`, oldest first.
    /// Other files, including manual Backups, are never listed.
    public static func filesToRemove(from names: [String], keeping: Int) -> [String] {
        let automatic = names
            .filter { $0.hasPrefix(prefix) && $0.hasSuffix("." + Backup.fileExtension) }
            .sorted()
        return Array(automatic.dropLast(max(0, keeping)))
    }

    /// True when there's no Automatic Backup yet or the last one is more than a day old.
    public static func isDueAtLaunch(lastBackup: Date?, now: Date) -> Bool {
        guard let lastBackup else { return true }
        return now.timeIntervalSince(lastBackup) > maximumAge
    }
}
