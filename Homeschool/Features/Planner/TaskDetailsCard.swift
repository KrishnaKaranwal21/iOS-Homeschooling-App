import SwiftUI

/// The last card of the task form: the reminder, small steps and notes.
struct TaskDetailsCard: View {
    @Binding var activity: WeekActivity
    @Binding var startTime: TaskStartTime
    let remindersAreOff: Bool

    var body: some View {
        VStack(spacing: 0) {
            Toggle("Reminder", isOn: $activity.reminder)
                .scaledFont(15, weight: .medium, maxScale: 1.2)
                .tint(WeekStyle.purple).padding(.vertical, 8)
            if remindersAreOff { note("Enable notifications in Settings to use reminders.") }
            if activity.reminder {
                note("Remind me at the task’s start time.")
                if !startTime.isSet {
                    Button("Choose a time for the reminder") { startTime.choose() }
                        .scaledFont(13, weight: .medium, maxScale: 1.2)
                        .padding(.bottom, 8)
                }
            }
            TaskRowDivider()
            TaskTextRow("Small steps", subtitle: "Break this activity into smaller steps",
                        prompt: "One small step per line", text: $activity.smallSteps)
            TaskRowDivider()
            TaskTextRow("Notes", subtitle: "Materials or links",
                        prompt: "Add materials, links or a note", text: $activity.notes)
        }
        .taskRowsCard()
    }

    private func note(_ text: String) -> some View {
        Text(text).caption().frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 8)
    }
}
