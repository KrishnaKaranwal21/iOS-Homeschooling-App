import SwiftUI

/// The small widget: the next gathering.
struct GatheringsSmallView: View {
    let entry: GatheringsEntry

    var body: some View {
        if let next = entry.upcoming.first {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top) {
                    DateBlock(date: next.start)
                    Spacer(minLength: 0)
                    Image(systemName: next.symbol)
                        .font(.title3)
                        .foregroundStyle(Theme.accent)
                }
                Spacer(minLength: 0)
                EventStatusTag(event: next)
                Text(next.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                Text(next.timeAndPlace)
                    .font(.caption2)
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
            }
            .fillsWidget()
            .widgetURL(WidgetLink.event(next.id))
        } else {
            NoGatheringsView(hasApp: entry.hasApp)
        }
    }
}
