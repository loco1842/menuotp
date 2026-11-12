import MenuOTPCore
import SwiftUI

/// Paste URI: the user pastes an otpauth:// link, and Continue parses it into the review form.
/// The field is masked because the link contains the Secret.
struct PasteURISheet: View {
    let onParsed: (AccountDraft) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var uri = ""
    @State private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Paste URI").font(.headline)
            Text("Paste the otpauth:// link from the site's setup page. It's hidden because it contains the Secret.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            SecureField("otpauth://totp/…", text: $uri)
                .textFieldStyle(.roundedBorder)
                .onSubmit(submit)
                .onChange(of: uri) { problem = nil }
            if let problem {
                Text(problem).font(.caption).foregroundStyle(.red)
            }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Continue", action: submit)
                    .keyboardShortcut(.defaultAction)
                    .disabled(uri.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 420)
    }

    private func submit() {
        do {
            onParsed(try OTPAuthURI.parse(uri))
        } catch {
            problem = error.errorDescription ?? "That isn't a usable otpauth:// link."
        }
    }
}
