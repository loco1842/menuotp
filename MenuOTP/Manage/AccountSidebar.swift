import MenuOTPCore
import SwiftUI

/// The Manage window's Account list: a Folder picker (with New, Rename and Delete Folder), a filter
/// field (⌘F; Esc clears it), then the Accounts in that Folder matching the filter with letter icon, main line, second line and Duplicate badge.
/// Dragging reorders them in the Vault, which the popover shows in the same order.
struct AccountSidebar: View {
    @Binding var selection: Account.ID?
    @Environment(AppModel.self) private var model
    @Environment(ManageNavigation.self) private var navigation
    @State private var saveError: String?
    @State private var namePrompt: FolderNamePrompt?
    @State private var folderName = ""
    @State private var confirmsDeleteFolder = false
    @State private var query = ""
    @FocusState private var isFilterFocused: Bool

    private enum FolderNamePrompt {
        /// A new Folder; when started from an Account's Move to Folder menu, that Account moves into it.
        case new(moving: Account.ID? = nil)
        case rename(Folder)
    }

    private var inFolder: [Account] { model.accounts.in(navigation.folder) }

    /// The Accounts in the Folder whose Display Name, Issuer or Label contains the filter text.
    private var visible: [Account] { inFolder.matching(query) }

    private var selectedFolder: Folder? {
        if case .folder(let id) = navigation.folder { return model.folder(id) }
        return nil
    }

    var body: some View {
        let duplicates = model.duplicateIDs
        VStack(spacing: 0) {
            folderBar
            filterField
            Divider()
            List(selection: $selection) {
                ForEach(visible) { account in
                    AccountSidebarRow(account: account, isDuplicate: duplicates.contains(account.id),
                                      folderName: navigation.folder == .all ? model.folder(account.folderID)?.name : nil)
                        .tag(account.id)
                        .contextMenu { moveToFolderMenu(account) }
                }
                .onMove { offsets, destination in
                    attempt { try model.move(fromOffsets: offsets, toOffset: destination, among: visible.map(\.id)) }
                }
            }
            .overlay {
                if visible.isEmpty, !inFolder.isEmpty, let needle = query.nonEmpty {
                    Text("No Accounts match “\(needle)”.")
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                        .padding()
                } else if inFolder.isEmpty, let folder = selectedFolder {
                    Text("No Accounts in “\(folder.name)”.\nAdd one with the + menu, or use Move to Folder.")
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                        .padding()
                }
            }
        }
        // A deleted Folder can't stay selected.
        .onChange(of: model.folders) {
            if case .folder(let id) = navigation.folder, model.folder(id) == nil { navigation.folder = .all }
        }
        .alert(namePromptTitle, isPresented: Binding(get: { namePrompt != nil }, set: { if !$0 { namePrompt = nil } })) {
            TextField("Name", text: $folderName)
            Button(namePromptAction) { saveFolderName() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("For example Work, Personal or Testing.")
        }
        .confirmationDialog(
            "Delete the Folder “\(selectedFolder?.name ?? "")”?",
            isPresented: $confirmsDeleteFolder,
            titleVisibility: .visible
        ) {
            Button("Delete Folder", role: .destructive) {
                if let folder = selectedFolder { attempt { try model.deleteFolder(folder.id) } }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Its Accounts are kept, and show under All Accounts without a Folder.")
        }
        .alert("Couldn’t save the change", isPresented: Binding(
            get: { saveError != nil },
            set: { if !$0 { saveError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(saveError ?? "")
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
        .padding(.horizontal, 8)
        .padding(.bottom, 8)
        .background {
            // ⌘F jumps to the filter.
            Button("Filter Accounts") { isFilterFocused = true }
                .keyboardShortcut("f", modifiers: .command)
                .opacity(0)
                .accessibilityHidden(true)
        }
    }

    /// The Folder picker and its actions menu.
    private var folderBar: some View {
        HStack(spacing: 6) {
            Picker("Folder", selection: Bindable(navigation).folder) {
                Text("All Accounts").tag(FolderSelection.all)
                if !model.folders.isEmpty { Divider() }
                ForEach(model.folders) { folder in
                    Text(folder.name).tag(FolderSelection.folder(folder.id))
                }
            }
            .labelsHidden()
            Menu {
                Button("New Folder…") { promptForName(.new()) }
                if let folder = selectedFolder {
                    Divider()
                    Button("Rename “\(folder.name)”…") { promptForName(.rename(folder)) }
                    Button("Delete “\(folder.name)”…", role: .destructive) { confirmsDeleteFolder = true }
                }
            } label: {
                Image(systemName: "folder.badge.gearshape")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("New, rename or delete Folders")
            .disabled(model.loadError != nil)
        }
        .padding(8)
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
            Button("New Folder…") { promptForName(.new(moving: account.id)) }
        }
    }

    private var namePromptTitle: String {
        if case .rename = namePrompt { return "Rename Folder" }
        return "New Folder"
    }

    private var namePromptAction: String {
        if case .rename = namePrompt { return "Rename" }
        return "Create"
    }

    private func promptForName(_ prompt: FolderNamePrompt) {
        if case .rename(let folder) = prompt { folderName = folder.name } else { folderName = "" }
        namePrompt = prompt
    }

    private func saveFolderName() {
        switch namePrompt {
        case .new(let moving):
            attempt {
                let folder = try model.addFolder(named: folderName)
                if let moving { try model.setFolder(of: moving, to: folder.id) }
                navigation.folder = .folder(folder.id)
            }
        case .rename(let folder):
            attempt { try model.renameFolder(folder.id, to: folderName) }
        case nil:
            break
        }
        namePrompt = nil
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
