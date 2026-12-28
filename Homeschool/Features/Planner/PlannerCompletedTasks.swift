import SwiftUI

/// The day's completed tasks, folded away behind one line.
struct PlannerCompletedTasks: View {
    let tasks: [WeekActivity]
    let motion: Animation
    @Binding var isOpen: Bool
    let onUndo: (WeekActivity) -> Void

    var body: some View {
        VStack(spacing: 8) {
            Button {
                withAnimation(motion) { isOpen.toggle() }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "checkmark.seal")
                    Text("\(tasks.count) completed · \(tasks.totalMinutes) min logged")
                        .scaledFont(12, weight: .medium, maxScale: 1.2)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down").accessibilityHidden(true)
                        .scaledFont(10, weight: .semibold)
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                }
                .foregroundStyle(WeekStyle.secondary).frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(isOpen ? "Expanded" : "Collapsed")
            if isOpen {
                ForEach(tasks) { row(for: $0) }
            }
        }
    }

    private func row(for task: WeekActivity) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(WeekStyle.secondary)
            VStack(alignment: .leading, spacing: 3) {
                Text(task.title).scaledFont(14, weight: .medium, maxScale: 1.2)
                Text("\(task.minutes) min · \(task.subject)").caption()
            }
            Spacer(minLength: 0)
            Button { onUndo(task) } label: {
                Image(systemName: "arrow.uturn.backward")
                    .foregroundStyle(WeekStyle.purple).frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Undo completion of \(task.title)")
        }
        .padding(.leading, 12).padding(.vertical, 4)
        .background(WeekStyle.field.opacity(0.6), in: .rect(cornerRadius: 12))
        .transition(.opacity)
    }
}
