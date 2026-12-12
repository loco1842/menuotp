import AppKit
import MenuOTPCore
import SwiftUI

/// The Software Update window: what a check found, and the offer to install it.
@MainActor
final class UpdateWindowController {
    private let updater: Updater
    private var window: NSWindow?

    init(updater: Updater) {
        self.updater = updater
    }

    /// Shows the window; `activating` brings MenuOTP forward (it has no Dock icon to click).
    func show(activating: Bool) {
        let window = window ?? makeWindow()
        self.window = window
        if activating {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
        } else {
            window.orderFrontRegardless()
        }
    }

    func close() {
        window?.close()
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 500, height: 180),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "Software Update"
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: UpdateView(updater: updater) { [weak self] in self?.close() })
        window.center()
        NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: .main) {
            [updater] _ in MainActor.assumeIsolated { updater.dismiss() }
        }
        return window
    }
}

private struct UpdateView: View {
    let updater: Updater
    let close: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 56, height: 56)
            VStack(alignment: .leading, spacing: 10) {
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(20)
        .frame(width: 500)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var currentVersion: String { updater.current?.description ?? "unknown" }

    @ViewBuilder
    private var content: some View {
        switch updater.state {
        case .idle, .checking:
            Text("Checking for updates…").font(.headline)
            ProgressView().controlSize(.small)
        case .upToDate:
            Text("MenuOTP is up to date").font(.headline)
            Text("You have the latest version, \(currentVersion).").foregroundStyle(.secondary)
            buttons { Button("OK", action: close).keyboardShortcut(.defaultAction) }
        case .available(let release):
            Text("MenuOTP \(release.version.description) is available").font(.headline)
            Text("You have \(currentVersion). Installing replaces the app and relaunches it; your Vault isn’t touched.")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if !release.notes.isEmpty {
                ScrollView {
                    Text(LocalizedStringKey(release.notes))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
                .frame(maxHeight: 160)
                .padding(8)
                .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 6))
            }
            if let problem = updater.installProblem {
                Label(problem, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            buttons {
                Button("Skip This Version") { updater.skip(release); close() }
                Spacer()
                Button("Later") { updater.dismiss(); close() }
                    .keyboardShortcut(.cancelAction)
                if updater.installProblem == nil {
                    Button("Install and Relaunch") { updater.install(release) }
                        .keyboardShortcut(.defaultAction)
                } else {
                    Button("Open Release Page") { NSWorkspace.shared.open(release.page); close() }
                        .keyboardShortcut(.defaultAction)
                }
            }
        case .installing(let release, let step):
            Text("Updating to MenuOTP \(release.version.description)").font(.headline)
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(step).foregroundStyle(.secondary)
            }
        case .failed(let message, let page):
            Text("The update didn’t work").font(.headline)
            Text(message).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            buttons {
                if let page {
                    Button("Open Release Page") { NSWorkspace.shared.open(page); close() }
                }
                Spacer()
                Button("OK") { updater.dismiss(); close() }.keyboardShortcut(.defaultAction)
            }
        }
    }

    private func buttons<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        HStack { content() }.padding(.top, 4)
    }
}
