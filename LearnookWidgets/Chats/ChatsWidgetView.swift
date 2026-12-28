import SwiftUI
import WidgetKit

/// Picks the layout for the size of the widget.
struct ChatsWidgetView: View {
    let entry: ChatsEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            switch family {
            case .systemSmall: ChatsSmallView(entry: entry)
            case .systemLarge: ChatsLargeView(entry: entry)
            case .accessoryCircular: circular
            case .accessoryInline: Text(inlineText)
            default: ChatsMediumView(entry: entry)
            }
        }
        .containerBackground(for: .widget) { Theme.background }
    }

    // MARK: - Lock Screen

    private var circular: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                Image(systemName: "bubble.left.and.bubble.right.fill").font(.caption)
                Text("\(entry.unreadChats)").font(.title3.bold())
            }
        }
        .widgetAccentable()
        .widgetURL(WidgetLink.chats)
    }

    private var inlineText: String {
        switch entry.unreadChats {
        case 0: "No new messages"
        case 1: "1 unread chat"
        default: "\(entry.unreadChats) unread chats"
        }
    }
}
