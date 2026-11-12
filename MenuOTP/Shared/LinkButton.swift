import AppKit
import SwiftUI

/// Opens an Account's Link in the default browser. The app itself never fetches it (ADR-0002).
struct LinkButton: View {
    let url: URL
    var onOpen: () -> Void = {}

    var body: some View {
        Button {
            NSWorkspace.shared.open(url)
            onOpen()
        } label: {
            Image(systemName: "arrow.up.right.square")
        }
        .buttonStyle(.borderless)
        .help("Open \(url.host() ?? url.absoluteString)")
    }
}
