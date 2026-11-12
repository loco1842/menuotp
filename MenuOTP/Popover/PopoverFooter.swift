import AppKit
import SwiftUI

/// Popover footer: Manage… and Quit.
struct PopoverFooter: View {
    @Environment(StatusItemController.self) private var popover

    var body: some View {
        HStack {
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
