import AppIntents
import SwiftUI
import WidgetKit

/// The Chats widget's setting: show the last message, or only who wrote.
struct ChatsWidgetIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Chats"
    static let description = IntentDescription("Your recent chats.")

    /// Off keeps message text off a Home Screen others can see.
    @Parameter(title: "Show messages", default: true)
    var showMessages: Bool
}

struct ChatsEntry: TimelineEntry {
    let date: Date
    let chats: [WidgetSnapshot.Chat]
    let showMessages: Bool
    let hasApp: Bool

    /// Chats with something unread, not counting muted ones (as the app's tab badge does).
    var unreadChats: Int { chats.filter { $0.unread > 0 && !$0.isMuted }.count }
}

struct ChatsProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> ChatsEntry {
        ChatsEntry(date: .now, chats: WidgetSnapshot.Chat.samples, showMessages: true, hasApp: true)
    }

    func snapshot(for configuration: ChatsWidgetIntent, in context: Context) async -> ChatsEntry {
        let snapshot = WidgetStore.loadSnapshot()
        return context.isPreview && (snapshot?.chats ?? []).isEmpty ? placeholder(in: context)
            : entry(snapshot, configuration)
    }

    /// The app reloads the widget whenever chats change, so one entry is enough.
    func timeline(for configuration: ChatsWidgetIntent, in context: Context) async -> Timeline<ChatsEntry> {
        Timeline(entries: [entry(WidgetStore.loadSnapshot(), configuration)], policy: .never)
    }

    private func entry(_ snapshot: WidgetSnapshot?, _ configuration: ChatsWidgetIntent) -> ChatsEntry {
        ChatsEntry(date: .now, chats: snapshot?.chats ?? [], showMessages: configuration.showMessages,
                   hasApp: snapshot != nil)
    }
}

struct ChatsWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "ChatsWidget", intent: ChatsWidgetIntent.self, provider: ChatsProvider()) { entry in
            ChatsView(entry: entry)
        }
        .configurationDisplayName("Chats")
        .description("Recent chats and unread messages. Tap a chat to open it.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryInline])
    }
}

struct ChatsView: View {
    let entry: ChatsEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        content.containerBackground(for: .widget) { WidgetTheme.background }
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    Image(systemName: "bubble.left.and.bubble.right.fill").font(.caption)
                    Text("\(entry.unreadChats)").font(.title3.bold())
                }
            }
            .widgetAccentable()
            .widgetURL(WidgetLink.chats)
        case .accessoryInline:
            Text(entry.unreadChats == 0 ? "No new messages" : "\(entry.unreadChats) unread chat\(entry.unreadChats == 1 ? "" : "s")")
        case .systemSmall:
            small
        case .systemLarge:
            list(limit: 6)
        default:
            favourites
        }
    }

    /// Unread count and the latest chat.
    private var small: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: "bubble.left.and.bubble.right.fill").font(.title3).foregroundStyle(WidgetTheme.accent)
                Spacer()
                if entry.unreadChats > 0 { UnreadBadge(count: entry.unreadChats) }
            }
            Spacer(minLength: 0)
            if let chat = entry.chats.first {
                HStack(spacing: 6) {
                    Avatar(chat: chat, size: 26)
                    Text(chat.title).font(.subheadline.weight(.semibold)).foregroundStyle(WidgetTheme.ink).lineLimit(1)
                }
                Text(entry.showMessages ? chat.preview : (chat.unread > 0 ? "New message" : "Tap to open"))
                    .font(.caption).foregroundStyle(WidgetTheme.secondary).lineLimit(2)
            } else {
                Text(entry.hasApp ? "No chats yet" : "Open Learnook").font(.subheadline.weight(.semibold))
                    .foregroundStyle(WidgetTheme.ink)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(entry.chats.first.map { WidgetLink.chat($0.id) } ?? WidgetLink.chats)
    }

    /// Up to four people to tap, like WhatsApp's favourites widget.
    private var favourites: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            if entry.chats.isEmpty {
                Spacer(minLength: 0)
                Text("No chats yet").font(.subheadline).foregroundStyle(WidgetTheme.secondary)
                Spacer(minLength: 0)
            } else {
                Spacer(minLength: 0)
                HStack(alignment: .top, spacing: 0) {
                    ForEach(entry.chats.prefix(4)) { chat in
                        Link(destination: WidgetLink.chat(chat.id)) {
                            VStack(spacing: 4) {
                                Avatar(chat: chat, size: 52)
                                    .overlay(alignment: .topTrailing) {
                                        if chat.unread > 0 { UnreadBadge(count: chat.unread).offset(x: 6, y: -4) }
                                    }
                                Text(firstName(chat)).font(.caption.weight(.medium)).foregroundStyle(WidgetTheme.ink)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    ForEach(0..<max(0, 4 - entry.chats.prefix(4).count), id: \.self) { _ in Color.clear.frame(maxWidth: .infinity) }
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(WidgetLink.chats)
    }

    private func list(limit: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            if entry.chats.isEmpty {
                Spacer(minLength: 0)
                Text("No chats yet").font(.subheadline).foregroundStyle(WidgetTheme.secondary)
                Spacer(minLength: 0)
            } else {
                ForEach(entry.chats.prefix(limit)) { chat in
                    Link(destination: WidgetLink.chat(chat.id)) { row(chat) }
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(WidgetLink.chats)
    }

    private var header: some View {
        HStack {
            Label("Chats", systemImage: "bubble.left.and.bubble.right").font(.headline).foregroundStyle(WidgetTheme.ink)
            Spacer()
            if entry.unreadChats > 0 {
                Text("\(entry.unreadChats) unread").font(.caption.weight(.semibold)).foregroundStyle(WidgetTheme.accent)
            }
        }
    }

    private func row(_ chat: WidgetSnapshot.Chat) -> some View {
        HStack(spacing: 10) {
            Avatar(chat: chat, size: 38)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(chat.title).font(.subheadline.weight(chat.unread > 0 ? .bold : .semibold))
                        .foregroundStyle(WidgetTheme.ink).lineLimit(1)
                    if chat.isMuted { Image(systemName: "speaker.slash.fill").font(.caption2).foregroundStyle(WidgetTheme.secondary) }
                    Spacer(minLength: 4)
                    if let date = chat.lastDate {
                        Text(date, format: Calendar.current.isDateInToday(date)
                             ? .dateTime.hour().minute() : .dateTime.day().month(.abbreviated))
                            .font(.caption2).foregroundStyle(chat.unread > 0 ? WidgetTheme.accent : WidgetTheme.secondary)
                    }
                }
                HStack {
                    Text(entry.showMessages ? chat.preview : (chat.unread > 0 ? "New message" : " "))
                        .font(.caption).foregroundStyle(WidgetTheme.secondary).lineLimit(1)
                    Spacer(minLength: 4)
                    if chat.unread > 0 { UnreadBadge(count: chat.unread) }
                    else if chat.isPinned { Image(systemName: "pin.fill").font(.caption2).foregroundStyle(WidgetTheme.secondary) }
                }
            }
        }
    }

    private func firstName(_ chat: WidgetSnapshot.Chat) -> String {
        chat.isGroup ? chat.title : String(chat.title.split(separator: " ").first ?? Substring(chat.title))
    }
}

/// Initials in a soft circle, or a group symbol.
struct Avatar: View {
    let chat: WidgetSnapshot.Chat
    let size: CGFloat

    var body: some View {
        // The same colour every time for the same name.
        let colours = WidgetTheme.subject(chat.title.unicodeScalars.reduce(0) { $0 + Int($1.value) })
        ZStack {
            Circle().fill(colours.paper)
            if chat.isGroup {
                Image(systemName: "person.3.fill").font(.system(size: size * 0.32)).foregroundStyle(colours.ink)
            } else {
                Text(chat.initials).font(.system(size: size * 0.36, weight: .bold)).foregroundStyle(colours.ink)
            }
        }
        .frame(width: size, height: size)
    }
}

struct UnreadBadge: View {
    let count: Int

    var body: some View {
        Text(count > 99 ? "99+" : "\(count)").font(.caption2.bold()).foregroundStyle(.white)
            .padding(.horizontal, 6).frame(minWidth: 18, minHeight: 18)
            .background(WidgetTheme.accent, in: .capsule)
    }
}

extension WidgetSnapshot.Chat {
    static let samples: [WidgetSnapshot.Chat] = [
        .init(id: UUID(), title: "Aditi Joshi", initials: "AJ", isGroup: false, preview: "See you at the lake!",
              lastDate: .now, unread: 2, isMuted: false, isPinned: true),
        .init(id: UUID(), title: "Nature club", initials: "NC", isGroup: true, preview: "Amit: Bring a notebook",
              lastDate: .now.addingTimeInterval(-3_600), unread: 0, isMuted: false, isPinned: false)
    ]
}
