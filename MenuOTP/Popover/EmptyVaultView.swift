import SwiftUI

/// Shown in the popover when the Vault has no Accounts.
struct EmptyVaultView: View {
    @Environment(StatusItemController.self) private var popover

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "lock.shield")
                .font(.system(size: 36))
                .foregroundStyle(.secondary)
            Text("No Accounts yet")
                .font(.headline)
            Button("Open Manage") {
                popover.openManage()
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
