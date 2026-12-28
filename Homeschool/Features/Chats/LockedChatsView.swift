import SwiftUI

/// The chats hidden with "Chat lock". Swipe a chat to take the lock off.
struct LockedChatsView: View {
    let onOpen: (ChatThread.ID) -> Void

    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let chats = state.chats.lockedThreads
        NavigationStack {
            Group {
                if chats.isEmpty {
                    EmptyMessage(symbol: "lock", title: "No locked chats",
                                 text: "Turn on Chat lock in a chat's info to hide it here.")
                        .padding(40)
                } else {
                    List(chats) { chat in
                        Button { onOpen(chat.id) } label: { row(for: chat) }
                            .buttonStyle(.plain)
                            .swipeActions {
                                Button("Unlock", systemImage: "lock.open") { state.chats.toggleLock(chat.id) }
                                    .tint(Theme.tabSelected)
                            }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.background)
            .navigationTitle("Locked chats")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private func row(for chat: ChatThread) -> some View {
        HStack(spacing: 14) {
            ChatAvatar(thread: chat, size: 52)
            VStack(alignment: .leading, spacing: 3) {
                Text(chat.title)
                    .scaledFont(17, weight: .semibold, maxScale: 1.25)
                    .foregroundStyle(Theme.ink)
                Text(chat.preview)
                    .scaledFont(15, maxScale: 1.25)
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
            }
        }
        .contentShape(.rect)
    }
}
