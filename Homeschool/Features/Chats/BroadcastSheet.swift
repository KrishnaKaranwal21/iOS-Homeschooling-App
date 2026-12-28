import SwiftUI

/// Sends one message to every chat in a list. Blocked chats are skipped.
struct BroadcastSheet: View {
    let label: ChatLabel

    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @State private var message = ""
    @FocusState private var isWriting: Bool

    var body: some View {
        let chats = state.chats.threads(for: label)
        let reachableCount = chats.count { !$0.isBlocked }
        NavigationStack {
            VStack(spacing: 0) {
                List {
                    Section {
                        if chats.isEmpty {
                            Text("No chats are in this list yet.")
                                .foregroundStyle(Theme.secondary)
                        }
                        ForEach(chats) { row(for: $0) }
                    } header: {
                        Text("To everyone in \(label.name) (\(reachableCount))")
                    } footer: {
                        Text("Each chat gets its own copy, and replies come back to that chat only.")
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                messageBar(reachableCount: reachableCount)
            }
            .background(Theme.background)
            .navigationTitle("Send to \(label.name)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .onAppear { isWriting = true }
        }
        .presentationDetents([.large])
    }

    private func row(for chat: ChatThread) -> some View {
        HStack(spacing: 12) {
            ChatAvatar(thread: chat, size: 38)
            Text(chat.title).foregroundStyle(Theme.ink)
            Spacer()
            if chat.isBlocked {
                Text("Blocked, skipped")
                    .scaledFont(12, maxScale: 1.2)
                    .foregroundStyle(Theme.secondary)
            }
        }
    }

    private func messageBar(reachableCount: Int) -> some View {
        let canSend = !message.isBlank && reachableCount > 0
        return HStack(alignment: .bottom, spacing: 10) {
            TextField("Message", text: $message, axis: .vertical)
                .lineLimit(1...4)
                .scaledFont(17, maxScale: 1.3)
                .focused($isWriting)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .frame(minHeight: 42)
                .background(Theme.field, in: .rect(cornerRadius: 21))
            Button(action: send) {
                Image(systemName: "paperplane.fill")
                    .scaledFont(16, weight: .bold)
                    .foregroundStyle(canSend ? .white : Theme.secondary)
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(canSend ? Theme.buttonFill : Theme.field))
            }
            .buttonStyle(.plain)
            .disabled(!canSend)
            .accessibilityLabel("Send to \(reachableCount) chats")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Theme.background)
    }

    private func send() {
        state.chats.broadcast(message, to: label.id)
        dismiss()
    }
}
