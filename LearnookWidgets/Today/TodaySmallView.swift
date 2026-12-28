import SwiftUI

/// The small widget: the day's progress and the next task.
struct TodaySmallView: View {
    let entry: TodayEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                ProgressRing(entry: entry).frame(width: 54, height: 54)
                Spacer(minLength: 0)
                if let name = entry.name {
                    Text(name)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 6)
            if let task = entry.openTasks.first, !entry.isDayOff {
                next(task)
            } else {
                StatusLine(entry: entry, isCompact: true)
            }
        }
        .fillsWidget()
    }

    @ViewBuilder private func next(_ task: WidgetSnapshot.Task) -> some View {
        Text("Next")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(Theme.secondary)
            .textCase(.uppercase)
        Text(task.title)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Theme.ink)
            .lineLimit(2)
            .minimumScaleFactor(0.85)
        let palette = SubjectCardPalette.at(task.tint)
        Label(task.isRevision ? "Revision" : task.subject, systemImage: task.symbol)
            .font(.caption2.weight(.semibold))
            .lineLimit(1)
            .foregroundStyle(palette.ink)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(palette.paper, in: .capsule)
            .padding(.top, 4)
    }
}
