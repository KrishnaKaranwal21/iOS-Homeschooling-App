import SwiftUI

/// The medium and the large widget: the next gatherings as a list.
struct GatheringsListView: View {
    let entry: GatheringsEntry
    /// The number of gatherings that fit.
    let rows: Int

    var body: some View {
        let events = entry.upcoming
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Gatherings", systemImage: "calendar")
                    .font(.headline)
                    .foregroundStyle(Theme.ink)
                Spacer()
                if events.count > rows {
                    Text("+\(events.count - rows)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.secondary)
                }
            }
            if events.isEmpty {
                Spacer(minLength: 0)
                NoGatheringsView(hasApp: entry.hasApp)
            } else {
                ForEach(events.prefix(rows)) { event in
                    Link(destination: WidgetLink.event(event.id)) { row(event) }
                }
            }
            Spacer(minLength: 0)
        }
        .fillsWidget()
        .widgetURL(WidgetLink.gatherings)
    }

    private func row(_ event: WidgetSnapshot.Event) -> some View {
        HStack(spacing: 10) {
            DateBlock(date: event.start)
            VStack(alignment: .leading, spacing: 2) {
                Text(event.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Text(event.timeAndPlace)
                    .font(.caption)
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            EventStatusTag(event: event)
        }
    }
}
