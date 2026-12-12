import MenuOTPCore
import SwiftUI

/// The Manage window's Quick Code tab: paste a Secret (or an otpauth:// link) and get its Code
/// right away. Nothing is saved; the Secret is forgotten when you leave the tab.
struct QuickCodeTab: View {
    @State private var secretText = ""
    @State private var algorithm: Algorithm = .sha1
    @State private var digits = 6
    @State private var period = 30
    @State private var copied = false

    private var isLink: Bool {
        secretText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().hasPrefix("otpauth://")
    }

    private var result: Result<Account, any Error>? {
        guard !secretText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return Result { try QuickCode.account(from: secretText, algorithm: algorithm, digits: digits, period: period) }
    }

    var body: some View {
        Form {
            Section {
                // Grouped forms right-align a labelled field; this one is full width and reads left to right.
                TextField("Secret", text: $secretText, prompt: Text("Secret or otpauth:// link"))
                    .autocorrectionDisabled()
                    .labelsHidden()
                    .multilineTextAlignment(.leading)
                    .font(.body.monospaced())
            } footer: {
                Text("Nothing is saved. The Secret is forgotten when you leave this tab.")
            }

            Section {
                Picker("Algorithm", selection: $algorithm) {
                    ForEach(Algorithm.allCases, id: \.self) { Text($0.displayName).tag($0) }
                }
                Picker("Digits", selection: $digits) {
                    Text("6").tag(6)
                    Text("8").tag(8)
                }
                .pickerStyle(.segmented)
                Stepper("Period: \(period)s", value: $period, in: 10...120, step: 5)
            } header: {
                Text("Parameters")
            } footer: {
                if isLink { Text("Using the link’s own parameters.") }
            }
            .disabled(isLink)

            Section { codeSection }
        }
        .formStyle(.grouped)
        // Forget everything when the tab goes away.
        .onDisappear {
            secretText = ""
            copied = false
        }
    }

    @ViewBuilder
    private var codeSection: some View {
        switch result {
        case nil:
            Text("Paste a Secret to see its Code.").foregroundStyle(.secondary)
        case .failure(let error):
            Text(error.localizedDescription).foregroundStyle(.red)
        case .success(let account):
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let code = account.code(at: context.date)
                HStack(spacing: 12) {
                    CodeText(code: code, size: 28)
                    CountdownRing(secondsRemaining: code.secondsRemaining, period: account.period, size: 20)
                    Spacer()
                    if copied {
                        Label("Copied", systemImage: "checkmark").foregroundStyle(.green)
                    }
                    Button("Copy") { copy(code) }
                        .keyboardShortcut(.defaultAction)
                }
                .contentShape(Rectangle())
                .onTapGesture { copy(code) }
                .help("Click to copy the Code")
            }
        }
    }

    private func copy(_ code: Code) {
        Clipboard.copy(code)
        copied = true
        Task {
            try? await Task.sleep(for: .milliseconds(1500))
            copied = false
        }
    }
}
