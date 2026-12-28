import AppIntents
import SwiftUI
import WidgetKit

/// Recent chats and unread messages.
struct ChatsWidget: Widget {
    var body: some WidgetConfiguration {
        // The system saves this name with every widget a family has added, so it can never change.
        AppIntentConfiguration(kind: "ChatsWidget", intent: ChatsWidgetIntent.self, provider: ChatsProvider()) { entry in
            ChatsWidgetView(entry: entry)
        }
        .configurationDisplayName("Chats")
        .description("Recent chats and unread messages. Tap a chat to open it.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryInline])
    }
}

/// The widget's setting: show the last message, or only who wrote.
struct ChatsWidgetIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Chats"
    static let description = IntentDescription("Your recent chats.")

    /// Off keeps message text off a Home Screen others can see.
    @Parameter(title: "Show messages", default: true)
    var showMessages: Bool
}

// MARK: - ChatsProvider

/// Tells the system what the widget shows, and when.
struct ChatsProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> ChatsEntry {
        ChatsEntry(date: .now, chats: WidgetSnapshot.Chat.samples, showMessages: true, hasApp: true)
    }

    /// For the widget gallery, which shows samples as long as there are no chats.
    func snapshot(for configuration: ChatsWidgetIntent, in context: Context) async -> ChatsEntry {
        let entry = entry(for: configuration)
        return context.isPreview && entry.chats.isEmpty ? placeholder(in: context) : entry
    }

    /// The app reloads the widget whenever chats change, so one entry is enough.
    func timeline(for configuration: ChatsWidgetIntent, in context: Context) async -> Timeline<ChatsEntry> {
        Timeline(entries: [entry(for: configuration)], policy: .never)
    }

    private func entry(for configuration: ChatsWidgetIntent) -> ChatsEntry {
        let snapshot = WidgetStore.loadSnapshot()
        return ChatsEntry(date: .now, chats: snapshot?.chats ?? [], showMessages: configuration.showMessages,
                          hasApp: snapshot != nil)
    }
}
