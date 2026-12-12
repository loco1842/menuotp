import AppKit
import Observation
import SwiftUI

/// A short message at the bottom of the Manage window, e.g. "Export saved". When it names a file,
/// clicking it shows that file in Finder. It hides itself after a few seconds.
@MainActor
@Observable
final class ToastCenter {
    struct Toast: Identifiable, Equatable {
        let id = UUID()
        var message: String
        /// The file the toast is about; clicking reveals it in Finder.
        var file: URL?
    }

    private(set) var current: Toast?
    @ObservationIgnored private var hideTask: Task<Void, Never>?
    private static let visibleFor = Duration.seconds(6)

    func show(_ message: String, revealing file: URL? = nil) {
        let toast = Toast(message: message, file: file)
        withAnimation(.snappy) { current = toast }
        hideTask?.cancel()
        hideTask = Task { [weak self] in
            try? await Task.sleep(for: Self.visibleFor)
            guard !Task.isCancelled else { return }
            self?.dismiss(toast.id)
        }
    }

    func dismiss(_ id: Toast.ID? = nil) {
        guard id == nil || current?.id == id else { return }
        withAnimation(.snappy) { current = nil }
    }
}

/// Shows the `ToastCenter`'s current toast over the bottom of the view it's attached to.
struct ToastOverlay: ViewModifier {
    @Environment(ToastCenter.self) private var toasts
    @State private var isHovering = false

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if let toast = toasts.current {
                Button {
                    if let file = toast.file { NSWorkspace.shared.activateFileViewerSelecting([file]) }
                    toasts.dismiss(toast.id)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                        Text(toast.message).fontWeight(.medium)
                        if toast.file != nil {
                            Text("Show in Finder")
                                .foregroundStyle(Color.accentColor)
                                .underline(isHovering)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(.regularMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(.quaternary))
                    .shadow(color: .black.opacity(0.15), radius: 8, y: 2)
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .onHover { isHovering = $0 }
                .help(toast.file.map { "Show “\($0.lastPathComponent)” in Finder" } ?? "")
                .padding(.bottom, 16)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .accessibilityHint(toast.file != nil ? "Shows the file in Finder" : "")
            }
        }
    }
}

extension View {
    func toastOverlay() -> some View { modifier(ToastOverlay()) }
}
