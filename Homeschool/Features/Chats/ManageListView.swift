import SwiftUI

/// The page of one list: the chats in it, muting them all, and renaming or deleting the list.
struct ManageListView: View {
    let labelID: String

    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @State private var showAddChats = false
    @State private var editing: ChatLabel?
    @State private var confirmDelete = false

    private var list: ChatLabel? { state.chats.label(labelID) }

    var body: some View {
        Group {
            if let list { page(for: list) } else { Color.clear }
        }
        .background(Theme.background)
        .navigationTitle(list?.name ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let list, !list.isBuiltIn {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { confirmDelete = true } label: { Image(systemName: "trash") }
                        .accessibilityLabel("Delete list")
                    Button { editing = list } label: { Image(systemName: "pencil") }
                        .accessibilityLabel("Edit list")
                }
            }
        }
        .onChange(of: list == nil) { _, isGone in
            if isGone { dismiss() }
        }
        .sheet(isPresented: $showAddChats) { AddChatsToListSheet(labelID: labelID) }
        .sheet(item: $editing) { LabelEditorSheet(editing: $0) }
        .confirmationDialog("Delete this list?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete list", role: .destructive) {
                state.chats.removeLabel(labelID)
                state.chats.showToast("List was deleted")
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The chats stay. Only the list is removed.")
        }
    }

    private func page(for list: ChatLabel) -> some View {
        List {
            Section {
                addButton
                ForEach(state.chats.threads(for: list)) { chat in
                    HStack(spacing: 14) {
                        ChatAvatar(thread: chat, size: 48)
                        name(chat.title).lineLimit(1)
                    }
                    .swipeActions {
                        Button("Remove", systemImage: "minus.circle", role: .destructive) {
                            state.chats.setMember(false, threadID: chat.id, label: list)
                        }
                    }
                }
            } header: {
                Text("Included")
            } footer: {
                Text("Swipe a chat to remove it from this list.")
            }
            Section("Notifications") {
                Toggle("Mute notifications", isOn: Binding(get: { state.chats.isMuted(list) },
                                                           set: { state.chats.setMuted($0, for: list) }))
                    .tint(Theme.tabSelected)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
    }

    private var addButton: some View {
        Button { showAddChats = true } label: {
            HStack(spacing: 14) {
                RoundRowIcon(symbol: "plus").scaledFont(20, weight: .semibold)
                name("Add people or groups")
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private func name(_ text: String) -> some View {
        Text(text)
            .scaledFont(17, maxScale: 1.3)
            .foregroundStyle(Theme.ink)
    }
}
