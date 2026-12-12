import Foundation
import Testing
// Deliberate exception to "public interface only": a future-version file can only be made through the
// internal `encode(_:password:iterations:formatVersion:)`; patching bytes would hard-code the layout.
@testable import MenuOTPCore

private let monday = Date(timeIntervalSince1970: 1_700_000_000)
private let tuesday = Date(timeIntervalSince1970: 1_700_086_400)
private let friday = Date(timeIntervalSince1970: 1_700_345_600)

/// Few iterations keep the tests fast; the files record the count they were made with.
private let fastIterations = 1_000

/// A Vault with two Accounts that use every field, added on different days.
private func populatedVault() throws -> Vault {
    var vault = try Vault(store: InMemoryVaultStore())
    try vault.add(AccountDraft(issuer: "GitHub", label: "alice@example.com", displayName: "Work GitHub",
                               link: URL(string: "https://github.com/login"),
                               secret: try Secret(base32: "JBSWY3DPEHPK3PXP"),
                               algorithm: .sha256, digits: 8, period: 60), at: monday)
    try vault.add(AccountDraft(issuer: "Amazon", label: "bob", secret: try Secret(base32: "GEZDGNBVGY3TQOJQ")),
                  at: tuesday)
    return vault
}

@Suite("Backup")
struct BackupTests {
    @Test func aBackupRoundTripKeepsEveryAccountFieldAndTheOrder() throws {
        let vault = try populatedVault()

        let file = try Backup.encode(vault, password: "correct horse", iterations: fastIterations)
        let decoded = try Backup.decode(file, password: "correct horse")

        #expect(decoded == vault.accounts)
    }

    @Test func aBackupMadeWithTheDefaultIterationCountOpens() throws {
        let vault = try populatedVault()

        let file = try Backup.encode(vault, password: "correct horse")

        #expect(try Backup.decode(file, password: "correct horse") == vault.accounts)
    }

    @Test func aWrongPasswordFailsWithAClearError() throws {
        let file = try Backup.encode(try populatedVault(), password: "correct horse", iterations: fastIterations)

        #expect(throws: BackupError.wrongPassword) { try Backup.decode(file, password: "battery staple") }
        #expect(BackupError.wrongPassword.errorDescription?.contains("password") == true)
    }

    @Test func emptyPasswordsAreRejected() throws {
        let vault = try populatedVault()

        #expect(throws: BackupError.emptyPassword) { try Backup.encode(vault, password: "", iterations: fastIterations) }
        let file = try Backup.encode(vault, password: "correct horse", iterations: fastIterations)
        #expect(throws: BackupError.emptyPassword) { try Backup.decode(file, password: "") }
    }

    @Test func aFileThatIsNotABackupIsRejectedAsCorrupt() {
        #expect(throws: BackupError.corrupt) { try Backup.decode(Data("not a backup".utf8), password: "correct horse") }
        #expect(throws: BackupError.corrupt) { try Backup.decode(Data(), password: "correct horse") }
    }

    @Test func everyTruncationOfABackupIsRejected() throws {
        let file = try Backup.encode(try populatedVault(), password: "correct horse", iterations: fastIterations)

        for length in 0..<file.count {
            #expect(throws: BackupError.self) { try Backup.decode(file.prefix(length), password: "correct horse") }
        }
    }

    @Test func aBackupWithAnyByteChangedIsRejected() throws {
        let file = try Backup.encode(try populatedVault(), password: "correct horse", iterations: fastIterations)

        for index in stride(from: 0, to: file.count, by: 7) {
            var damaged = file
            damaged[index] ^= 0x01
            #expect(throws: BackupError.self) { try Backup.decode(damaged, password: "correct horse") }
        }
    }

    @Test func aBackupFromAnUnknownFormatVersionIsRejected() throws {
        let file = try Backup.encode(try populatedVault().accounts, password: "correct horse",
                                     iterations: fastIterations, formatVersion: 2)

        #expect(throws: BackupError.unsupportedVersion(2)) { try Backup.decode(file, password: "correct horse") }
    }

    // MARK: - Importing a Backup

    @Test func importingABackupAppendsItsAccountsKeepingDisplayNamesLinksDatesAndOrder() throws {
        let original = try populatedVault()
        let file = try Backup.encode(original, password: "correct horse", iterations: fastIterations)
        let store = InMemoryVaultStore()
        var vault = try Vault(store: store)
        try vault.add(AccountDraft(issuer: "Existing", secret: try Secret(base32: "MFRGGZDFMZTWQ2LK")), at: friday)

        let summary = try vault.importAccounts(
            from: [ImportInput(source: "vault.menuotpbackup", content: .backup(file, password: "correct horse"))],
            at: friday
        )

        #expect(summary.added.count == 2)
        #expect(summary.skipped.isEmpty)
        for accounts in [vault.accounts, try Vault(store: store).accounts] {
            #expect(accounts.map(\.issuer) == ["Existing", "GitHub", "Amazon"])
            #expect(accounts.map(\.addedAt) == [friday, monday, tuesday])
            #expect(accounts[1].displayName == "Work GitHub")
            #expect(accounts[1].link == URL(string: "https://github.com/login"))
            #expect(accounts[1].algorithm == .sha256)
            #expect(accounts[1].digits == 8)
            #expect(accounts[1].period == 60)
            #expect(accounts[1].secret == original.accounts[0].secret)
        }
    }

    @Test func importingABackupIntoTheVaultItCameFromAddsDuplicates() throws {
        var vault = try populatedVault()
        let before = vault.accounts
        let file = try Backup.encode(vault, password: "correct horse", iterations: fastIterations)

        let summary = try vault.importAccounts(
            from: [ImportInput(source: "vault.menuotpbackup", content: .backup(file, password: "correct horse"))],
            at: friday
        )

        #expect(summary.added.count == 2)
        #expect(summary.duplicateCount == 2)
        #expect(vault.accounts.count == 4)
        #expect(Array(vault.accounts.prefix(2)) == before)
        #expect(Set(vault.accounts.map(\.id)).count == 4)
        #expect(vault.duplicateIDs == Set(vault.accounts.map(\.id)))
    }

    @Test func importingABackupWithAWrongPasswordLeavesTheVaultUnchanged() throws {
        let file = try Backup.encode(try populatedVault(), password: "correct horse", iterations: fastIterations)
        let store = InMemoryVaultStore()
        var vault = try Vault(store: store)
        try vault.add(AccountDraft(issuer: "Existing", secret: try Secret(base32: "MFRGGZDFMZTWQ2LK")), at: friday)
        let before = vault.accounts

        let summary = try vault.importAccounts(
            from: [ImportInput(source: "vault.menuotpbackup", content: .backup(file, password: "battery staple"))],
            at: friday
        )

        #expect(summary.added.isEmpty)
        #expect(summary.skipped == [ImportSkip(source: "vault.menuotpbackup", reason: .backup(.wrongPassword))])
        #expect(vault.accounts == before)
        #expect(try Vault(store: store).accounts == before)
    }
    @Test func importingAlreadyDecodedBackupAccountsAppendsThemWithNewIDs() throws {
        let original = try populatedVault()
        let file = try Backup.encode(original, password: "correct horse", iterations: fastIterations)
        let decoded = try Backup.decode(file, password: "correct horse")
        let store = InMemoryVaultStore()
        var vault = try Vault(store: store)

        let summary = try vault.importAccounts(
            from: [ImportInput(source: "vault.menuotpbackup", content: .backupAccounts(decoded))],
            at: friday
        )

        #expect(summary.added.count == 2)
        #expect(summary.skipped.isEmpty)
        let accounts = try Vault(store: store).accounts
        #expect(accounts.map(\.issuer) == ["GitHub", "Amazon"])
        #expect(accounts.map(\.addedAt) == [monday, tuesday])
        #expect(accounts[0].displayName == "Work GitHub")
        #expect(accounts[0].secret == original.accounts[0].secret)
        #expect(Set(accounts.map(\.id)).isDisjoint(with: original.accounts.map(\.id)))
    }
    @Test func aBackupWhosePasswordWasNotEnteredIsReportedAsSkipped() throws {
        let store = InMemoryVaultStore()
        var vault = try Vault(store: store)

        let summary = try vault.importAccounts(
            from: [ImportInput(source: "vault.menuotpbackup", failure: .backupPasswordNotEntered)],
            at: friday
        )

        #expect(summary.added.isEmpty)
        #expect(summary.skipped == [ImportSkip(source: "vault.menuotpbackup", reason: .backupPasswordNotEntered)])
        #expect(ImportSkipReason.backupPasswordNotEntered.errorDescription?.contains("password") == true)
        #expect(try Vault(store: store).accounts.isEmpty)
    }
    @Test func backupAccountsWithUnsupportedDigitsOrPeriodAreSkippedByName() throws {
        let secret = try Secret(base32: "JBSWY3DPEHPK3PXP")
        let backupAccounts = [
            Account(issuer: "Good", secret: secret, digits: 8, period: 300, addedAt: monday),
            Account(issuer: "Seven", label: "alice", secret: secret, digits: 7, addedAt: monday),
            Account(issuer: "Zero", secret: secret, period: 0, addedAt: monday),
            Account(label: "Negative", secret: secret, period: -30, addedAt: monday),
            // Any Period a link can add must restore, however long.
            Account(issuer: "Long", secret: secret, period: 600, addedAt: monday),
        ]
        let store = InMemoryVaultStore()
        var vault = try Vault(store: store)

        let summary = try vault.importAccounts(
            from: [ImportInput(source: "vault.menuotpbackup", content: .backupAccounts(backupAccounts))],
            at: friday
        )

        #expect(summary.added.map(\.issuer) == ["Good", "Long"])
        #expect(summary.skipped == [
            ImportSkip(source: "vault.menuotpbackup", name: "Seven (alice)", reason: .unsupportedBackupParameters),
            ImportSkip(source: "vault.menuotpbackup", name: "Zero", reason: .unsupportedBackupParameters),
            ImportSkip(source: "vault.menuotpbackup", name: "Negative", reason: .unsupportedBackupParameters),
        ])
        #expect(try Vault(store: store).accounts.map(\.issuer) == ["Good", "Long"])
    }
}
