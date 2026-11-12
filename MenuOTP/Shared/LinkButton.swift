import AppKit
import SwiftUI

/// Opens an Account's Link in the default browser. The app itself never fetches it (ADR-0002).
struct LinkButton: View {
    let url: URL
    var onOpen: () -> Void = {}

    @State private var isHovering = false

    var body: some View {
        Button {
            NSWorkspace.shared.open(url)
            onOpen()
        } label: {
            Image(systemName: "arrow.up.right.square")
                .foregroundStyle(isHovering ? Color.accentColor : Color.secondary)
                .padding(3)
                .background(
                    isHovering ? Color.accentColor.opacity(0.15) : .clear,
                    in: RoundedRectangle(cornerRadius: 4)
                )
        }
        .buttonStyle(.borderless)
        .onHover { isHovering = $0 }
        .animation(.easeOut(duration: 0.12), value: isHovering)
        .help("Open \(url.host() ?? url.absoluteString)")
    }
}
