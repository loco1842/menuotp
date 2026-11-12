import AppKit
import SwiftUI

/// Popover footer: the + Add menu, Manage… and Quit.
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
            Button("Manage…") {
                popover.openManage()
            }
            Spacer()
            Button("Quit") { NSApp.terminate(nil) }
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}
