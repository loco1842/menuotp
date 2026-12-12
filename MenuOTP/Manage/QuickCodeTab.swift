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
    @State private var showsParameters = false
    @State private var isHoveringCode = false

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

    /// What the Code is actually using: a link's own parameters, or the chosen ones.
    private var parametersSummary: String {
        if isLink, case .success(let account)? = result {
            return "\(account.algorithm.displayName) · \(account.digits) digits · \(account.period)s"
        }
        return "\(algorithm.displayName) · \(digits) digits · \(period)s"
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
                    // Return copies the Code, as there's no Copy button.
                    .onSubmit {
                        if case .success(let account)? = result { copy(account.code(at: .now)) }
                    }
            }

            // The Code sits right under the input.
            Section { codeSection }

            // Rarely needed, so collapsed at the bottom.
            Section {
                DisclosureGroup(isExpanded: $showsParameters) {
                    Group {
                        Picker("Algorithm", selection: $input.algorithm) {
                            ForEach(Algorithm.allCases, id: \.self) { Text($0.displayName).tag($0) }
                        }
                        Picker("Digits", selection: $input.digits) {
                            Text("6").tag(6)
                            Text("8").tag(8)
                        }
                        .pickerStyle(.segmented)
                        Stepper("Period: \(period)s", value: $input.period, in: 10...120, step: 5)
                    }
                    .disabled(isLink)
                    if isLink {
                        Text("Using the link’s own parameters.").font(.caption).foregroundStyle(.secondary)
                    }
                } label: {
                    // The whole label toggles the section, not just the chevron.
                    Text("Parameters (\(parametersSummary))")
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            withAnimation { showsParameters.toggle() }
                        }
                }
            } footer: {
                Text("Nothing is saved. The Secret is forgotten when you close this window.")
            }
        }
        .formStyle(.grouped)
    }

    /// The Code, centred and large; click (or Return in the field) copies it.
    private var codeSection: some View {
        Group {
            switch result {
            case nil:
                Label("Paste a Secret to see its Code", systemImage: "key")
                    .foregroundStyle(.secondary)
            case .failure(let error):
                Label(error.localizedDescription, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            case .success(let account):
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    codeCard(account.code(at: context.date), period: account.period)
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 120)
    }

    private func codeCard(_ code: Code, period: Int) -> some View {
        VStack(spacing: 10) {
            Text(code.grouped)
                .font(.system(size: 46, weight: .semibold, design: .rounded).monospacedDigit())
                .tracking(4)
                .foregroundStyle(code.isExpiringSoon ? Color.red : Color.primary)
                .contentTransition(.numericText())
                .animation(.snappy, value: code.value)
            HStack(spacing: 8) {
                CountdownRing(secondsRemaining: code.secondsRemaining, period: period, size: 26)
                if copied {
                    Label("Copied", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .transition(.opacity)
                } else {
                    Text("Click to copy")
                        .foregroundStyle(.secondary)
                        .transition(.opacity)
                }
            }
            .font(.callout)
        }
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(copied ? Color.green.opacity(0.10) : (isHoveringCode ? Color.primary.opacity(0.05) : .clear))
        )
        .contentShape(RoundedRectangle(cornerRadius: 12))
        .onHover { isHoveringCode = $0 }
        .onTapGesture { copy(code) }
        .help("Click to copy the Code")
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Code \(code.value), \(code.secondsRemaining) seconds left")
        .accessibilityAction { copy(code) }
    }

    private func copy(_ code: Code) {
        Clipboard.copy(code)
        withAnimation { copied = true }
        Task {
            try? await Task.sleep(for: .milliseconds(1500))
            withAnimation { copied = false }
        }
    }
}
