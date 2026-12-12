import Foundation
import Testing
@testable import MenuOTPCore

private let monday = Date(timeIntervalSince1970: 1_700_000_000)

private func draft(_ issuer: String, folder: Folder.ID? = nil) throws -> AccountDraft {
    AccountDraft(issuer: issuer, secret: try Secret(base32: "JBSWY3DPEHPK3PXP"), folderID: folder)
}

@Suite("Folders")
struct FolderTests {
    @Test func foldersAreCreatedTrimmedInOrderAndSaved() throws {
        let store = InMemoryVaultStore()
        var vault = try Vault(store: store)

        let work = try vault.addFolder(named: "  Work ")
        let personal = try vault.addFolder(named: "Personal")

        #expect(work.name == "Work")
        for reloaded in [vault, try Vault(store: store)] {
            #expect(reloaded.folders.map(\.name) == ["Work", "Personal"])
            #expect(reloaded.folders.map(\.id) == [work.id, personal.id])
        }
    }

    @Test func blankAndDuplicateNamesAreRefused() throws {
        var vault = try Vault(store: InMemoryVaultStore())
        _ = try vault.addFolder(named: "Work")

        #expect(throws: FolderError.emptyName) { try vault.addFolder(named: "   ") }
        #expect(throws: FolderError.duplicateName("work")) { try vault.addFolder(named: "work") }
        #expect(vault.folders.count == 1)
    }

    @Test func renamingKeepsTheFolderAndItsAccounts() throws {
        let store = InMemoryVaultStore()
        var vault = try Vault(store: store)
        let work = try vault.addFolder(named: "Work")
        let testing = try vault.addFolder(named: "Testing")
        let account = try vault.add(try draft("GitHub", folder: work.id), at: monday)

        try vault.renameFolder(work.id, to: "Job")

        #expect(throws: FolderError.duplicateName("testing")) { try vault.renameFolder(work.id, to: "testing") }
        // Renaming to its own name in another case is allowed.
        try vault.renameFolder(testing.id, to: "TESTING")
        let reloaded = try Vault(store: store)
        #expect(reloaded.folders.map(\.name) == ["Job", "TESTING"])
        #expect(reloaded.accounts.first { $0.id == account.id }?.folderID == work.id)
    }

    @Test func deletingAFolderKeepsItsAccountsWithoutAFolder() throws {
        let store = InMemoryVaultStore()
        var vault = try Vault(store: store)
        let work = try vault.addFolder(named: "Work")
        _ = try vault.add(try draft("GitHub", folder: work.id), at: monday)
        _ = try vault.add(try draft("AWS"), at: monday)

        try vault.deleteFolder(work.id)

        let reloaded = try Vault(store: store)
        #expect(reloaded.folders.isEmpty)
        #expect(reloaded.accounts.map(\.issuer) == ["GitHub", "AWS"])
        #expect(reloaded.accounts.allSatisfy { $0.folderID == nil })
    }

    @Test func movingAnAccountToAFolderAndOutAgain() throws {
        let store = InMemoryVaultStore()
        var vault = try Vault(store: store)
        let work = try vault.addFolder(named: "Work")
        let account = try vault.add(try draft("GitHub"), at: monday)

        try vault.setFolder(of: account.id, to: work.id)
        #expect(try Vault(store: store).accounts[0].folderID == work.id)

        try vault.setFolder(of: account.id, to: nil)
        #expect(try Vault(store: store).accounts[0].folderID == nil)
    }

    @Test func anUnknownFolderIsRefused() throws {
        var vault = try Vault(store: InMemoryVaultStore())
        let account = try vault.add(try draft("GitHub"), at: monday)

        #expect(throws: FolderError.notFound) { try vault.setFolder(of: account.id, to: UUID()) }
        #expect(throws: FolderError.notFound) { try vault.add(try draft("AWS", folder: UUID()), at: monday) }
        #expect(vault.accounts.count == 1)
    }

    @Test func filteringByFolder() throws {
        var vault = try Vault(store: InMemoryVaultStore())
        let work = try vault.addFolder(named: "Work")
        let personal = try vault.addFolder(named: "Personal")
        _ = try vault.add(try draft("GitHub", folder: work.id), at: monday)
        _ = try vault.add(try draft("Bank", folder: personal.id), at: monday)
        _ = try vault.add(try draft("Jira", folder: work.id), at: monday)
        _ = try vault.add(try draft("Loose"), at: monday)

        #expect(vault.accounts.in(.all).map(\.issuer) == ["GitHub", "Bank", "Jira", "Loose"])
        #expect(vault.accounts.in(.folder(work.id)).map(\.issuer) == ["GitHub", "Jira"])
        #expect(vault.accounts.in(.folder(personal.id)).map(\.issuer) == ["Bank"])
        #expect(vault.accounts.in(.unfiled).map(\.issuer) == ["Loose"])
        #expect(vault.accounts.in(.folder(UUID())).isEmpty)
    }

    @Test func reorderingWithinAFolderKeepsOtherAccountsInPlace() throws {
        let store = InMemoryVaultStore()
        var vault = try Vault(store: store)
        let work = try vault.addFolder(named: "Work")
        _ = try vault.add(try draft("A", folder: work.id), at: monday)
        _ = try vault.add(try draft("x"), at: monday)
        _ = try vault.add(try draft("B", folder: work.id), at: monday)
        _ = try vault.add(try draft("y"), at: monday)
        _ = try vault.add(try draft("C", folder: work.id), at: monday)

        // In the Work folder (A, B, C), move C to the top.
        let visible = vault.accounts.in(.folder(work.id)).map(\.id)
        try vault.move(fromOffsets: IndexSet(integer: 2), toOffset: 0, among: visible)

        #expect(try Vault(store: store).accounts.map(\.issuer) == ["C", "x", "A", "y", "B"])
        #expect(vault.accounts.in(.folder(work.id)).map(\.issuer) == ["C", "A", "B"])
    }

    @Test func aVaultSavedBeforeFoldersStillLoads() throws {
        let json = """
        {"accounts":[{"addedAt":1700000000,"algorithm":"SHA1","digits":6,"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF",\
        "issuer":"GitHub","period":30,"secret":{"bytes":"SGVsbG8h3q2+7w=="}}],"version":1}
        """
        let vault = try Vault(store: InMemoryVaultStore(data: Data(json.utf8)))
        #expect(vault.folders.isEmpty)
        #expect(vault.accounts.map(\.issuer) == ["GitHub"])
        #expect(vault.accounts[0].folderID == nil)
    }

    @Test func anAccountPointingAtAMissingFolderLoadsWithoutOne() throws {
        let json = """
        {"accounts":[{"addedAt":1700000000,"algorithm":"SHA1","digits":6,"folderID":"00000000-0000-0000-0000-000000000001",\
        "id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","issuer":"GitHub","period":30,"secret":{"bytes":"SGVsbG8h3q2+7w=="}}],\
        "folders":[],"version":1}
        """
        let vault = try Vault(store: InMemoryVaultStore(data: Data(json.utf8)))
        #expect(vault.accounts[0].folderID == nil)
    }

    @Test func importingIntoAFolderFilesTheNewAccounts() throws {
        var vault = try Vault(store: InMemoryVaultStore())
        let work = try vault.addFolder(named: "Work")

        try vault.importAccounts(
            from: [ImportInput(source: "qr.png", payload: "otpauth://totp/ACME:bob?secret=JBSWY3DPEHPK3PXP")],
            at: monday, into: work.id
        )

        #expect(vault.accounts.in(.folder(work.id)).map(\.issuer) == ["ACME"])
    }

    @Test func aBackupRestoresFoldersMatchingExistingOnesByName() throws {
        var source = try Vault(store: InMemoryVaultStore())
        let work = try source.addFolder(named: "Work")
        let testing = try source.addFolder(named: "Testing")
        _ = try source.add(try draft("GitHub", folder: work.id), at: monday)
        _ = try source.add(try draft("Staging", folder: testing.id), at: monday)
        _ = try source.add(try draft("Loose"), at: monday)
        let file = try Backup.encode(source, password: "correct horse", iterations: 1)

        let store = InMemoryVaultStore()
        var target = try Vault(store: store)
        let existingWork = try target.addFolder(named: "work")
        let contents = try Backup.open(file, password: "correct horse")
        try target.importAccounts(
            from: [ImportInput(source: "vault.menuotpbackup", content: .backupAccounts(contents.accounts, folders: contents.folders))],
            at: monday
        )

        let reloaded = try Vault(store: store)
        // "Work" joins the existing "work"; "Testing" is created.
        #expect(reloaded.folders.map(\.name) == ["work", "Testing"])
        let newTesting = try #require(reloaded.folders.last)
        #expect(reloaded.accounts.in(.folder(existingWork.id)).map(\.issuer) == ["GitHub"])
        #expect(reloaded.accounts.in(.folder(newTesting.id)).map(\.issuer) == ["Staging"])
        #expect(reloaded.accounts.first { $0.issuer == "Loose" }?.folderID == nil)
    }

    @Test func aBackupWithoutFoldersImportsUnfiled() throws {
        var source = try Vault(store: InMemoryVaultStore())
        _ = try source.add(try draft("GitHub"), at: monday)
        let file = try Backup.encode(source, password: "correct horse", iterations: 1)

        var target = try Vault(store: InMemoryVaultStore())
        _ = try target.addFolder(named: "Work")
        try target.importAccounts(
            from: [ImportInput(source: "b", content: .backup(file, password: "correct horse"))], at: monday
        )

        #expect(target.folders.map(\.name) == ["Work"])
        #expect(target.accounts[0].folderID == nil)
    }
}
