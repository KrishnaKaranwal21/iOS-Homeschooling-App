import SwiftUI
import WidgetKit

/// One moment of the widget: a day and the chosen child's tasks for it.
struct TodayEntry: TimelineEntry {
    let date: Date
    let child: WidgetSnapshot.Child?
    let hasApp: Bool
    var showName = true

    var tasks: [WidgetSnapshot.Task] { child?.tasks(on: date) ?? [] }
    var done: Int { tasks.filter(\.isDone).count }
    var next: WidgetSnapshot.Task? { tasks.first { !$0.isDone } }
    var isDayOff: Bool { child?.isDayOff(date) ?? false }
    /// Unfinished first, so the few rows a widget has are the ones worth ticking.
    var ordered: [WidgetSnapshot.Task] { tasks.filter { !$0.isDone } + tasks.filter(\.isDone) }
    var minutesLeft: Int { tasks.filter { !$0.isDone }.reduce(0) { $0 + $1.minutes } }
    var name: String? { showName ? child?.name : nil }
}

struct TodayProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> TodayEntry {
        TodayEntry(date: .now, child: .sample, hasApp: true)
    }

    func snapshot(for configuration: ChooseChildIntent, in context: Context) async -> TodayEntry {
        context.isPreview && WidgetStore.loadSnapshot() == nil ? placeholder(in: context) : entry(for: configuration, at: .now)
    }

    /// Now, then each midnight for the rest of the week, so the widget moves to the next day on its own.
    func timeline(for configuration: ChooseChildIntent, in context: Context) async -> Timeline<TodayEntry> {
        let calendar = Calendar.current
        var dates = [Date.now]
        var day = calendar.startOfDay(for: .now)
        for _ in 0..<7 {
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            dates.append(next)
            day = next
        }
        return Timeline(entries: dates.map { entry(for: configuration, at: $0) }, policy: .atEnd)
    }

    private func entry(for configuration: ChooseChildIntent, at date: Date) -> TodayEntry {
        let snapshot = WidgetStore.loadSnapshot()
        let id = configuration.child.flatMap { UUID(uuidString: $0.id) }
        return TodayEntry(date: date, child: snapshot?.child(id), hasApp: snapshot != nil,
                          showName: configuration.showName)
    }
}

/// Today's learning for one child: progress, the next task, and tick buttons on the bigger sizes.
struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "TodayWidget", intent: ChooseChildIntent.self, provider: TodayProvider()) { entry in
            TodayWidgetView(entry: entry)
        }
        .configurationDisplayName("Today’s learning")
        .description("Today’s tasks and progress. Tick tasks right from the Home Screen.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge,
                            .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

extension WidgetSnapshot.Child {
    static let sample = WidgetSnapshot.Child(
        id: UUID(), name: "Maya", examDate: nil, daysOff: [],
        days: [WidgetSnapshot.dayKey(.now): [
            .init(id: UUID(), title: "Fractions", subject: "Mathematics", symbol: "function", minutes: 30, isDone: true, isRevision: false, tint: 0),
            .init(id: UUID(), title: "Tall Trees", subject: "English", symbol: "character.book.closed", minutes: 45, isDone: false, isRevision: false, tint: 1),
            .init(id: UUID(), title: "Medieval India", subject: "Indian Culture & Heritage", symbol: "building.columns", minutes: 45, isDone: false, isRevision: true, tint: 2)
        ]])
}
