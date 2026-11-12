import MenuOTPCore
import SwiftUI

/// The selected Account's edit form. Display Name, Issuer, Label and Link are saved as they change;
/// the Secret is masked and, like the parameters and added date, read-only.
struct AccountDetail: View {
    let account: Account

    var body: some View {
        // A fresh form (and fresh field state) for each Account.
        AccountEditForm(account: account)
            .id(account.id)
    }
}

private struct AccountEditForm: View {
    let account: Account
    @Environment(AppModel.self) private var model

    @State private var displayName: String
    @State private var issuer: String
    @State private var label: String
    @State private var link: String
    @State private var confirmsDelete = false
    @State private var saveError: String?

    init(account: Account) {
        self.account = account
        _displayName = State(initialValue: account.displayName ?? "")
        _issuer = State(initialValue: account.issuer ?? "")
        _label = State(initialValue: account.label ?? "")
        _link = State(initialValue: account.link?.absoluteString ?? "")
    }

    private var linkText: String { link.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var linkURL: URL? {
        guard !linkText.isEmpty else { return nil }
        if let url = URL(string: linkText), url.scheme != nil { return url }
        return URL(string: "https://" + linkText)
    }

    private var linkProblem: String? {
        !linkText.isEmpty && linkURL == nil ? "This doesn’t look like a web address." : nil
    }

    var body: some View {
        Form {
            Section {
                TextField("Display Name", text: $displayName,
                          prompt: Text(issuer.isEmpty ? "Optional" : issuer))
                TextField("Issuer", text: $issuer, prompt: Text("e.g. GitHub"))
                TextField("Label", text: $label, prompt: Text("e.g. you@example.com"))
                TextField("Link", text: $link, prompt: Text("https://… (optional)"))
                if let linkProblem {
                    Text(linkProblem).font(.caption).foregroundStyle(.red)
                }
            }
            Section {
                // The Secret is never shown in clear text.
                LabeledContent("Secret", value: "•••••••••••• (not editable)")
                LabeledContent("Parameters",
                               value: "\(account.algorithm.displayName) · \(account.digits) digits · \(account.period)s")
                LabeledContent("Added") {
                    HStack(spacing: 6) {
                        Text(account.addedAt.formatted(date: .abbreviated, time: .shortened))
                        if model.duplicateIDs.contains(account.id) {
                            DuplicateBadge()
                        }
                    }
                }
            }
            if let saveError {
                Section { Text(saveError).foregroundStyle(.red) }
            }
            Section {
                Button("Delete Account…", role: .destructive) { confirmsDelete = true }
            }
        }
        .formStyle(.grouped)
        .onChange(of: displayName) { save() }
        .onChange(of: issuer) { save() }
        .onChange(of: label) { save() }
        .onChange(of: link) { save() }
        .confirmationDialog(
            "Delete “\(account.mainLine)”?",
            isPresented: $confirmsDelete,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive, action: delete)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You will lose access to its Codes unless you have another copy.")
        }
    }

    /// Saves the edited fields straight away. While the Link is invalid, the stored Link is kept.
    private func save() {
        let metadata = AccountMetadata(
            displayName: displayName,
            issuer: issuer,
            label: label,
            link: linkProblem == nil ? linkURL : account.link
        )
        do {
            try model.editMetadata(of: account.id, to: metadata)
            saveError = nil
        } catch {
            saveError = "Couldn’t save the change: \(error.localizedDescription)"
        }
    }

    private func delete() {
        do {
            try model.delete(account.id)
        } catch {
            saveError = "Couldn’t delete the Account: \(error.localizedDescription)"
        }
    }
}
