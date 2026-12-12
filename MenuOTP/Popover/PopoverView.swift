import AppKit
import MenuOTPCore
import SwiftUI

/// The menubar popover, variant A "Classic list": header, scrolling rows, footer. 340×480.
struct PopoverView: View {
    static let size = CGSize(width: 340, height: 480)

    @Environment(AppModel.self) private var model
    @Environment(StatusItemController.self) private var popover
    @State private var query = ""
    @State private var selectedID: Account.ID?
    /// The Folder shown; remembered across openings and launches.
    @State private var folder: FolderSelection = Self.storedFolder
    @FocusState private var isFilterFocused: Bool

    /// The Accounts in the chosen Folder, in Vault order.
    private var inFolder: [Account] {
        if case .folder(let id) = folder, model.folder(id) == nil { return model.accounts }
        return model.accounts.in(folder)
    }

    /// The Accounts the Folder and the filter let through, in Vault order.
    private var visible: [Account] { inFolder.matching(query) }

    private static var storedFolder: FolderSelection {
        Preferences().popoverFolderID.map { .folder($0) } ?? .all
    }

    var body: some View {
        Group {
            // Built only while open: a TimelineView left ticking in the closed popover costs idle CPU.
            if popover.isOpen {
                ticking
            } else {
                Color.clear
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .background { quickCopyShortcuts }
        // Esc closes even when the filter field isn't focused.
        .onExitCommand { popover.close() }
        // Every time the popover opens: start from a clear filter with the field focused.
        .task(id: popover.openCount) {
            query = ""
            selectedID = visible.first?.id
            // The filter isn't focused on open; click it to search. AppKit may hand the first text field
            // focus when the popover becomes key, so drop it again once that has happened.
            isFilterFocused = false
            await Task.yield()
            isFilterFocused = false
        }
        .onChange(of: query) {
            selectedID = visible.first?.id
        }
        .onChange(of: folder) { _, folder in
            if case .folder(let id) = folder { Preferences().popoverFolderID = id } else { Preferences().popoverFolderID = nil }
            selectedID = visible.first?.id
        }
        #if DEBUG
        // The README demo drives the filter and the Folder (DemoMode).
        .onChange(of: DemoMode.Driver.shared.query) { _, text in if let text { query = text } }
        .onChange(of: DemoMode.Driver.shared.folder) { _, selection in if let selection { folder = selection } }
        #endif
        // A deleted Folder falls back to All.
        .onChange(of: model.folders, initial: true) {
            if case .folder(let id) = folder, model.folder(id) == nil { folder = .all }
        }
    }


    /// The popover's content, redrawn on whole seconds so Codes and rings change exactly at Period boundaries.
    private var ticking: some View {
        TimelineView(.periodic(from: Date(timeIntervalSince1970: Date.now.timeIntervalSince1970.rounded(.down)), by: 1)) { context in
            VStack(spacing: 0) {
                PopoverHeader(now: context.date, filter: FilterField(
                    query: $query,
                    isFocused: $isFilterFocused,
                    onMove: moveSelection,
                    onSubmit: copySelected,
                    onCancel: { popover.close() }
                ))
                if !model.folders.isEmpty {
                    FolderSwitcher(folders: model.folders, selection: $folder)
                }
                Divider()
                content(now: context.date)
                Divider()
                PopoverFooter()
            }
        }
    }

    /// ⌘1–⌘5 copy the first five visible Accounts while the popover is open (not global, so they
    /// don't take over tab switching in other apps).
    private var quickCopyShortcuts: some View {
        ForEach(1...5, id: \.self) { number in
            Button("Copy Account \(number)") { quickCopy(number) }
                .keyboardShortcut(KeyEquivalent(Character("\(number)")), modifiers: .command)
        }
        .opacity(0)
        .frame(width: 0, height: 0)
        .accessibilityHidden(true)
    }

    private func quickCopy(_ number: Int) {
        guard visible.indices.contains(number - 1) else { return }
        copyFromClick(visible[number - 1])
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        if let error = model.loadError {
            VaultErrorView(message: error)
        } else if model.accounts.isEmpty {
            EmptyVaultView()
        } else if inFolder.isEmpty, case .folder(let id) = folder {
            Text("No Accounts in “\(model.folder(id)?.name ?? "")”")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if visible.isEmpty {
            Text("No matching Accounts")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(visible.enumerated()), id: \.element.id) { index, account in
                            AccountRow(
                                account: account,
                                code: account.code(at: now),
                                isSelected: account.id == selectedID,
                                isLastCopied: isLastCopied(account, now: now),
                                quickCopyNumber: index < 5 ? index + 1 : nil,
                                onCopy: { copyFromClick(account) },
                                onOpenLink: { popover.close() },
                                onEdit: { popover.edit(account.id) },
                                onRemove: { remove(account) }
                            )
                            .reorderable(account.id, enabled: query.isEmpty, onDrop: reorder)
                            .id(account.id)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .onChange(of: selectedID) { _, id in
                    // No anchor: scroll only as far as needed to bring the row into view.
                    if let id { proxy.scrollTo(id) }
                }
            }
        }
    }

    /// Drops `draggedID` onto `targetID`'s place in the Vault order (only offered while unfiltered).
    private func reorder(_ draggedID: Account.ID, onto targetID: Account.ID) {
        let ids = inFolder.map(\.id)
        guard draggedID != targetID,
              let from = ids.firstIndex(of: draggedID),
              let to = ids.firstIndex(of: targetID) else { return }
        do {
            try model.move(fromOffsets: IndexSet(integer: from), toOffset: from < to ? to + 1 : to, among: ids)
        } catch {
            let alert = NSAlert()
            alert.messageText = "Couldn’t save the new order"
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
    }

    /// Asks before removing, as in the Manage window: the Account's Codes are lost.
    private func remove(_ account: Account) {
        popover.close()
        let alert = NSAlert()
        alert.messageText = DeleteConfirmation.title("Remove", account)
        alert.informativeText = DeleteConfirmation.warning
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Remove").hasDestructiveAction = true
        alert.addButton(withTitle: "Cancel")
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        do {
            try model.delete(account.id)
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    private func moveSelection(by offset: Int) {
        selectedID = visible.map(\.id).selection(movingFrom: selectedID, by: offset)
    }

    /// Return copies and closes, so focus goes straight back to the app the Code is pasted into.
    private func copySelected() {
        guard let account = visible.first(where: { $0.id == selectedID }) ?? visible.first else { return }
        copy(account)
        popover.closeAfterCopy()
    }

    /// A click (or ⌘1–⌘5) copies, then closes the popover (Close on copy, the default) or keeps it open.
    private func copyFromClick(_ account: Account) {
        if Preferences().closeOnCopy {
            copy(account)
            popover.closeAfterCopy()
        } else {
            copyKeepingPopoverOpen(account)
        }
    }

    private func copyKeepingPopoverOpen(_ account: Account) {
        copy(account)
        // Clicking a row takes focus off the filter field.
        isFilterFocused = false
        NSApp.keyWindow?.makeFirstResponder(nil)
    }

    private func copy(_ account: Account) {
        selectedID = account.id
        // Generate at the moment of the copy, not the last tick.
        Clipboard.copy(account.code(at: .now))
        model.noteCopied(account.id)
    }

    private func isLastCopied(_ account: Account, now: Date) -> Bool {
        guard let last = model.lastCopied, last.id == account.id else { return false }
        return now.timeIntervalSince(last.at) < AppModel.lastCopiedTagDuration
    }
}

private extension View {
    /// Lets a row be dragged onto another to reorder the Vault, with a line marking the drop target.
    @ViewBuilder
    func reorderable(_ id: Account.ID, enabled: Bool, onDrop: @escaping (Account.ID, Account.ID) -> Void) -> some View {
        if enabled {
            modifier(ReorderableRow(id: id, onDrop: onDrop))
        } else {
            self
        }
    }
}

private struct ReorderableRow: ViewModifier {
    let id: Account.ID
    let onDrop: (Account.ID, Account.ID) -> Void
    @State private var isTargeted = false

    func body(content: Content) -> some View {
        content
            .draggable(id.uuidString)
            .dropDestination(for: String.self) { items, _ in
                guard let dragged = items.first.flatMap(UUID.init(uuidString:)) else { return false }
                onDrop(dragged, id)
                return true
            } isTargeted: { isTargeted = $0 }
            .overlay(alignment: .top) {
                if isTargeted {
                    Rectangle().fill(Color.accentColor).frame(height: 2).padding(.horizontal, 8)
                }
            }
    }
}

/// The popover's Folder switcher: All, then each Folder, one click each. Scrolls sideways when long.
private struct FolderSwitcher: View {
    let folders: [Folder]
    @Binding var selection: FolderSelection

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                chip("All", .all)
                ForEach(folders) { folder in
                    chip(folder.name, .folder(folder.id))
                }
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 8)
        }
    }

    private func chip(_ title: String, _ value: FolderSelection) -> some View {
        let isSelected = selection == value
        return Button {
            selection = value
        } label: {
            Text(title)
                .font(.caption.weight(isSelected ? .semibold : .regular))
                .lineLimit(1)
                .padding(.horizontal, 9)
                .padding(.vertical, 3)
                .background(isSelected ? Color.accentColor.opacity(0.2) : Color.primary.opacity(0.06), in: Capsule())
                .foregroundStyle(isSelected ? Color.accentColor : Color.primary)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct VaultErrorView: View {
    let message: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "exclamationmark.lock").font(.system(size: 32)).foregroundStyle(.orange)
            Text(message).multilineTextAlignment(.center).font(.callout)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
