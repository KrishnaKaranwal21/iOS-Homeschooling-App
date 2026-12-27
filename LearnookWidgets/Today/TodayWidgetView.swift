import SwiftUI
import WidgetKit

/// Picks the layout for the size of the widget.
struct TodayWidgetView: View {
    let entry: TodayEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            switch family {
            case .systemSmall: TodaySmallView(entry: entry)
            case .systemLarge: TodayLargeView(entry: entry)
            case .accessoryCircular: TodayCircularView(entry: entry)
            case .accessoryRectangular: TodayRectangularView(entry: entry)
            case .accessoryInline: TodayInlineView(entry: entry)
            default: TodayMediumView(entry: entry)
            }
        }
        .containerBackground(for: .widget) { Theme.background }
        .widgetURL(WidgetLink.today(child: entry.child?.id))
    }
}
