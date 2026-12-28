import SwiftUI
import WidgetKit

/// Today's learning for one child: progress, the next task, and tick buttons on the bigger sizes.
struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        // The system saves this name with every widget a family has added, so it can never change.
        AppIntentConfiguration(kind: "TodayWidget", intent: ChooseChildIntent.self, provider: TodayProvider()) { entry in
            TodayWidgetView(entry: entry)
        }
        .configurationDisplayName("Today’s learning")
        .description("Today’s tasks and progress. Tick tasks right from the Home Screen.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge,
                            .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

// MARK: - TodayProvider

/// Tells the system what the widget shows, and when.
struct TodayProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> TodayEntry {
        TodayEntry(date: .now, child: .sample)
    }

    /// For the widget gallery, which shows a sample until the app has saved something for the widgets.
    func snapshot(for configuration: ChooseChildIntent, in context: Context) async -> TodayEntry {
        if context.isPreview && WidgetStore.loadSnapshot() == nil { return placeholder(in: context) }
        return TodayEntry(date: .now, child: child(for: configuration), showName: configuration.showName)
    }

    /// Now, then each midnight for a week, so the widget moves on to the next day by itself.
    func timeline(for configuration: ChooseChildIntent, in context: Context) async -> Timeline<TodayEntry> {
        let child = child(for: configuration)
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let midnights = (1...7).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        let entries = ([.now] + midnights).map { TodayEntry(date: $0, child: child, showName: configuration.showName) }
        return Timeline(entries: entries, policy: .atEnd)
    }

    private func child(for configuration: ChooseChildIntent) -> WidgetSnapshot.Child? {
        let chosenID = configuration.child.flatMap { UUID(uuidString: $0.id) }
        return WidgetStore.loadSnapshot()?.child(chosenID)
    }
}
