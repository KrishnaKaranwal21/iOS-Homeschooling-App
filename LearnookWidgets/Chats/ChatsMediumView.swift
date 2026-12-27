import SwiftUI

/// The medium widget: up to four people to tap, like WhatsApp's favourites widget.
struct ChatsMediumView: View {
    let entry: ChatsEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ChatsHeader(entry: entry)
            Spacer(minLength: 0)
            if entry.chats.isEmpty {
                NoChatsText()
            } else {
                people
            }
            Spacer(minLength: 0)
        }
        .fillsWidget()
        .widgetURL(WidgetLink.chats)
    }

    /// Always four columns, so one or two people stay on the left.
    private var people: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(entry.chats.prefix(4)) { chat in
                Link(destination: WidgetLink.chat(chat.id)) {
                    person(chat).frame(maxWidth: .infinity)
                }
            }
            ForEach(entry.chats.prefix(4).count..<4, id: \.self) { _ in
                Color.clear.frame(maxWidth: .infinity)
            }
        }
    }

    private func person(_ chat: WidgetSnapshot.Chat) -> some View {
        VStack(spacing: 4) {
            ChatPicture(chat: chat, size: 52)
                .overlay(alignment: .topTrailing) {
                    if chat.unread > 0 { UnreadBadge(count: chat.unread).offset(x: 6, y: -4) }
                }
            Text(shortName(of: chat))
                .font(.caption.weight(.medium))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
        }
    }

    /// The first name of a person, the whole name of a group.
    private func shortName(of chat: WidgetSnapshot.Chat) -> String {
        guard !chat.isGroup, let firstName = chat.title.split(separator: " ").first else { return chat.title }
        return String(firstName)
    }
}
