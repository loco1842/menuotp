import MenuOTPCore
import SwiftUI

/// The selected Account's edit form. Display Name, Issuer, Label and Link are saved shortly after typing
/// pauses (and straight away when the form goes away, e.g. on selection change);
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
    /// The debounced save waiting for typing to pause; flushed when the form disappears.
    @State private var pendingSave: Task<Void, Never>?

    private static let saveDelay = Duration.milliseconds(500)

    init(account: Account) {
        self.account = account
        _displayName = State(initialValue: account.displayName ?? "")
        _issuer = State(initialValue: account.issuer ?? "")
        _label = State(initialValue: account.label ?? "")
        _link = State(initialValue: account.link?.absoluteString ?? "")
    }

    private var linkProblem: String? { LinkText(link).problem }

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
        .onChange(of: displayName) { scheduleSave() }
        .onChange(of: issuer) { scheduleSave() }
        .onChange(of: label) { scheduleSave() }
        .onChange(of: link) { scheduleSave() }
        .onDisappear(perform: flushPendingSave)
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

    /// Saves once typing pauses, so each keystroke doesn't rewrite the Vault in the Keychain.
    private func scheduleSave() {
        pendingSave?.cancel()
        // Also hand the model a snapshot of this edit, so quitting before the delay still saves it.
        let id = account.id, metadata = currentMetadata
        model.setPendingEdit { [model] in try? model.editMetadata(of: id, to: metadata) }
        pendingSave = Task {
            try? await Task.sleep(for: Self.saveDelay)
            guard !Task.isCancelled else { return }
            pendingSave = nil
            save()
        }
    }

    /// Saves a pending edit now, so nothing typed is lost when the form goes away.
    private func flushPendingSave() {
        guard let pendingSave else { return }
        pendingSave.cancel()
        self.pendingSave = nil
        save()
    }

    /// The edited fields. While the Link is invalid, the stored Link is kept.
    private var currentMetadata: AccountMetadata {
        AccountMetadata(
            displayName: displayName,
            issuer: issuer,
            label: label,
            link: linkProblem == nil ? LinkText(link).url : account.link
        )
    }

    private func save() {
        model.setPendingEdit(nil)
        let metadata = currentMetadata
        do {
            try model.editMetadata(of: account.id, to: metadata)
            saveError = nil
        } catch {
            saveError = "Couldn’t save the change: \(error.localizedDescription)"
        }
    }

    private func delete() {
        pendingSave?.cancel()
        pendingSave = nil
        model.setPendingEdit(nil)
        do {
            try model.delete(account.id)
        } catch {
            saveError = "Couldn’t delete the Account: \(error.localizedDescription)"
        }
    }
}
