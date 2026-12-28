import Foundation

/// Reminders that the NIOS exam form is about to close, for children who aren't registered yet.
/// The last date comes from `ExamCalendar`, according to the child's level.
@MainActor enum ExamReminders {
    private static let prefix = "exam-deadline-"
    /// Days before the last date that a reminder is sent. 0 is the last day itself.
    private static let daysBefore = [30, 14, 7, 3, 1, 0]

    /// Replaces all exam reminders with ones that match the children as they are now.
    static func sync(children: [Child]) async {
        await AppNotifications.removeAll(withPrefix: prefix)
        guard await AppNotifications.isAllowed() else { return }
        for child in children where child.examRemindersOn && !child.isExamRegistered {
            guard let window = child.examWindow else { continue }
            for days in daysBefore { await schedule(for: child, window: window, daysBefore: days) }
        }
    }

    /// Schedules one reminder for 9 in the morning, unless that has passed.
    private static func schedule(for child: Child, window: ExamWindow, daysBefore days: Int) async {
        let calendar = Calendar.current
        let day = calendar.adding(days: -days, to: calendar.startOfDay(for: window.lastDate))
        guard let morning = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: day), morning > .now else { return }
        let lastDate = window.lastDate.formatted(date: .abbreviated, time: .omitted)
        await AppNotifications.schedule(
            id: "\(prefix)\(child.id.uuidString)-\(days)",
            title: days == 0 ? "Last day for the NIOS exam form"
                             : "NIOS exam form: \(days) \(days == 1 ? "day" : "days") left",
            body: "\(child.displayName) isn’t registered for the \(window.session) yet. Last date: \(lastDate).",
            at: morning)
    }
}
