import SwiftUI
import WidgetKit

/// The day's progress as a ring, with "3/5" inside, or a tick once everything is done.
struct ProgressRing: View {
    let entry: TodayEntry
    /// The empty part of the ring. White on a lilac background, where lilac wouldn't show.
    var track = Theme.lilac

    var body: some View {
        let done = entry.doneCount, total = entry.tasks.count
        ZStack {
            Circle().stroke(track, lineWidth: 6)
            Circle()
                .trim(from: 0, to: total == 0 ? 0 : Double(done) / Double(total))
                .stroke(Theme.accent, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if total > 0 && done == total {
                Image(systemName: "checkmark")
                    .font(.headline.bold())
                    .foregroundStyle(Theme.accent)
            } else {
                Text(total == 0 ? "–" : "\(done)/\(total)")
                    .font(.footnote.bold())
                    .foregroundStyle(Theme.ink)
                    .minimumScaleFactor(0.6)
            }
        }
        .widgetAccentable()
    }
}
