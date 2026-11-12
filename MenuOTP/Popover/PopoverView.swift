import MenuOTPCore
import SwiftUI

/// The menubar popover, variant A "Classic list": header, scrolling rows, footer. 340×480.
struct PopoverView: View {
    static let size = CGSize(width: 340, height: 480)

    @Environment(AppModel.self) private var model
    @Environment(StatusItemController.self) private var popover
    @State private var selectedID: Account.ID?

    var body: some View {
        // Ticks on whole seconds so Codes and rings change exactly at Period boundaries.
        TimelineView(.periodic(from: Date(timeIntervalSince1970: Date.now.timeIntervalSince1970.rounded(.down)), by: 1)) { context in
            VStack(spacing: 0) {
                PopoverHeader(now: context.date)
                Divider()
                content(now: context.date)
                Divider()
                PopoverFooter()
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        if let error = model.loadError {
            VaultErrorView(message: error)
        } else if model.accounts.isEmpty {
            EmptyVaultView()
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(model.accounts) { account in
                            AccountRow(
                                account: account,
                                code: account.code(at: now),
                                isSelected: account.id == selectedID,
                                onCopy: { copy(account, at: now) },
                                onOpenLink: { popover.close() }
                            )
                            .id(account.id)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .onChange(of: selectedID) { _, id in
                    if let id { proxy.scrollTo(id) }
                }
            }
        }
    }

    private func copy(_ account: Account, at now: Date) {
        selectedID = account.id
        // Generate at the moment of the click, not the last tick.
        Clipboard.copy(account.code(at: .now))
        popover.close()
    }
}

private struct VaultErrorView: View {
    let message: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "exclamationmark.lock").font(.system(size: 32)).foregroundStyle(.orange)
            Text(message).multilineTextAlignment(.center).font(.callout)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
