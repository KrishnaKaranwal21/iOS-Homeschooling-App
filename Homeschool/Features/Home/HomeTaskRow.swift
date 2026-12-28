import SwiftUI

/// One task on Home, in its subject's colours. The circle ticks it off; the rest of the row opens its page.
struct HomeTaskRow: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let task: HomeLearningTask
    /// True for the moment between ticking the task and its leaving the list.
    let isLeaving: Bool
    let onToggle: () -> Void
    let onOpen: () -> Void

    private var activity: WeekActivity { task.activity }
    private var palette: SubjectCardPalette { .at(task.subjectIndex) }

    var body: some View {
        HStack(spacing: 8) {
            tickButton
            openButton
        }
        .disabled(isLeaving)
        .padding(.leading, 12).padding(.trailing, 18)
        .background { paper }
        .overlay(RoundedRectangle(cornerRadius: 27).strokeBorder(Theme.surface.opacity(0.9), lineWidth: 1.5))
        .shadow(color: palette.ink.opacity(0.06), radius: 6, y: 3)
        .rotationEffect(.degrees(tilt))
        .padding(.horizontal, 3)
    }

    /// Neighbouring subjects tilt in opposite directions.
    private var tilt: Double {
        if reduceMotion { return 0 }
        return task.subjectIndex.isMultiple(of: 2) ? -0.6 : 0.6
    }

    private var tickButton: some View {
        Button(action: onToggle) {
            // Both symbols are always there in a fixed box, so ticking never moves the button.
            ZStack {
                Image(systemName: "circle").opacity(activity.isDone ? 0 : 1)
                Image(systemName: "checkmark.circle.fill")
                    .opacity(activity.isDone ? 1 : 0)
                    .scaleEffect(activity.isDone || reduceMotion ? 1 : 0.65)
            }
            .scaledFont(26, weight: .regular)
            .foregroundStyle(palette.ink)
            .frame(width: 28, height: 28)
            .animation(reduceMotion ? .easeOut(duration: 0.15) : .smooth(duration: 0.2), value: activity.isDone)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Mark \(activity.title) \(activity.isDone ? "not complete" : "complete")")
        .accessibilityIdentifier("home.tick.\(task.id)")
    }

    private var openButton: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 4) {
                if let label = activity.taskType?.label {
                    Label(label, systemImage: "arrow.counterclockwise")
                        .scaledFont(12, weight: .semibold, maxScale: 1.2)
                        .foregroundStyle(palette.ink.opacity(0.8))
                }
                Text(activity.title)
                    .scaledFont(18, weight: .semibold, maxScale: 1.25)
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 18)
            .frame(minHeight: 72)
            .contentShape(Rectangle())
        }
        .buttonStyle(HomeTaskPressStyle())
        .accessibilityLabel([activity.title, task.subjectName, activity.taskType?.label]
            .compactMap(\.self).joined(separator: ", "))
        .accessibilityValue(activity.isDone ? "Completed" : "Not complete")
        .accessibilityHint("Open the task description")
        .accessibilityIdentifier("home.activity.\(task.id)")
    }

    /// The subject's colour, with its symbol large and faint on the right.
    private var paper: some View {
        ZStack(alignment: .trailing) {
            palette.paper
            Image(systemName: SubjectCardPalette.symbol(for: task.subjectName))
                .scaledFont(62, weight: .ultraLight)
                .foregroundStyle(palette.ink.opacity(0.08))
                .rotationEffect(.degrees(-15))
                .padding(.trailing, 16)
                .accessibilityHidden(true)
        }
        .clipShape(RoundedRectangle(cornerRadius: 27))
    }
}

private struct HomeTaskPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}
