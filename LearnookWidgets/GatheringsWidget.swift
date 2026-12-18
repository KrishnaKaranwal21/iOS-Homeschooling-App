import SwiftUI
import WidgetKit

/// Upcoming gatherings: the family's own first (going, hosting, saved), then others nearby.
struct GatheringsEntry: TimelineEntry {
    let date: Date
    let events: [WidgetSnapshot.Event]
    let hasApp: Bool

    var upcoming: [WidgetSnapshot.Event] { events.filter { $0.end > date } }
}

struct GatheringsProvider: TimelineProvider {
    func placeholder(in context: Context) -> GatheringsEntry {
        GatheringsEntry(date: .now, events: WidgetSnapshot.Event.samples, hasApp: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (GatheringsEntry) -> Void) {
        let snapshot = WidgetStore.loadSnapshot()
        completion(context.isPreview && (snapshot?.events ?? []).isEmpty ? placeholder(in: context)
                   : GatheringsEntry(date: .now, events: snapshot?.events ?? [], hasApp: snapshot != nil))
    }

    /// Now, then as each gathering ends, so a finished one leaves the widget on its own.
    func getTimeline(in context: Context, completion: @escaping (Timeline<GatheringsEntry>) -> Void) {
        let snapshot = WidgetStore.loadSnapshot()
        let events = snapshot?.events ?? []
        let dates = [Date.now] + events.map(\.end).filter { $0 > .now }.sorted().prefix(6)
        completion(Timeline(entries: dates.map { GatheringsEntry(date: $0, events: events, hasApp: snapshot != nil) },
                            policy: .atEnd))
    }
}

struct GatheringsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "GatheringsWidget", provider: GatheringsProvider()) { entry in
            GatheringsView(entry: entry)
        }
        .configurationDisplayName("Gatherings")
        .description("Your next gatherings, with the ones you’re going to first.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryInline])
    }
}

struct GatheringsView: View {
    let entry: GatheringsEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        content.containerBackground(for: .widget) { WidgetTheme.background }
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .accessoryRectangular:
            if let next = entry.upcoming.first {
                VStack(alignment: .leading, spacing: 1) {
                    Text(next.title).font(.headline).lineLimit(1).widgetAccentable()
                    Text(next.start, format: .dateTime.weekday(.abbreviated).day().hour().minute()).font(.caption)
                    Text(next.place).font(.caption).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .widgetURL(WidgetLink.event(next.id))
            } else {
                Text("No gatherings coming up").font(.caption)
            }
        case .accessoryInline:
            if let next = entry.upcoming.first {
                Text("\(next.title) · \(next.start.formatted(.dateTime.weekday(.abbreviated).hour()))")
            } else {
                Text("No gatherings coming up")
            }
        case .systemSmall:
            small
        default:
            list(limit: family == .systemLarge ? 5 : 2)
        }
    }

    private var small: some View {
        Group {
            if let next = entry.upcoming.first {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .top) {
                        DateBlock(date: next.start)
                        Spacer(minLength: 0)
                        Image(systemName: next.symbol).font(.title3).foregroundStyle(WidgetTheme.accent)
                    }
                    Spacer(minLength: 0)
                    Status(event: next)
                    Text(next.title).font(.subheadline.weight(.semibold)).foregroundStyle(WidgetTheme.ink)
                        .lineLimit(2).minimumScaleFactor(0.85)
                    Text("\(next.start.formatted(date: .omitted, time: .shortened)) · \(next.place)")
                        .font(.caption2).foregroundStyle(WidgetTheme.secondary).lineLimit(1)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .widgetURL(WidgetLink.event(next.id))
            } else {
                empty
            }
        }
    }

    private func list(limit: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Gatherings", systemImage: "calendar").font(.headline).foregroundStyle(WidgetTheme.ink)
                Spacer()
                if entry.upcoming.count > limit {
                    Text("+\(entry.upcoming.count - limit)").font(.caption.weight(.semibold))
                        .foregroundStyle(WidgetTheme.secondary)
                }
            }
            if entry.upcoming.isEmpty {
                Spacer(minLength: 0)
                empty
                Spacer(minLength: 0)
            } else {
                ForEach(entry.upcoming.prefix(limit)) { event in
                    Link(destination: WidgetLink.event(event.id)) { row(event) }
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(WidgetLink.gatherings)
    }

    private func row(_ event: WidgetSnapshot.Event) -> some View {
        HStack(spacing: 10) {
            DateBlock(date: event.start)
            VStack(alignment: .leading, spacing: 2) {
                Text(event.title).font(.subheadline.weight(.semibold)).foregroundStyle(WidgetTheme.ink).lineLimit(1)
                Text("\(event.start.formatted(date: .omitted, time: .shortened)) · \(event.place)")
                    .font(.caption).foregroundStyle(WidgetTheme.secondary).lineLimit(1)
            }
            Spacer(minLength: 4)
            Status(event: event)
        }
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: "calendar.badge.plus").font(.title2).foregroundStyle(WidgetTheme.accent)
            Text(entry.hasApp ? "No gatherings coming up." : "Open Learnook to find gatherings.")
                .font(.subheadline.weight(.semibold)).foregroundStyle(WidgetTheme.ink)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .widgetURL(WidgetLink.gatherings)
    }
}

/// "18 / DEC" in a lilac block, like a calendar page.
struct DateBlock: View {
    let date: Date

    var body: some View {
        VStack(spacing: 0) {
            Text(date, format: .dateTime.weekday(.abbreviated)).font(.system(size: 9, weight: .bold))
                .textCase(.uppercase).foregroundStyle(WidgetTheme.accent)
            Text(date, format: .dateTime.day()).font(.title3.bold()).foregroundStyle(WidgetTheme.deep)
        }
        .frame(width: 42, height: 42)
        .background(WidgetTheme.lilac, in: .rect(cornerRadius: 10))
    }
}

/// "Going", "Hosting" or "Saved", when the family has a link to the gathering.
struct Status: View {
    let event: WidgetSnapshot.Event

    var body: some View {
        if let text = event.isHosting ? "Hosting" : event.isGoing ? "Going" : event.isSaved ? "Saved" : nil {
            Text(text).font(.caption2.weight(.semibold))
                .foregroundStyle(event.isGoing || event.isHosting ? Color.white : WidgetTheme.deep)
                .padding(.horizontal, 7).padding(.vertical, 2)
                .background(event.isGoing || event.isHosting ? WidgetTheme.accent : WidgetTheme.lilac, in: .capsule)
        }
    }
}

extension WidgetSnapshot.Event {
    static let samples: [WidgetSnapshot.Event] = [
        .init(id: "a", title: "Nature walk at the lake", start: .now.addingTimeInterval(86_400),
              end: .now.addingTimeInterval(90_000), place: "Potheri", symbol: "leaf", isGoing: true, isSaved: false,
              isHosting: false),
        .init(id: "b", title: "Maths games", start: .now.addingTimeInterval(3 * 86_400),
              end: .now.addingTimeInterval(3 * 86_400 + 3_600), place: "Online", symbol: "function", isGoing: false,
              isSaved: true, isHosting: false)
    ]
}
