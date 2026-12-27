import SwiftUI

/// The starred messages of one chat. Swipe one to take the star away.
struct StarredMessagesView: View {
    let threadID: ChatThread.ID
    @Environment(AppState.self) private var state

    var body: some View {
        let thread = state.chats.thread(threadID)
        let messages = thread?.starredMessages ?? []
        Group {
            if messages.isEmpty {
                EmptyMessage(symbol: "star", title: "No starred messages",
                             text: "Press and hold a message, then choose Star to keep it here.")
                    .padding(40)
            } else {
                List(messages) { message in
                    row(for: message, sender: message.isMine ? "You" : message.sender ?? thread?.title ?? "")
                        .swipeActions {
                            Button("Unstar", systemImage: "star.slash") { state.chats.toggleStar(message.id, in: threadID) }
                                .tint(Theme.tabSelected)
                        }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
        .navigationTitle("Starred messages")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(for message: ChatMessage, sender: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(sender)
                .scaledFont(13, weight: .semibold, maxScale: 1.2)
                .foregroundStyle(Theme.tabSelected)
            Text(text(of: message))
                .scaledFont(16, maxScale: 1.3)
                .foregroundStyle(Theme.ink)
            Text(message.date.formatted(date: .abbreviated, time: .shortened))
                .scaledFont(12, maxScale: 1.2)
                .foregroundStyle(Theme.secondary)
        }
        .padding(.vertical, 4)
    }

    private func text(of message: ChatMessage) -> String {
        guard message.text.isEmpty else { return message.text }
        return message.image == nil ? "Voice message" : "Photo"
    }
}
