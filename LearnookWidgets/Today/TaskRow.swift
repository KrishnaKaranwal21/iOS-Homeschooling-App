import AppIntents
import SwiftUI

/// One task: a tick button, the subject's symbol in its colours, and the title.
struct TaskRow: View {
    let task: WidgetSnapshot.Task
    let childID: UUID
    /// The large widget also has room for the subject and the minutes.
    let showsDetails: Bool

    var body: some View {
        HStack(spacing: 8) {
            tickButton
            subjectSymbol
            VStack(alignment: .leading, spacing: 0) {
                Text(task.title)
                    .font(showsDetails ? .subheadline.weight(.medium) : .footnote.weight(.medium))
                    .lineLimit(1)
                    .strikethrough(task.isDone)
                    .foregroundStyle(task.isDone ? Theme.secondary : Theme.ink)
                if showsDetails {
                    Text(task.isRevision ? "\(task.subject) · Revision" : task.subject)
                        .font(.caption2)
                        .foregroundStyle(Theme.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            if showsDetails {
                Text("\(task.minutes) min")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(Theme.secondary)
            }
        }
        .opacity(task.isDone ? 0.75 : 1)
    }

    private var tickButton: some View {
        Button(intent: ToggleTaskIntent(taskID: task.id, childID: childID)) {
            Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .foregroundStyle(task.isDone ? Theme.accent : Theme.secondary.opacity(0.7))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(task.isDone ? "Mark \(task.title) not done" : "Mark \(task.title) done")
    }

    private var subjectSymbol: some View {
        let palette = SubjectCardPalette.at(task.tint)
        return Image(systemName: task.symbol)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(palette.ink)
            .frame(width: 22, height: 22)
            .background(palette.paper, in: .rect(cornerRadius: 6))
    }
}
