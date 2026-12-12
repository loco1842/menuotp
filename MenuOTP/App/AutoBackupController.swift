import Foundation
import MenuOTPAdapters
import MenuOTPCore
import Observation
import os

/// Automatic Backup: writes an encrypted Backup to a chosen folder shortly after each change to the
/// Vault, and at launch when the last one is over a day old, keeping the newest ten.
/// Its password is stored in the Keychain so backups can run unattended.
@MainActor
@Observable
final class AutoBackupController {
    static let defaultFolder = URL.documentsDirectory.appending(path: "MenuOTP Backups", directoryHint: .isDirectory)
    /// Waits for edits to settle so a burst of changes makes one Backup.
    private static let settleDelay = Duration.seconds(10)

    private(set) var isEnabled: Bool
    private(set) var folder: URL
    private(set) var lastBackupAt: Date?
    private(set) var problem: String?
    private(set) var isRunning = false

    @ObservationIgnored private let model: AppModel
    @ObservationIgnored private let preferences = Preferences()
    @ObservationIgnored private let passwordStore = KeychainVaultStore.appItem(
        account: "autoBackupPassword", label: "MenuOTP Automatic Backup password"
    )
    @ObservationIgnored private var pending: Task<Void, Never>?

    init(model: AppModel) {
        self.model = model
        isEnabled = preferences.autoBackupEnabled
        folder = preferences.autoBackupFolder ?? Self.defaultFolder
        lastBackupAt = preferences.lastAutoBackupAt
        model.onVaultChange = { [weak self] in self?.scheduleAfterChange() }
    }

    /// Called at launch: backs up if it's been more than a day.
    func start() {
        guard isEnabled, AutoBackup.isDueAtLaunch(lastBackup: lastBackupAt, now: .now) else { return }
        Task { await backUpNow() }
    }

    /// Turns Automatic Backup on with `password` (stored in the Keychain) and backs up right away.
    func enable(password: String, folder: URL) throws {
        try passwordStore.save(Data(password.utf8))
        preferences.autoBackupFolder = folder
        preferences.autoBackupEnabled = true
        self.folder = folder
        isEnabled = true
        Task { await backUpNow() }
    }

    /// Turns it off and forgets the password. Backups already written stay in the folder.
    func disable() {
        pending?.cancel()
        pending = nil
        try? passwordStore.delete()
        preferences.autoBackupEnabled = false
        isEnabled = false
        problem = nil
    }

    func changePassword(_ password: String) throws {
        try passwordStore.save(Data(password.utf8))
        Task { await backUpNow() }
    }

    func changeFolder(_ folder: URL) {
        preferences.autoBackupFolder = folder
        self.folder = folder
        Task { await backUpNow() }
    }

    /// Writes a Backup now (a no-op when off or the Vault is empty).
    func backUpNow() async {
        pending?.cancel()
        pending = nil
        guard isEnabled, !model.accounts.isEmpty, !isRunning else { return }
        isRunning = true
        defer { isRunning = false }
        do {
            let password = try storedPassword()
            let data = try await model.backup(password: password)
            try write(data)
            problem = nil
        } catch {
            problem = "The last Automatic Backup failed: \(error.localizedDescription)"
            Logger(subsystem: "dev.loco.menuotp", category: "auto-backup")
                .error("Automatic Backup failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// On quit, a change still waiting to settle is backed up before the app exits.
    func flushOnQuit() {
        guard pending != nil, isEnabled, !model.accounts.isEmpty else { return }
        pending?.cancel()
        pending = nil
        guard let password = try? storedPassword(), let data = try? model.backupNow(password: password) else { return }
        try? write(data)
    }

    private func scheduleAfterChange() {
        guard isEnabled else { return }
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.sleep(for: Self.settleDelay)
            guard !Task.isCancelled else { return }
            await self?.backUpNow()
        }
    }

    private func storedPassword() throws -> String {
        guard let data = try passwordStore.load(), let password = String(data: data, encoding: .utf8), !password.isEmpty else {
            throw MissingPassword()
        }
        return password
    }

    private func write(_ data: Data) throws {
        let files = FileManager.default
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        let now = Date.now
        let url = folder.appending(path: AutoBackup.fileName(at: now))
        try data.write(to: url, options: [.atomic])
        try files.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        let names = (try? files.contentsOfDirectory(atPath: folder.path)) ?? []
        for old in AutoBackup.filesToRemove(from: names, keeping: AutoBackup.keepCount) {
            try? files.removeItem(at: folder.appending(path: old))
        }
        lastBackupAt = now
        preferences.lastAutoBackupAt = now
    }

    private struct MissingPassword: LocalizedError {
        var errorDescription: String? { "its password is missing from the Keychain. Set it again in Settings." }
    }
}
