import MenuOTPCore
import SwiftUI

/// Sheets the Manage window can present. Later tickets add cases (backup, import summary).
enum ManageSheet: Identifiable {
    case pasteURI
    case accountForm(AccountFormRequest)
    case importSummary(ImportReport)
    case backup

    var id: String {
        switch self {
        case .pasteURI: "paste-uri"
        case .accountForm(let request): "form-\(request.id)"
        case .importSummary(let report): "import-\(report.id)"
        case .backup: "backup"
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
    @State private var exportProblem: String?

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
                Button {
                    sheet = .backup
                } label: {
                    Label("Backup…", systemImage: "externaldrive.badge.timemachine")
                }
                .help("Save an encrypted Backup of the whole Vault")
                .disabled(model.accounts.isEmpty)
                Button {
                    Task { exportProblem = await ExportLinks.run(accounts: model.accounts) }
                } label: {
                    Label("Export…", systemImage: "square.and.arrow.up")
                }
                .help("Export every Account as otpauth:// links (not encrypted; asks for Touch ID or your password)")
                .disabled(model.accounts.isEmpty)
            }
        }
        .alert("Export Failed", isPresented: Binding(get: { exportProblem != nil }, set: { if !$0 { exportProblem = nil } })) {
            Button("OK") {}
        } message: {
            Text(exportProblem ?? "")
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
                    nextSheet = .accountForm(AccountFormRequest(draft: draft))
                    self.sheet = nil
                }
            case .accountForm(let request):
                AccountFormSheet(request: request) { added in selection = added.id }
                    .environment(model)
            case .importSummary(let report):
                ImportSummarySheet(report: report)
            case .backup:
                BackupSheet()
                    .environment(model)
            }
        }
        .frame(minWidth: 720, minHeight: 480)
        // A request from the popover: an Add action from its + menu, or Edit… on a row.
        .onChange(of: navigation.pendingRequest, initial: true) { _, request in
            guard let request else { return }
            navigation.pendingRequest = nil
            switch request {
            case .add(let action): addFlow.perform(action)
            case .edit(let id): selection = id
            case .quickCode: break
            }
        }
    }

    private var addFlow: AddFlow {
        AddFlow(model: model, screenScanner: screenScanner) { sheet = $0 }
    }
}

/// Sidebar list on the left, the selected Account's detail on the right.
private struct AccountsTab: View {
    @Binding var selection: Account.ID?
    @Environment(AppModel.self) private var model

    var body: some View {
        HSplitView {
            AccountSidebar(selection: $selection)
                .frame(minWidth: 240, idealWidth: 280, maxWidth: 360)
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
