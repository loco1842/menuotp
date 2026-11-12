import AppKit
import SwiftUI

/// A small "Copied" bubble shown just below the menubar icon for a moment after a Code is copied.
/// It never shows the Code itself, takes no focus and ignores clicks.
@MainActor
final class CopiedBubble {
    private static let visibleFor = Duration.milliseconds(1200)
    private static let size = CGSize(width: 110, height: 34)

    private var panel: NSPanel?
    private var hideTask: Task<Void, Never>?
    /// Bumped on every show, so a fade that started before it doesn't hide the new bubble.
    private var generation = 0

    /// Shows the bubble centred under `anchor`, a rect in screen coordinates.
    func show(below anchor: CGRect) {
        let panel = self.panel ?? makePanel()
        self.panel = panel
        let origin = CGPoint(x: anchor.midX - Self.size.width / 2, y: anchor.minY - Self.size.height - 6)
        panel.setFrame(CGRect(origin: origin, size: Self.size), display: true)
        generation += 1
        // Through the animator with no duration, so it replaces any fade still in flight.
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0
            panel.animator().alphaValue = 1
        }
        panel.orderFrontRegardless()

        hideTask?.cancel()
        hideTask = Task { [weak self] in
            try? await Task.sleep(for: Self.visibleFor)
            guard !Task.isCancelled else { return }
            self?.fadeOut()
        }
    }

    private func fadeOut() {
        guard let panel else { return }
        let fadingGeneration = generation
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.25
            panel.animator().alphaValue = 0
        } completionHandler: { [weak self] in
            Task { @MainActor in
                guard self?.generation == fadingGeneration else { return }
                panel.orderOut(nil)
            }
        }
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: CGRect(origin: .zero, size: Self.size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .statusBar
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]
        panel.contentView = NSHostingView(rootView: CopiedBubbleView())
        return panel
    }
}

private struct CopiedBubbleView: View {
    var body: some View {
        Label("Copied", systemImage: "checkmark.circle.fill")
            .font(.callout.weight(.medium))
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.regularMaterial, in: Capsule())
            .accessibilityLabel("Code copied")
    }
}
