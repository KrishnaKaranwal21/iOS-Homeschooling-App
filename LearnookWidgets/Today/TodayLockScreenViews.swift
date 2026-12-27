import SwiftUI
import WidgetKit

/// The round Lock Screen widget: the number of tasks left, in a ring that fills up.
struct TodayCircularView: View {
    let entry: TodayEntry

    var body: some View {
        Gauge(value: Double(entry.doneCount), in: 0...Double(max(1, entry.tasks.count))) {
            Image(systemName: "checklist")
        } currentValueLabel: {
            if entry.isDayOff {
                Image(systemName: "bed.double")
            } else if entry.tasks.isEmpty {
                Text("–")
            } else if entry.openTasks.isEmpty {
                Image(systemName: "checkmark")
            } else {
                Text("\(entry.openTasks.count)")
            }
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .widgetAccentable()
    }
}

/// The wide Lock Screen widget: how many tasks are left, and the next one.
struct TodayRectangularView: View {
    let entry: TodayEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(headline)
                .font(.headline)
                .lineLimit(1)
                .widgetAccentable()
            if entry.hasLearning {
                ProgressView(value: Double(entry.doneCount), total: Double(entry.tasks.count))
                    .widgetAccentable()
            }
            Text(entry.openTasks.first.map { "Next: \($0.title)" } ?? entry.statusText)
                .font(.caption)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var headline: String {
        let child = entry.name.map { " · \($0)" } ?? ""
        if entry.isDayOff { return "Day off" + child }
        if entry.tasks.isEmpty { return "No learning today" }
        return entry.openTasks.isEmpty ? "All done" + child : "\(entry.openTasks.count) left" + child
    }
}

/// The line of text above the clock on the Lock Screen.
struct TodayInlineView: View {
    let entry: TodayEntry

    var body: some View {
        if entry.hasLearning {
            Text("\(entry.doneCount) of \(entry.tasks.count) done" + (entry.name.map { " · \($0)" } ?? ""))
        } else {
            Text(entry.statusText)
        }
    }
}
