import SwiftUI

/// The large widget: the six latest chats as a list.
struct ChatsLargeView: View {
    let entry: ChatsEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ChatsHeader(entry: entry)
            if entry.chats.isEmpty {
                Spacer(minLength: 0)
                NoChatsText()
            } else {
                ForEach(entry.chats.prefix(6)) { chat in
                    Link(destination: WidgetLink.chat(chat.id)) { row(chat) }
                }
            }
            Spacer(minLength: 0)
        }
        .fillsWidget()
        .widgetURL(WidgetLink.chats)
    }

    private func row(_ chat: WidgetSnapshot.Chat) -> some View {
        HStack(spacing: 10) {
            ChatPicture(chat: chat, size: 38)
            VStack(alignment: .leading, spacing: 2) {
                nameAndDate(chat)
                message(chat)
            }
        }
    }

    private func nameAndDate(_ chat: WidgetSnapshot.Chat) -> some View {
        HStack {
            Text(chat.title)
                .font(.subheadline.weight(chat.unread > 0 ? .bold : .semibold))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
            if chat.isMuted { symbol("speaker.slash.fill") }
            Spacer(minLength: 4)
            if let date = chat.lastDate {
                let isToday = Calendar.current.isDateInToday(date)
                Text(date, format: isToday ? .dateTime.hour().minute() : .dateTime.day().month(.abbreviated))
                    .font(.caption2)
                    .foregroundStyle(chat.unread > 0 ? Theme.accent : Theme.secondary)
            }
        }
    }

    private func message(_ chat: WidgetSnapshot.Chat) -> some View {
        HStack {
            // A space keeps the line, so every row is equally tall.
            Text(entry.message(of: chat, ifNothingNew: " "))
                .font(.caption)
                .foregroundStyle(Theme.secondary)
                .lineLimit(1)
            Spacer(minLength: 4)
            if chat.unread > 0 {
                UnreadBadge(count: chat.unread)
            } else if chat.isPinned {
                symbol("pin.fill")
            }
        }
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name).font(.caption2).foregroundStyle(Theme.secondary)
    }
}
