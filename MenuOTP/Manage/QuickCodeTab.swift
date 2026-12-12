import MenuOTPCore
import SwiftUI

/// The Manage window's Quick Code tab: paste a Secret (or an otpauth:// link) and get its Code
/// right away. Nothing is saved; the input survives switching tabs and is forgotten when the
/// Manage window closes.
@MainActor
@Observable
final class QuickCodeInput {
    var secretText = ""
    var algorithm: Algorithm = .sha1
    var digits = 6
    var period = 30

    func clear() {
        secretText = ""
        algorithm = .sha1
        digits = 6
        period = 30
    }
}

struct QuickCodeTab: View {
    @Environment(QuickCodeInput.self) private var input
    @State private var copied = false

    private var secretText: String { input.secretText }
    private var algorithm: Algorithm { input.algorithm }
    private var digits: Int { input.digits }
    private var period: Int { input.period }

    private var isLink: Bool {
        secretText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().hasPrefix("otpauth://")
    }

    private var result: Result<Account, any Error>? {
        guard !secretText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return Result { try QuickCode.account(from: secretText, algorithm: algorithm, digits: digits, period: period) }
    }

    var body: some View {
        @Bindable var input = input
        Form {
            Section {
                // Grouped forms right-align a labelled field; this one is full width and reads left to right.
                TextField("Secret", text: $input.secretText, prompt: Text("Secret or otpauth:// link"))
                    .autocorrectionDisabled()
                    .labelsHidden()
                    .multilineTextAlignment(.leading)
                    .font(.body.monospaced())
            } footer: {
                Text("Nothing is saved. The Secret is forgotten when you close this window.")
            }

            Section {
                Picker("Algorithm", selection: $input.algorithm) {
                    ForEach(Algorithm.allCases, id: \.self) { Text($0.displayName).tag($0) }
                }
                Picker("Digits", selection: $input.digits) {
                    Text("6").tag(6)
                    Text("8").tag(8)
                }
                .pickerStyle(.segmented)
                Stepper("Period: \(period)s", value: $input.period, in: 10...120, step: 5)
            } header: {
                Text("Parameters")
            } footer: {
                if isLink { Text("Using the link’s own parameters.") }
            }
            .disabled(isLink)

            Section { codeSection }
        }
        .formStyle(.grouped)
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
                    CountdownRing(secondsRemaining: code.secondsRemaining, period: account.period, size: 30)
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
