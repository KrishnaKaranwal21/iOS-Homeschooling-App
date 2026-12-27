import SwiftUI

/// One task in a subject's card: the circle ticks it, its name opens its page, and its details unfold below.
struct SubjectTaskRow: View {
    let task: WeekActivity
    let ink: Color
    let isExpanded: Bool
    let onToggle: () -> Void
    let onOpen: () -> Void
    let onExpand: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 8) {
                tickButton
                openButton
            }
            expandButton
            if isExpanded { details }
        }
        .padding(4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface.opacity(task.isDone ? 0.45 : 0.75), in: .rect(cornerRadius: 16))
    }

    private var tickButton: some View {
        Button(action: onToggle) {
            Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                .scaledFont(23, weight: .regular)
                .foregroundStyle(task.isDone ? ink : ink.opacity(0.35))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(task.isDone ? "Undo completion of \(task.title)" : "Complete \(task.title)")
    }

    private var openButton: some View {
        Button(action: onOpen) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(task.title)
                        .scaledFont(14, weight: .semibold, maxScale: 1.25)
                        .foregroundStyle(task.isDone ? ink.opacity(0.65) : Theme.ink)
                        .strikethrough(task.isDone)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        Text("\(task.minutes) min")
                        if let time = task.time {
                            Text("· \(time.formatted(date: .omitted, time: .shortened))")
                        }
                        if task.isDone { Text("· Done") }
                    }
                    .scaledFont(10, weight: .medium, maxScale: 1.25)
                    .foregroundStyle(ink.opacity(0.8))
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .scaledFont(11, weight: .semibold, maxScale: 1.25)
                    .foregroundStyle(ink.opacity(0.4))
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 10).padding(.trailing, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the task description")
    }

    private var expandButton: some View {
        Button(action: onExpand) {
            HStack(spacing: 4) {
                Text(isExpanded ? "Less detail" : "Activity details")
                Image(systemName: "chevron.down").accessibilityHidden(true)
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
            }
            .scaledFont(10, weight: .semibold, maxScale: 1.25)
            .foregroundStyle(ink)
            .frame(minHeight: 34)
        }
        .buttonStyle(.plain)
        .padding(.leading, 52)
        .accessibilityLabel("\(isExpanded ? "Hide" : "Show") details for \(task.title)")
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Your help: \(task.helpMinutes) min, included in learning time", systemImage: "hands.sparkles")
                .scaledFont(11, maxScale: 1.25)
            if !task.smallSteps.isBlank { note("SMALL STEPS", text: task.smallSteps) }
            if !task.notes.isBlank { note("NOTES & MATERIALS", text: task.notes) }
        }
        .foregroundStyle(ink.opacity(0.85))
        .padding(.leading, 52).padding(.trailing, 12).padding(.bottom, 14)
        .transition(.opacity)
    }

    private func note(_ heading: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(heading)
                .scaledFont(8, weight: .bold, maxScale: 1.2)
                .tracking(0.8)
            Text(text)
                .scaledFont(12, maxScale: 1.25)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
