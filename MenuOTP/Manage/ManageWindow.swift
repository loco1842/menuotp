import MenuOTPCore
import SwiftUI

/// Sheets the Manage window can present. (Backup… lives in the Settings tab.)
enum ManageSheet: Identifiable {
    case pasteURI
    case accountForm(AccountFormRequest)
    case importSummary(ImportReport)

    var id: String {
        switch self {
        case .pasteURI: "paste-uri"
        case .accountForm(let request): "form-\(request.id)"
        case .importSummary(let report): "import-\(report.id)"
        }
    }
}

/// The Manage window, variant A: an Accounts tab (sidebar + detail) and a Settings tab.
struct ManageWindow: View {
    @Environment(AppModel.self) private var model
    @Environment(ManageNavigation.self) private var navigation
    @Environment(ScreenScanner.self) private var screenScanner
    @State private var sheet: ManageSheet?
    /// A sheet to present once the current one has finished dismissing (Paste URI → review form).
    @State private var nextSheet: ManageSheet?
    @State private var selection: Account.ID?

    var body: some View {
        TabView(selection: Bindable(navigation).tab) {
            AccountsTab(selection: $selection)
                .tabItem { Label("Accounts", systemImage: "person.2") }
                .tag(ManageTab.accounts)
            QuickCodeTab()
                .tabItem { Label("Quick Code", systemImage: "bolt") }
                .tag(ManageTab.quickCode)
            SettingsTab()
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(ManageTab.settings)
        }
        .toolbar {
            ToolbarItemGroup {
                AddMenu(onSelect: addFlow.perform)
            }
        }
        .sheet(item: $sheet, onDismiss: {
            if let next = nextSheet {
                nextSheet = nil
                sheet = next
            }
        }) { sheet in
            switch sheet {
            case .pasteURI:
                PasteURISheet { draft in
                    var request = AccountFormRequest(draft: draft)
                    request.folderID = currentFolder
                    nextSheet = .accountForm(request)
                    self.sheet = nil
                }
            case .accountForm(let request):
                AccountFormSheet(request: request) { added in selection = added.id }
                    .environment(model)
            case .importSummary(let report):
                ImportSummarySheet(report: report)
            }
        }
        .toastOverlay()
        .frame(minWidth: 800, minHeight: 480)
        // A request from the popover: an Add action from its + menu, or Edit… on a row.
        .onChange(of: navigation.pendingRequest, initial: true) { _, request in
            guard let request else { return }
            navigation.pendingRequest = nil
            switch request {
            case .add(let action): addFlow.perform(action)
            case .edit(let id):
                // Show the Account in the list too: leave a Folder it isn't in.
                if !model.accounts.in(navigation.folder).contains(where: { $0.id == id }) { navigation.folder = .all }
                selection = id
            case .quickCode: break
            }
        }
    }

    private var addFlow: AddFlow {
        AddFlow(model: model, screenScanner: screenScanner, folder: currentFolder) { sheet = $0 }
    }

    private var currentFolder: Folder.ID? { navigation.folder.folderID }
}

/// Three columns, like Mail: Folders, the Accounts in the chosen Folder, and the selected Account's detail.
private struct AccountsTab: View {
    @Binding var selection: Account.ID?
    @Environment(AppModel.self) private var model

    var body: some View {
        HSplitView {
            FolderColumn()
                .frame(minWidth: 160, idealWidth: 190, maxWidth: 260)
            AccountSidebar(selection: $selection)
                .frame(minWidth: 220, idealWidth: 270, maxWidth: 360)
            Group {
                if let account = model.accounts.first(where: { $0.id == selection }) {
                    AccountDetail(account: account)
                } else {
                    Text(model.accounts.isEmpty ? "Add an Account with the + menu" : "Select an Account")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(minWidth: 360)
        }
    }
}
