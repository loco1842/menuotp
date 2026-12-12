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
    /// The Secret is shown only after the owner authenticates, and hidden again after a minute.
    @State private var isSecretRevealed = false
    @State private var showsQRCode = false
    @State private var revealProblem: String?
    /// "Secret copied" or "otpauth:// link copied", shown under the Secret for a moment.
    @State private var copyNote: String?
    private static let revealDuration = Duration.seconds(60)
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
                Picker("Folder", selection: Binding(
                    get: { account.folderID },
                    set: { folder in
                        do { try model.setFolder(of: account.id, to: folder) } catch {
                            saveError = "Couldn’t move the Account: \(error.localizedDescription)"
                        }
                    }
                )) {
                    Text("None").tag(Folder.ID?.none)
                    ForEach(model.folders) { folder in
                        Text(folder.name).tag(Folder.ID?.some(folder.id))
                    }
                }
            }
            Section {
                // Masked until the owner authenticates; never editable.
                LabeledContent("Secret") { secretField }
                if let revealProblem {
                    Text(revealProblem).font(.caption).foregroundStyle(.red)
                }
                if let copyNote {
                    Label(copyNote, systemImage: "checkmark").font(.caption).foregroundStyle(.green)
                }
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
            DeleteConfirmation.title("Delete", account),
            isPresented: $confirmsDelete,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive, action: delete)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(DeleteConfirmation.warning)
        }
    }

    @ViewBuilder
    private var secretField: some View {
        if isSecretRevealed {
            HStack(spacing: 8) {
                // Click the value to copy just the Base32 Secret.
                Text(Self.grouped(account.secret.base32))
                    .font(.body.monospaced())
                    .contentShape(Rectangle())
                    .onTapGesture { copySecret(account.secret.base32, note: "Secret copied") }
                    .help("Click to copy the Base32 Secret")
                Button {
                    copySecret(OTPAuthURI.string(for: account), note: "otpauth:// link copied")
                } label: {
                    Image(systemName: "doc.on.doc")
                }
                .help("Copy the full otpauth:// link (cleared from the clipboard like a Code)")
                Button {
                    showsQRCode = true
                } label: {
                    Image(systemName: "qrcode")
                }
                .help("Show as a QR code to add this Account to another authenticator")
                .popover(isPresented: $showsQRCode, arrowEdge: .bottom) {
                    VStack(spacing: 10) {
                        QRCodeImage(payload: OTPAuthURI.string(for: account))
                        Text("Anyone who scans this gets this Account's Codes.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(16)
                }
                Button {
                    hideSecret()
                } label: {
                    Image(systemName: "eye.slash")
                }
                .help("Hide the Secret")
            }
            .buttonStyle(.borderless)
            // Hidden again after a minute, and whenever the form goes away (another Account, window closed).
            .task {
                try? await Task.sleep(for: Self.revealDuration)
                hideSecret()
            }
        } else {
            HStack(spacing: 8) {
                Text("••••••••••••").foregroundStyle(.secondary)
                Button {
                    Task { await revealSecret() }
                } label: {
                    Image(systemName: "eye")
                }
                .buttonStyle(.borderless)
                .help("Reveal the Secret (asks for Touch ID or your password)")
                .accessibilityLabel("Reveal Secret")
            }
        }
    }

    private func revealSecret() async {
        revealProblem = nil
        if await OwnerAuthentication.confirm(reason: "show the Secret for “\(account.mainLine)”") {
            isSecretRevealed = true
        } else {
            revealProblem = "The Secret stays hidden: MenuOTP couldn’t confirm it’s you."
        }
    }

    private func copySecret(_ text: String, note: String) {
        Clipboard.copySecretText(text)
        copyNote = note
        Task {
            try? await Task.sleep(for: .milliseconds(1500))
            if copyNote == note { copyNote = nil }
        }
    }

    private func hideSecret() {
        showsQRCode = false
        isSecretRevealed = false
    }

    /// Base32 in groups of four, the way sites show a key: easier to read and compare.
    private static func grouped(_ base32: String) -> String {
        stride(from: 0, to: base32.count, by: 4).map { start -> String in
            let from = base32.index(base32.startIndex, offsetBy: start)
            let to = base32.index(from, offsetBy: 4, limitedBy: base32.endIndex) ?? base32.endIndex
            return String(base32[from..<to])
        }.joined(separator: " ")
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
