import AppKit
import MenuOTPAdapters
import MenuOTPCore
import SwiftUI
import UniformTypeIdentifiers

/// The ways to add an Account, offered from the Manage toolbar and from the popover's + menu.
enum AddAction: Hashable, CaseIterable {
    case pasteURI, enterManually, scanFromScreen, importFromFiles

    var title: String {
        switch self {
        case .pasteURI: "Paste URI…"
        case .enterManually: "Enter manually…"
        case .scanFromScreen: "Scan from screen"
        case .importFromFiles: "Import from files…"
        }
    }
}

/// The Add menu: Paste URI, Enter manually, Scan from screen and Import from files….
struct AddMenu<MenuLabel: View>: View {
    let onSelect: (AddAction) -> Void
    @ViewBuilder var label: () -> MenuLabel

    var body: some View {
        Menu {
            Button(AddAction.pasteURI.title) { onSelect(.pasteURI) }
            Button(AddAction.enterManually.title) { onSelect(.enterManually) }
            Button(AddAction.scanFromScreen.title) { onSelect(.scanFromScreen) }
            Divider()
            Button(AddAction.importFromFiles.title) { onSelect(.importFromFiles) }
        } label: {
            label()
        }
        .help("Add an Account")
    }
}

extension AddMenu where MenuLabel == Label<Text, Image> {
    init(onSelect: @escaping (AddAction) -> Void) {
        self.init(onSelect: onSelect) { Label("Add", systemImage: "plus") }
    }
}

/// Runs an Add action inside the Manage window, presenting its sheets there.
@MainActor
struct AddFlow {
    let model: AppModel
    let screenScanner: ScreenScanner
    /// The Folder new Accounts go into: the one the Manage window shows.
    let folder: Folder.ID?
    let present: (ManageSheet) -> Void

    func perform(_ action: AddAction) {
        switch action {
        case .pasteURI:
            present(.pasteURI)
        case .enterManually:
            present(.accountForm(AccountFormRequest(folderID: folder)))
        case .scanFromScreen:
            Task {
                if var request = await screenScanner.scan() {
                    request.folderID = folder
                    present(.accountForm(request))
                }
            }
        case .importFromFiles:
            Task { await importFromFiles() }
        }
    }

    /// Picks one or more images, Backups or Export Secrets files (.json, or the password-protected .zip),
    /// decodes the images' QR codes off the main actor, asks for each Backup's and zip's password,
    /// imports everything, and shows the import summary.
    private func importFromFiles() async {
        let panel = NSOpenPanel()
        panel.title = "Import from Files"
        panel.prompt = "Import"
        panel.message = "Choose images of otpauth:// QR codes, MenuOTP Backups, or Export Secrets files (.zip or .json). "
            + "You can select several."
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.image, .menuOTPBackup, .json, .zip]
        guard panel.runModal() == .OK, !panel.urls.isEmpty else { return }

        let isBackup = { (url: URL) in url.pathExtension.lowercased() == Backup.fileExtension }
        let isExport = { (url: URL) in ExportImport.isJSON(url) || ExportImport.isZip(url) }
        let urls = panel.urls.filter { !isBackup($0) && !isExport($0) }
        let backupInputs = await BackupPasswordPrompt.inputs(forBackupsAt: panel.urls.filter(isBackup))
        let exportInputs = await ExportImport.inputs(for: panel.urls.filter(isExport))
        let imageInputs = await Task.detached { QRCodeDecoder.importInputs(fromImagesAt: urls) }.value
        // Every chosen file yields at least one input, so the summary shows even if all were skipped.
        let inputs = imageInputs + backupInputs + exportInputs
        do {
            present(.importSummary(ImportReport(summary: try model.importAccounts(from: inputs, into: folder))))
        } catch {
            present(.importSummary(ImportReport(failure: "Couldn’t save the imported Accounts: \(error.localizedDescription) Nothing was added.")))
        }
    }
}
