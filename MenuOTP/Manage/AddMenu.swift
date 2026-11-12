import AppKit
import MenuOTPAdapters
import MenuOTPCore
import SwiftUI
import UniformTypeIdentifiers

/// The Manage window’s Add menu: Paste URI, Enter manually, Scan from screen and Import from files….
struct AddMenu: View {
    @Binding var sheet: ManageSheet?
    @Environment(AppModel.self) private var model
    @Environment(ScreenScanner.self) private var screenScanner

    var body: some View {
        Menu {
            Button("Paste URI") {
                sheet = .accountForm(AccountFormRequest(pasting: Clipboard.string()))
            }
            Button("Enter manually") {
                sheet = .accountForm(AccountFormRequest())
            }
            Button("Scan from screen") {
                Task { if let request = await screenScanner.scan() { sheet = .accountForm(request) } }
            }
            Divider()
            Button("Import from files…") {
                Task { await importFromFiles() }
            }
        } label: {
            Label("Add", systemImage: "plus")
        }
        .help("Add an Account")
    }

    /// Picks one or more images or Backups, decodes the images' QR codes off the main actor, asks
    /// for each Backup's password, imports everything, and shows the import summary.
    private func importFromFiles() async {
        let panel = NSOpenPanel()
        panel.title = "Import from Files"
        panel.prompt = "Import"
        panel.message = "Choose images of otpauth:// QR codes or MenuOTP Backups. You can select several."
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.image, .menuOTPBackup]
        guard panel.runModal() == .OK, !panel.urls.isEmpty else { return }

        let isBackup = { (url: URL) in url.pathExtension.lowercased() == Backup.fileExtension }
        let urls = panel.urls.filter { !isBackup($0) }
        let backupInputs = await BackupPasswordPrompt.inputs(forBackupsAt: panel.urls.filter(isBackup))
        let imageInputs = await Task.detached { QRCodeDecoder.importInputs(fromImagesAt: urls) }.value
        // Every chosen file yields at least one input, so the summary shows even if all were skipped.
        let inputs = imageInputs + backupInputs
        do {
            sheet = .importSummary(ImportReport(summary: try model.importAccounts(from: inputs)))
        } catch {
            sheet = .importSummary(ImportReport(failure: "Couldn’t save the imported Accounts: \(error.localizedDescription) Nothing was added."))
        }
    }
}
