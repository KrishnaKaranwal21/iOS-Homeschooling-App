import SwiftUI

/// One topic of a chapter. The circle ticks it, the rest of the row opens its page.
struct SyllabusTopicRow: View {
    let topic: SyllabusTopic
    let ink: Color
    let status: SyllabusTopicStatus
    let onToggle: () -> Void
    let onOpen: () -> Void

    private var isDone: Bool { status == .completed }
    private var statusColor: Color {
        switch status {
        case .completed: Theme.doneText
        case .planned: Theme.accent
        case .notStarted: ink.opacity(0.55)
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            Button(action: onToggle) {
                Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title2).foregroundStyle(statusColor)
                    .frame(width: 54, height: 54)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Mark \(topic.title) \(isDone ? "incomplete" : "complete")")

            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(topic.title)
                        .scaledFont(15, weight: .semibold, maxScale: 1.3)
                        .foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.leading)
                    if status != .notStarted {
                        Text(status.rawValue)
                            .scaledFont(12, weight: .medium, maxScale: 1.25)
                            .foregroundStyle(statusColor)
                    }
                }
                .padding(.vertical, 14).padding(.trailing, 26)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens topic details")
        }
        .background(Theme.surface.opacity(0.78), in: .rect(cornerRadius: 17))
    }
}
