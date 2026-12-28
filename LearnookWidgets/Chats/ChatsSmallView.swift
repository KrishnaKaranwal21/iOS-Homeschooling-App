import SwiftUI

/// The small widget: the number of unread chats and the latest chat.
struct ChatsSmallView: View {
    let entry: ChatsEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: "bubble.left.and.bubble.right.fill")
                    .font(.title3)
                    .foregroundStyle(Theme.accent)
                Spacer()
                if entry.unreadChats > 0 { UnreadBadge(count: entry.unreadChats) }
            }
            Spacer(minLength: 0)
            if let chat = entry.chats.first {
                HStack(spacing: 6) {
                    ChatPicture(chat: chat, size: 26)
                    title(chat.title).lineLimit(1)
                }
                Text(entry.message(of: chat, ifNothingNew: "Tap to open"))
                    .font(.caption)
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(2)
            } else {
                title(entry.hasApp ? "No chats yet" : "Open Learnook")
            }
        }
        .fillsWidget()
        .widgetURL(entry.chats.first.map { WidgetLink.chat($0.id) } ?? WidgetLink.chats)
    }

    private func title(_ text: String) -> some View {
        Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
    }
}
