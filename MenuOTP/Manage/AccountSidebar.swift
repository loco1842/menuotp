import MenuOTPCore
import SwiftUI

/// The Accounts tab's middle column: a filter field (⌘F; Esc clears it), then the Accounts in the
/// Folder chosen in the Folder column that match it. Drag a row up or down to reorder the Vault (the
/// popover shows the same order), or onto a Folder to move it there; right-click for Move to Folder.
struct AccountSidebar: View {
    @Binding var selection: Account.ID?
    @Environment(AppModel.self) private var model
    @Environment(ManageNavigation.self) private var navigation
    @State private var saveError: String?
    @State private var namePrompt: FolderNamePrompt?
    @State private var query = ""
    @FocusState private var isFilterFocused: Bool

    private var inFolder: [Account] { model.accounts.in(navigation.folder) }

    /// The Accounts in the Folder whose Display Name, Issuer or Label contains the filter text.
    private var visible: [Account] { inFolder.matching(query) }

    var body: some View {
        let duplicates = model.duplicateIDs
        VStack(spacing: 0) {
            filterField
            Divider()
            List(selection: $selection) {
                ForEach(visible) { account in
                    AccountSidebarRow(account: account, isDuplicate: duplicates.contains(account.id),
                                      folderName: navigation.folder == .all ? model.folder(account.folderID)?.name : nil)
                        .tag(account.id)
                        // Lets the row be dropped on a Folder; the list's own reordering keeps working.
                        .itemProvider { NSItemProvider(object: account.id.uuidString as NSString) }
                        .contextMenu { moveToFolderMenu(account) }
                }
                .onMove { offsets, destination in
                    attempt { try model.move(fromOffsets: offsets, toOffset: destination, among: visible.map(\.id)) }
                }
            }
            .overlay { emptyMessage }
        }
        // Switching Folders drops a selection the new list doesn't show, so the detail never shows an
        // Account that isn't in the list. (Moving the selected Account out of the Folder keeps it shown.)
        .onChange(of: navigation.folder) {
            if let selection, !inFolder.contains(where: { $0.id == selection }) { self.selection = nil }
        }
        .folderNamePrompt($namePrompt) { folder in navigation.folder = .folder(folder.id) } onError: { saveError = $0 }
        .alert("Couldn’t save the change", isPresented: Binding(
            get: { saveError != nil },
            set: { if !$0 { saveError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(saveError ?? "")
        }
    }

    @ViewBuilder
    private var emptyMessage: some View {
        if visible.isEmpty {
            Group {
                if let needle = query.nonEmpty, !inFolder.isEmpty {
                    Text("No Accounts match “\(needle)”.")
                } else if let folder = model.folder(navigation.folder.folderID) {
                    VStack(spacing: 10) {
                        Text("No Accounts in “\(folder.name)”.")
                        // Paste URI with this Folder shown, so the new Account goes into it.
                        Button("Add new from URI…") { navigation.pendingRequest = .add(.pasteURI) }
                        Text("Or drag Accounts onto the Folder.").font(.caption)
                    }
                } else if navigation.folder == .unfiled {
                    Text("Every Account is in a Folder.")
                }
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(.secondary)
            .padding()
        }
    }

    /// Filters the list as you type; ⌘F focuses it and Esc clears it.
    private var filterField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Filter Accounts", text: $query)
                .textFieldStyle(.plain)
                .focused($isFilterFocused)
                .onKeyPress(.escape) {
                    guard !query.isEmpty else { return .ignored }
                    query = ""
                    return .handled
                }
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .help("Clear the filter")
                .accessibilityLabel("Clear filter")
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
        .padding(8)
        .background {
            // ⌘F jumps to the filter.
            Button("Filter Accounts") { isFilterFocused = true }
                .keyboardShortcut("f", modifiers: .command)
                .opacity(0)
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private func moveToFolderMenu(_ account: Account) -> some View {
        Menu("Move to Folder") {
            Button {
                attempt { try model.setFolder(of: account.id, to: nil) }
            } label: {
                if account.folderID == nil { Label("No Folder", systemImage: "checkmark") } else { Text("No Folder") }
            }
            if !model.folders.isEmpty { Divider() }
            ForEach(model.folders) { folder in
                Button {
                    attempt { try model.setFolder(of: account.id, to: folder.id) }
                } label: {
                    if account.folderID == folder.id { Label(folder.name, systemImage: "checkmark") } else { Text(folder.name) }
                }
            }
            Divider()
            Button("New Folder…") { namePrompt = .new(moving: account.id) }
        }
    }

    private func attempt(_ change: () throws -> Void) {
        do { try change() } catch { saveError = error.localizedDescription }
    }
}

struct AccountSidebarRow: View {
    let account: Account
    var isDuplicate = false
    /// Shown under All Accounts, so it's clear where each Account is filed.
    var folderName: String?

    var body: some View {
        HStack(spacing: 8) {
            LetterIcon(account: account, size: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(account.mainLine).lineLimit(1)
                if let second = account.secondLine {
                    Text(second)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            if isDuplicate {
                DuplicateBadge()
            }
            if let folderName {
                Text(folderName)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(.quaternary, in: Capsule())
            }
        }
        .padding(.vertical, 2)
    }
}
