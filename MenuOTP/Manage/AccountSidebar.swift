import MenuOTPCore
import SwiftUI

/// The Manage window's Account list: letter icon, main line and second line.
/// (Drag to reorder and the Duplicate badge arrive in ticket 04.)
struct AccountSidebar: View {
    @Binding var selection: Account.ID?
    @Environment(AppModel.self) private var model

    var body: some View {
        List(selection: $selection) {
            ForEach(model.accounts) { account in
                AccountSidebarRow(account: account)
                    .tag(account.id)
            }
        }
    }
}

struct AccountSidebarRow: View {
    let account: Account

    var body: some View {
        HStack(spacing: 8) {
            LetterIcon(account: account, size: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(account.mainLine).lineLimit(1)
                if let second = account.secondLine {
                    Text(second)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 2)
    }
}
