import MenuOTPCore
import SwiftUI

/// The Manage window's Account list: letter icon, main line, second line and Duplicate badge.
/// Dragging reorders the Vault, which the popover shows in the same order.
struct AccountSidebar: View {
    @Binding var selection: Account.ID?
    @Environment(AppModel.self) private var model
    @State private var saveError: String?

    var body: some View {
        let duplicates = model.duplicateIDs
        List(selection: $selection) {
            ForEach(model.accounts) { account in
                AccountSidebarRow(account: account, isDuplicate: duplicates.contains(account.id))
                    .tag(account.id)
            }
            .onMove { offsets, destination in
                do {
                    try model.move(fromOffsets: offsets, toOffset: destination)
                } catch {
                    saveError = error.localizedDescription
                }
            }
        }
        .alert("Couldn’t save the new order", isPresented: Binding(
            get: { saveError != nil },
            set: { if !$0 { saveError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(saveError ?? "")
        }
    }
}

struct AccountSidebarRow: View {
    let account: Account
    var isDuplicate = false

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
            if isDuplicate {
                DuplicateBadge()
            }
        }
        .padding(.vertical, 2)
    }
}
