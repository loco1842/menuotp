import SwiftUI

/// Shown in the popover when the Vault has no Accounts.
struct EmptyVaultView: View {
    @Environment(StatusItemController.self) private var popover
    @Environment(AppModel.self) private var model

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
            if let notice = model.storageNotice {
                Text(notice)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
