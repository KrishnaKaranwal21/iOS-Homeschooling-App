import SwiftUI

/// The medium widget: a summary of the day beside three tasks to tick.
struct TodayMediumView: View {
    let entry: TodayEntry
    private let rows = 3

    var body: some View {
        HStack(spacing: 12) {
            summary.frame(width: 96)
            VStack(alignment: .leading, spacing: 6) {
                if let child = entry.child, entry.hasLearning {
                    ForEach(entry.openTasksFirst.prefix(rows)) { task in
                        TaskRow(task: task, childID: child.id, showsDetails: false)
                    }
                    if entry.tasks.count > rows {
                        Text("+\(entry.tasks.count - rows) more")
                            .font(.caption2)
                            .foregroundStyle(Theme.secondary)
                            .padding(.leading, 34)
                    }
                    Spacer(minLength: 0)
                } else {
                    Spacer(minLength: 0)
                    StatusLine(entry: entry, isCompact: false)
                    Spacer(minLength: 0)
                }
            }
            .fillsWidget()
        }
    }

    // MARK: - Summary

    private var summary: some View {
        VStack(alignment: .leading, spacing: 6) {
            ProgressRing(entry: entry, track: .white).frame(width: 48, height: 48)
            Spacer(minLength: 0)
            Text(entry.name ?? "Today")
                .font(.subheadline.bold())
                .foregroundStyle(Theme.gatherAccent)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            summaryLine(whatIsLeft)
            if let days = entry.daysUntilExam { summaryLine("Exams in \(days)d") }
        }
        .padding(10)
        .fillsWidget()
        .background(Theme.lilac, in: .rect(cornerRadius: 16))
    }

    private func summaryLine(_ text: String) -> some View {
        Text(text)
            .font(.caption2)
            .foregroundStyle(Theme.gatherAccent.opacity(0.75))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }

    private var whatIsLeft: String {
        if entry.isDayOff { return "Day off" }
        if entry.tasks.isEmpty { return "Nothing today" }
        return entry.minutesLeft == 0 ? "All done" : "\(TodayEntry.duration(entry.minutesLeft)) left"
    }
}
