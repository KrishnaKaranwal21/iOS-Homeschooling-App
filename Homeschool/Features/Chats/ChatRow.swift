import SwiftUI

/// One chat in the list: who it is with, the last message, its time, and how many messages are unread.
struct ChatRow: View {
    let thread: ChatThread
    @Environment(AppState.self) private var state

    var body: some View {
        HStack(spacing: 14) {
            ChatAvatar(thread: thread, size: 56)
            VStack(alignment: .leading, spacing: 4) {
                titleLine
                lastMessageLine
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 6) {
                // A new chat has no messages, so no time to show yet.
                if !thread.messages.isEmpty {
                    Text(ChatFormat.listTime(thread.lastDate))
                        .scaledFont(13, maxScale: 1.2)
                        .foregroundStyle(thread.hasUnread && !thread.isMuted ? Color(hex: 0x5B6B2F) : Theme.secondary)
                }
                symbols
            }
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }

    private var titleLine: some View {
        HStack(spacing: 6) {
            Text(thread.title)
                .scaledFont(17, weight: thread.hasUnread ? .semibold : .regular, maxScale: 1.2)
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
            if thread.isFavourite {
                Image(systemName: "star.fill")
                    .scaledFont(11)
                    .foregroundStyle(Theme.tabIconInactive)
            }
            // The colours of the first three lists it is in.
            ForEach(state.chats.customLabels.filter { thread.labelIDs.contains($0.id) }.prefix(3)) { list in
                ListColorDot(color: list.color, size: 9)
            }
        }
    }

    private var lastMessageLine: some View {
        HStack(spacing: 5) {
            if let last = thread.messages.last, last.isMine { ReadTicks(status: last.status) }
            Text(thread.preview)
                .scaledFont(15, maxScale: 1.2)
                .foregroundStyle(Theme.secondary)
                .lineLimit(1)
        }
    }

    private var symbols: some View {
        HStack(spacing: 6) {
            if thread.isPinned {
                Image(systemName: "pin.fill")
                    .scaledFont(12)
                    .foregroundStyle(Theme.secondary)
            }
            if thread.isMuted {
                Image(systemName: "bell.slash")
                    .scaledFont(14)
                    .foregroundStyle(Theme.secondary)
            }
            if thread.unreadCount > 0 {
                Text("\(thread.unreadCount)")
                    .scaledFont(13, weight: .semibold, maxScale: 1.1)
                    .foregroundStyle(Theme.ink)
                    .frame(minWidth: 24, minHeight: 24)
                    .padding(.horizontal, thread.unreadCount > 9 ? 4 : 0)
                    .background(Capsule().fill(thread.isMuted ? Theme.dotInactive : Theme.lavenderLight))
            } else if thread.markedUnread {
                Circle().fill(Theme.lavenderLight).frame(width: 14, height: 14)
            }
        }
        .frame(height: 24)
    }
}
