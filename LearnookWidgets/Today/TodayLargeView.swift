import SwiftUI

/// The large widget: the day's progress, the days to the exam and six tasks to tick.
struct TodayLargeView: View {
    let entry: TodayEntry
    private let rows = 6

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            if let child = entry.child, entry.hasLearning {
                ProgressView(value: Double(entry.doneCount), total: Double(entry.tasks.count))
                    .tint(Theme.accent)
                Text(progressText)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Theme.secondary)
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(entry.openTasksFirst.prefix(rows)) { task in
                        TaskRow(task: task, childID: child.id, showsDetails: true)
                    }
                }
                if entry.tasks.count > rows {
                    Text("+\(entry.tasks.count - rows) more in Learnook")
                        .font(.caption2)
                        .foregroundStyle(Theme.secondary)
                }
                Spacer(minLength: 0)
            } else {
                Spacer(minLength: 0)
                StatusLine(entry: entry, isCompact: false).frame(maxWidth: .infinity)
                Spacer(minLength: 0)
            }
        }
        .fillsWidget()
    }

    private var progressText: String {
        guard entry.minutesLeft > 0 else { return "All \(entry.tasks.count) done. Well done!" }
        return "\(entry.doneCount) of \(entry.tasks.count) done · \(TodayEntry.duration(entry.minutesLeft)) left"
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 12) {
            ProgressRing(entry: entry).frame(width: 52, height: 52)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.name.map { "\($0)’s day" } ?? "Today")
                    .font(.title3.bold())
                    .foregroundStyle(Theme.ink)
                Text(entry.date, format: .dateTime.weekday(.wide).day().month(.wide))
                    .font(.caption)
                    .foregroundStyle(Theme.secondary)
            }
            Spacer(minLength: 0)
            if let days = entry.daysUntilExam { examBadge(days) }
        }
    }

    private func examBadge(_ days: Int) -> some View {
        VStack(spacing: 0) {
            Text("\(days)")
                .font(.headline.bold())
                .foregroundStyle(Theme.gatherAccent)
            Text("days to exams")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(Theme.gatherAccent.opacity(0.75))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(Theme.lilac, in: .rect(cornerRadius: 10))
    }
}
