import SwiftUI

/// "Chats" and the number of unread ones, at the top of the medium and the large widget.
struct ChatsHeader: View {
    let entry: ChatsEntry

    var body: some View {
        HStack {
            Label("Chats", systemImage: "bubble.left.and.bubble.right")
                .font(.headline)
                .foregroundStyle(Theme.ink)
            Spacer()
            if entry.unreadChats > 0 {
                Text("\(entry.unreadChats) unread")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.accent)
            }
        }
    }
}

struct NoChatsText: View {
    var body: some View {
        Text("No chats yet").font(.subheadline).foregroundStyle(Theme.secondary)
    }
}

/// The initials of a person, or a symbol for a group, in a soft circle.
struct ChatPicture: View {
    let chat: WidgetSnapshot.Chat
    let size: CGFloat

    /// The same name always gets the same colours.
    private var palette: SubjectCardPalette {
        .at(chat.title.unicodeScalars.reduce(0) { $0 + Int($1.value) })
    }

    var body: some View {
        ZStack {
            Circle().fill(palette.paper)
            if chat.isGroup {
                Image(systemName: "person.3.fill").font(.system(size: size * 0.32))
            } else {
                Text(chat.initials).font(.system(size: size * 0.36, weight: .bold))
            }
        }
        .foregroundStyle(palette.ink)
        .frame(width: size, height: size)
    }
}

struct UnreadBadge: View {
    let count: Int

    var body: some View {
        Text(count > 99 ? "99+" : "\(count)")
            .font(.caption2.bold())
            .foregroundStyle(.white)
            .padding(.horizontal, 6)
            .frame(minWidth: 18, minHeight: 18)
            .background(Theme.accent, in: .capsule)
    }
}
