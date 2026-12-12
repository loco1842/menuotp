import MenuOTPCore
import SwiftUI

/// What the Add/review form opens with: empty for Enter manually, pre-filled by Paste URI or a scan.
struct AccountFormRequest: Identifiable {
    let id = UUID()
    var displayName = ""
    var issuer = ""
    var label = ""
    var link = ""
    var secret = ""
    var algorithm: Algorithm = .sha1
    var digits = 6
    var period = 30
    /// The Folder the new Account goes into (the one the Manage window shows), or nil for none.
    var folderID: Folder.ID?
    /// Shown above the form, e.g. when the clipboard held no valid URI.
    var notice: String?
}

extension AccountFormRequest {
    /// Pre-filled from a draft (Paste URI, Scan from screen); nothing is saved until Add Account.
    init(draft: AccountDraft, notice: String? = nil) {
        self.init(
            displayName: draft.displayName ?? "",
            issuer: draft.issuer ?? "",
            label: draft.label ?? "",
            link: draft.link?.absoluteString ?? "",
            secret: draft.secret.base32,
            algorithm: draft.algorithm,
            digits: draft.digits,
            period: draft.period,
            notice: notice
        )
    }
}

/// The Add/review sheet: Display Name, Issuer, Label, Link, Secret (masked, live Base32 validation),
/// and a collapsed Advanced section defaulting to SHA-1 / 6 / 30s.
struct AccountFormSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var form: AccountFormRequest
    @State private var showsAdvanced = false
    @State private var saveError: String?
    private let onAdded: (Account) -> Void

    init(request: AccountFormRequest, onAdded: @escaping (Account) -> Void = { _ in }) {
        _form = State(initialValue: request)
        self.onAdded = onAdded
    }

    private var secretResult: Result<Secret, SecretError> {
        do {
            return .success(try Secret(base32: form.secret))
        } catch {
            return .failure(error)
        }
    }

    private var secretProblem: String? {
        guard !form.secret.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        if case .failure(let error) = secretResult { return error.errorDescription }
        return nil
    }

    private var link: LinkText { LinkText(form.link) }

    private var canAdd: Bool {
        if case .success = secretResult, link.problem == nil { return true }
        return false
    }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                if let notice = form.notice {
                    Section { Label(notice, systemImage: "info.circle").foregroundStyle(.secondary) }
                }
                Section {
                    TextField("Display Name", text: $form.displayName,
                              prompt: Text(form.issuer.isEmpty ? "Optional" : form.issuer))
                    TextField("Issuer", text: $form.issuer, prompt: Text("e.g. GitHub"))
                    TextField("Label", text: $form.label, prompt: Text("e.g. you@example.com"))
                    TextField("Link", text: $form.link, prompt: Text("https://… (optional)"))
                    if let linkProblem = link.problem {
                        Text(linkProblem).font(.caption).foregroundStyle(.red)
                    }
                    if !model.folders.isEmpty {
                        Picker("Folder", selection: $form.folderID) {
                            Text("None").tag(Folder.ID?.none)
                            ForEach(model.folders) { folder in
                                Text(folder.name).tag(Folder.ID?.some(folder.id))
                            }
                        }
                    }
                }
                Section {
                    // Masked, even when pre-filled from a URI or scan: the Secret is never shown in clear.
                    SecureField("Secret", text: $form.secret, prompt: Text("Base32, e.g. JBSW Y3DP EHPK 3PXP"))
                        .autocorrectionDisabled()
                    if let secretProblem {
                        Text(secretProblem).font(.caption).foregroundStyle(.red)
                    }
                    DisclosureGroup(isExpanded: $showsAdvanced) {
                        Picker("Algorithm", selection: $form.algorithm) {
                            ForEach(Algorithm.allCases, id: \.self) { Text($0.displayName).tag($0) }
                        }
                        Picker("Digits", selection: $form.digits) {
                            Text("6").tag(6)
                            Text("8").tag(8)
                        }
                        .pickerStyle(.segmented)
                        Picker("Period", selection: $form.period) {
                            Text("30s").tag(30)
                            Text("60s").tag(60)
                            if ![30, 60].contains(form.period) {
                                Text("\(form.period)s").tag(form.period)
                            }
                        }
                        .pickerStyle(.segmented)
                    } label: {
                        // The whole label toggles the section, not just the chevron.
                        Text("Advanced")
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                withAnimation { showsAdvanced.toggle() }
                            }
                    }
                }
                if let saveError {
                    Section { Text(saveError).foregroundStyle(.red) }
                }
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Add Account", action: add)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canAdd)
            }
            .padding()
        }
        .frame(width: 440)
    }

    private func add() {
        guard case .success(let secret) = secretResult else { return }
        let draft = AccountDraft(
            issuer: form.issuer.nonEmpty,
            label: form.label.nonEmpty,
            displayName: form.displayName.nonEmpty,
            link: link.url,
            secret: secret,
            algorithm: form.algorithm,
            digits: form.digits,
            period: form.period,
            folderID: model.folder(form.folderID)?.id
        )
        do {
            let account = try model.add(draft)
            onAdded(account)
            dismiss()
        } catch {
            saveError = "Couldn’t save the Account: \(error.localizedDescription)"
        }
    }
}
