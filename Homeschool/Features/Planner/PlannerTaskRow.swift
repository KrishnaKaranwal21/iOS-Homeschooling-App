import SwiftUI

/// One task in the day planner. A tap edits it; the menu can also remove it.
struct PlannerTaskRow: View {
    let activity: WeekActivity
    let startTime: Date?
    let palette: SubjectCardPalette
    let onEdit: () -> Void
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Button(action: onEdit) {
                HStack(spacing: 10) {
                    minutes
                    description
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Edit task")

            Menu {
                Button(action: onEdit) { Label("Edit activity", systemImage: "pencil") }
                Button(role: .destructive, action: onRemove) { Label("Remove from this day", systemImage: "trash") }
            } label: {
                Image(systemName: "ellipsis").scaledFont(18, weight: .semibold)
                    .foregroundStyle(palette.ink).frame(width: 44, height: 44)
            }
            .accessibilityLabel("Options for \(activity.title)")
        }
        .padding(.leading, 14).padding(.trailing, 5).padding(.vertical, 12)
        .frame(minHeight: 52)
        .borderedCard(WeekStyle.taskGrey, cornerRadius: 20, border: Theme.surface, lineWidth: 0.8)
    }

    private var minutes: some View {
        Text("\(activity.minutes) min")
            .scaledFont(14, weight: .medium, maxScale: 1.2)
            .foregroundStyle(palette.ink)
            .frame(width: 62, height: 32)
            .background(palette.paper, in: Capsule())
            .overlay(Capsule().strokeBorder(palette.ink.opacity(0.14), lineWidth: 0.8))
    }

    private var description: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text([activity.subject, activity.taskType?.label].compactMap(\.self).joined(separator: " · ").uppercased())
                .scaledFont(9, weight: .medium, maxScale: 1.3).foregroundStyle(WeekStyle.secondary)
            Text(activity.title).scaledFont(15, weight: .semibold, maxScale: 1.25)
                .multilineTextAlignment(.leading)
            if let startTime {
                Text(startTime.formatted(date: .omitted, time: .shortened))
                    .scaledFont(11, maxScale: 1.2).foregroundStyle(WeekStyle.secondary)
            }
        }
    }
}
