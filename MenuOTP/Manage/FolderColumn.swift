import MenuOTPCore
import SwiftUI

/// The Accounts tab's first column, like Mail's mailbox list: All Accounts, each Folder and
/// No Folder, with counts. + adds a Folder and − deletes the selected one (after asking); right-click
/// a Folder to rename or delete it. Drop Accounts from the list onto a Folder (or No Folder) to move them.
struct FolderColumn: View {
    @Environment(AppModel.self) private var model
    @Environment(ManageNavigation.self) private var navigation
    @State private var namePrompt: FolderNamePrompt?
    @State private var folderToDelete: Folder?
    @State private var saveError: String?
    @State private var dropTarget: FolderSelection?

    private var selectedFolder: Folder? { model.folder(navigation.folder.folderID) }

    var body: some View {
        VStack(spacing: 0) {
            List(selection: Bindable(navigation).folder) {
                row("All Accounts", icon: "tray.full", count: model.accounts.count, tag: .all)
                Section("Folders") {
                    ForEach(model.folders) { folder in
                        row(folder.name, icon: "folder", count: model.accounts.in(.folder(folder.id)).count,
                            tag: .folder(folder.id))
                            .contextMenu {
                                // Paste URI with this Folder shown, so the new Account goes into it.
                                Button("Add new from URI…") {
                                    navigation.folder = .folder(folder.id)
                                    navigation.pendingRequest = .add(.pasteURI)
                                }
                                Divider()
                                Button("Rename…") { namePrompt = .rename(folder) }
                                Button("Delete “\(folder.name)”…", role: .destructive) { folderToDelete = folder }
                            }
                    }
                    if model.folders.isEmpty {
                        Text("Click + to add a Folder, e.g. Work or Personal.")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                            .selectionDisabled()
                    } else {
                        row("No Folder", icon: "tray", count: model.accounts.in(.unfiled).count, tag: .unfiled)
                    }
                }
            }
            .listStyle(.sidebar)

            Divider()
            HStack(spacing: 2) {
                Button { namePrompt = .new() } label: {
                    Image(systemName: "plus").frame(width: 24, height: 20)
                }
                .help("New Folder")
                .accessibilityLabel("New Folder")
                Button { folderToDelete = selectedFolder } label: {
                    Image(systemName: "minus").frame(width: 24, height: 20)
                }
                .help(selectedFolder.map { "Delete “\($0.name)”" } ?? "Select a Folder to delete it")
                .accessibilityLabel("Delete Folder")
                .disabled(selectedFolder == nil)
                Spacer()
            }
            .buttonStyle(.borderless)
            .padding(6)
            .disabled(model.loadError != nil)
        }
        // A deleted Folder can't stay selected.
        .onChange(of: model.folders) {
            if case .folder(let id) = navigation.folder, model.folder(id) == nil { navigation.folder = .all }
            if model.folders.isEmpty, navigation.folder == .unfiled { navigation.folder = .all }
        }
        .folderNamePrompt($namePrompt) { folder in navigation.folder = .folder(folder.id) } onError: { saveError = $0 }
        .confirmationDialog(
            "Delete the Folder “\(folderToDelete?.name ?? "")”?",
            isPresented: Binding(get: { folderToDelete != nil }, set: { if !$0 { folderToDelete = nil } }),
            titleVisibility: .visible,
            presenting: folderToDelete
        ) { folder in
            Button("Delete Folder", role: .destructive) {
                do { try model.deleteFolder(folder.id) } catch { saveError = error.localizedDescription }
            }
            Button("Cancel", role: .cancel) {}
        } message: { folder in
            let count = model.accounts.in(.folder(folder.id)).count
            Text(count == 0
                 ? "The Folder is empty."
                 : "Its \(count == 1 ? "Account is" : "\(count) Accounts are") kept, under No Folder.")
        }
        .alert("Couldn’t save the change", isPresented: Binding(get: { saveError != nil }, set: { if !$0 { saveError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(saveError ?? "")
        }
    }

    private func row(_ title: String, icon: String, count: Int, tag: FolderSelection) -> some View {
        HStack {
            Label(title, systemImage: icon)
            Spacer()
            Text("\(count)").foregroundStyle(.secondary).monospacedDigit()
        }
        .tag(tag)
        .listRowBackground(dropTarget == tag ? RoundedRectangle(cornerRadius: 5).fill(Color.accentColor.opacity(0.25)) : nil)
        .dropDestination(for: String.self) { items, _ in
            guard tag != .all else { return false }
            let ids = items.compactMap(UUID.init(uuidString:))
            guard !ids.isEmpty else { return false }
            do {
                for id in ids { try model.setFolder(of: id, to: tag.folderID) }
            } catch {
                saveError = error.localizedDescription
            }
            return true
        } isTargeted: { targeted in
            if targeted, tag != .all { dropTarget = tag } else if dropTarget == tag { dropTarget = nil }
        }
    }
}

/// Asking for a Folder's name: a new Folder (optionally moving an Account into it) or a rename.
enum FolderNamePrompt {
    case new(moving: Account.ID? = nil)
    case rename(Folder)
}

private struct FolderNamePromptModifier: ViewModifier {
    @Binding var prompt: FolderNamePrompt?
    let onCreated: (Folder) -> Void
    let onError: (String) -> Void
    @Environment(AppModel.self) private var model
    @State private var name = ""

    func body(content: Content) -> some View {
        content
            .onChange(of: prompt != nil) { _, isShown in
                guard isShown else { return }
                if case .rename(let folder) = prompt { name = folder.name } else { name = "" }
            }
            .alert(isRename ? "Rename Folder" : "New Folder",
                   isPresented: Binding(get: { prompt != nil }, set: { if !$0 { prompt = nil } })) {
                TextField("Name", text: $name)
                Button(isRename ? "Rename" : "Create") { save() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("For example Work, Personal or Testing.")
            }
    }

    private var isRename: Bool {
        if case .rename = prompt { return true }
        return false
    }

    private func save() {
        do {
            switch prompt {
            case .new(let moving):
                let folder = try model.addFolder(named: name)
                if let moving { try model.setFolder(of: moving, to: folder.id) }
                onCreated(folder)
            case .rename(let folder):
                try model.renameFolder(folder.id, to: name)
            case nil:
                break
            }
        } catch {
            onError(error.localizedDescription)
        }
        prompt = nil
    }
}

extension View {
    /// Shows the name alert for `prompt`; `onCreated` gets a newly created Folder.
    func folderNamePrompt(_ prompt: Binding<FolderNamePrompt?>,
                          onCreated: @escaping (Folder) -> Void = { _ in },
                          onError: @escaping (String) -> Void) -> some View {
        modifier(FolderNamePromptModifier(prompt: prompt, onCreated: onCreated, onError: onError))
    }
}
