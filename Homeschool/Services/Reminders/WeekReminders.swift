import Foundation

/// Reminders for tasks with a start time, when the family switched them on for the task.
@MainActor enum WeekReminders {
    private static var jobs: [Child.ID: Task<Void, Never>] = [:]

    /// Replaces the child's task reminders with ones that match the week as it is now.
    /// A new change stops the job before it and starts once that one has ended.
    static func sync(plan: WeeklyPlan, child: Child) {
        let previous = jobs[child.id]
        previous?.cancel()
        jobs[child.id] = Task {
            await previous?.value
            guard !Task.isCancelled else { return }
            await replaceAll(with: plan.activities, for: child)
        }
    }

    private static func replaceAll(with activities: [WeekActivity], for child: Child) async {
        let prefix = "week-task-\(child.id.uuidString)-"
        let room = await AppNotifications.removeAll(withPrefix: prefix)
        guard await AppNotifications.isAllowed() else { return }
        let upcoming = activities
            .compactMap { activity in reminderTime(for: activity).map { (activity: activity, time: $0) } }
            .filter { $0.time > .now }
            .sorted { $0.time < $1.time }
        for (activity, time) in upcoming.prefix(room) {
            guard !Task.isCancelled else { return }
            await AppNotifications.schedule(
                id: prefix + activity.id.uuidString,
                title: "\(child.displayName)’s learning time",
                body: "\(activity.title) · \(activity.minutes) min",
                at: time)
        }
    }

    /// The task's start time on its own day. Nil for finished tasks and for tasks without a reminder.
    private static func reminderTime(for activity: WeekActivity) -> Date? {
        guard activity.reminder, !activity.isDone, let start = activity.time else { return nil }
        let calendar = Calendar.current
        return calendar.date(bySettingHour: calendar.component(.hour, from: start),
                             minute: calendar.component(.minute, from: start), second: 0, of: activity.date)
    }
}
