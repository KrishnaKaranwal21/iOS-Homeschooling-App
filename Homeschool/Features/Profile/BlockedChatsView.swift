import SwiftUI

/// Chats the parent blocked, with a way to unblock them.
struct BlockedChatsView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let blocked = state.chats.blockedThreads
        ScrollView {
            VStack(spacing: 18) {
                if blocked.isEmpty {
                    emptyText
                } else {
                    ProfileCard {
                        VStack(spacing: 12) {
                            ForEach(blocked) { thread in
                                row(for: thread)
                                if thread.id != blocked.last?.id { ProfileDivider() }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
        }
        .background(Theme.background)
        .navigationTitle("Blocked chats")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var emptyText: some View {
        VStack(spacing: 8) {
            Image(systemName: "nosign")
                .scaledFont(36)
                .foregroundStyle(Theme.tabIconInactive)
            Text("No blocked chats")
                .scaledFont(18, weight: .bold, maxScale: 1.2)
                .foregroundStyle(Theme.ink)
            Text("People you block can’t message you. They show up here so you can unblock them.")
                .scaledFont(15, maxScale: 1.3)
                .foregroundStyle(Theme.gatherText)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 80)
        .padding(.horizontal, 24)
    }

    private func row(for thread: ChatThread) -> some View {
        HStack(spacing: 14) {
            ChatAvatar(thread: thread, size: 44)
            Text(thread.title)
                .scaledFont(17, maxScale: 1.25)
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
            Spacer(minLength: 8)
            SmallCapsuleButton(title: "Unblock", color: Theme.lavender) { state.chats.toggleBlock(thread.id) }
        }
    }
}
