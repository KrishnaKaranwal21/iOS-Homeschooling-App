import WidgetKit

/// What the chats widget shows until the app sends something new.
struct ChatsEntry: TimelineEntry {
    let date: Date
    let chats: [WidgetSnapshot.Chat]
    let showMessages: Bool
    /// False until the app has been opened for the first time.
    let hasApp: Bool

    /// Chats with something unread, not counting muted ones (as the app's tab badge does).
    var unreadChats: Int { chats.filter { $0.unread > 0 && !$0.isMuted }.count }

    /// The last message, or only that there is a new one when the family keeps messages off the Home Screen.
    func message(of chat: WidgetSnapshot.Chat, ifNothingNew text: String) -> String {
        if showMessages { return chat.preview }
        return chat.unread > 0 ? "New message" : text
    }
}

extension WidgetSnapshot.Chat {
    /// For the widget gallery.
    static let samples = [
        WidgetSnapshot.Chat(id: UUID(), title: "Aditi Joshi", initials: "AJ", isGroup: false,
                            preview: "See you at the lake!", lastDate: .now,
                            unread: 2, isMuted: false, isPinned: true),
        WidgetSnapshot.Chat(id: UUID(), title: "Nature club", initials: "NC", isGroup: true,
                            preview: "Amit: Bring a notebook", lastDate: .now.addingTimeInterval(-3_600),
                            unread: 0, isMuted: false, isPinned: false)
    ]
}
