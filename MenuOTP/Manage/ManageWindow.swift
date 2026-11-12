import MenuOTPCore
import SwiftUI

/// Sheets the Manage window can present. Later tickets add cases (backup, import summary).
enum ManageSheet: Identifiable {
    case accountForm(AccountFormRequest)
    case importSummary(ImportReport)
    case backup

    var id: String {
        switch self {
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
    @State private var sheet: ManageSheet?
    @State private var selection: Account.ID?

    var body: some View {
        TabView(selection: Bindable(navigation).tab) {
            AccountsTab(selection: $selection)
                .tabItem { Label("Accounts", systemImage: "person.2") }
                .tag(ManageTab.accounts)
            SettingsTab()
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(ManageTab.settings)
        }
        .toolbar {
            ToolbarItemGroup {
                AddMenu(sheet: $sheet)
                Button {
                    sheet = .backup
                } label: {
                    Label("Backup…", systemImage: "externaldrive.badge.timemachine")
                }
                .help("Save an encrypted Backup of the whole Vault")
                .disabled(model.accounts.isEmpty)
            }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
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
