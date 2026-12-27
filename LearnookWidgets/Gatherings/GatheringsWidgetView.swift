import SwiftUI
import WidgetKit

/// Picks the layout for the size of the widget.
struct GatheringsWidgetView: View {
    let entry: GatheringsEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            switch family {
            case .systemSmall: GatheringsSmallView(entry: entry)
            case .systemLarge: GatheringsListView(entry: entry, rows: 5)
            case .accessoryRectangular: rectangular
            case .accessoryInline: inline
            default: GatheringsListView(entry: entry, rows: 2)
            }
        }
        .containerBackground(for: .widget) { Theme.background }
    }

    // MARK: - Lock Screen

    @ViewBuilder private var rectangular: some View {
        if let next = entry.upcoming.first {
            VStack(alignment: .leading, spacing: 1) {
                Text(next.title)
                    .font(.headline)
                    .lineLimit(1)
                    .widgetAccentable()
                Text(next.start, format: .dateTime.weekday(.abbreviated).day().hour().minute())
                    .font(.caption)
                Text(next.place)
                    .font(.caption)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .widgetURL(WidgetLink.event(next.id))
        } else {
            nothingComingUp.font(.caption)
        }
    }

    @ViewBuilder private var inline: some View {
        if let next = entry.upcoming.first {
            Text("\(next.title) · \(next.start.formatted(.dateTime.weekday(.abbreviated).hour()))")
        } else {
            nothingComingUp
        }
    }

    private var nothingComingUp: Text { Text("No gatherings coming up") }
}
