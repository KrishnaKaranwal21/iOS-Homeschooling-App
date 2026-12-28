import SwiftUI
import WidgetKit

/// Upcoming gatherings: the family's own first (going, hosting, saved), then others nearby.
struct GatheringsWidget: Widget {
    var body: some WidgetConfiguration {
        // The system saves this name with every widget a family has added, so it can never change.
        StaticConfiguration(kind: "GatheringsWidget", provider: GatheringsProvider()) { entry in
            GatheringsWidgetView(entry: entry)
        }
        .configurationDisplayName("Gatherings")
        .description("Your next gatherings, with the ones you’re going to first.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryInline])
    }
}

// MARK: - GatheringsProvider

/// Tells the system what the widget shows, and when.
struct GatheringsProvider: TimelineProvider {
    func placeholder(in context: Context) -> GatheringsEntry {
        GatheringsEntry(date: .now, events: WidgetSnapshot.Event.samples, hasApp: true)
    }

    /// For the widget gallery, which shows samples as long as there are no gatherings.
    func getSnapshot(in context: Context, completion: @escaping (GatheringsEntry) -> Void) {
        let entry = GatheringsEntry(date: .now, snapshot: WidgetStore.loadSnapshot())
        completion(context.isPreview && entry.events.isEmpty ? placeholder(in: context) : entry)
    }

    /// Now, then as each gathering ends, so a finished one leaves the widget by itself.
    func getTimeline(in context: Context, completion: @escaping (Timeline<GatheringsEntry>) -> Void) {
        let snapshot = WidgetStore.loadSnapshot()
        let endings = (snapshot?.events ?? []).map(\.end).filter { $0 > .now }.sorted().prefix(6)
        let entries = ([.now] + endings).map { GatheringsEntry(date: $0, snapshot: snapshot) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}
