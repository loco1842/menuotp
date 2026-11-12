import SwiftUI

/// Popover footer: the + Add menu on the left, Manage on the right. Quit lives in the menubar
/// icon's right-click menu.
struct PopoverFooter: View {
    @Environment(StatusItemController.self) private var popover

    var body: some View {
        HStack(spacing: 12) {
            AddMenu(onSelect: popover.add) {
                Image(systemName: "plus")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            Spacer()
            Button {
                popover.openManage()
            } label: {
                Image(systemName: "gearshape")
            }
            .help("Manage Accounts and Settings")
            .accessibilityLabel("Manage")
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}
