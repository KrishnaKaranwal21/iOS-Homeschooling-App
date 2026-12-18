import Foundation

/// The parent's look back at one week: what got done, what went well and what needs attention, with one suggestion.
/// Written by the app from the week's tasks (no model), shown on Home at the weekend and on Monday.
struct WeeklySummary: Identifiable, Equatable {
    let childID: UUID
    let weekStart: Date
    /// Shown on Monday about the week before (not sent as a notification then).
    let isPastWeek: Bool
    let title: String
    let lines: [String]

    /// One per child and week, so "Got it" hides it for good.
    var id: String { "summary|\(childID.uuidString)|\(Int(weekStart.timeIntervalSince1970))" }

    /// A subject goes "well" at this share of its tasks finished, and "needs attention" at or below the other.
    static let wentWellShare = 0.75
    static let needsAttentionShare = 0.4

    /// The summary of `plan` up to and including `through` (a whole past week when nil), or nil when fewer than three
    /// tasks were planned.
    static func make(child: Child, plan: WeeklyPlan, through: Date?, isPastWeek: Bool,
                     calendar: Calendar = .current) -> WeeklySummary? {
        let end = through.map { calendar.startOfDay(for: $0) }
        let tasks = plan.activities.filter { task in
            guard let end else { return true }
            return calendar.startOfDay(for: task.date) <= end
        }
        guard tasks.count >= 3 else { return nil }
        let name = child.displayName
        let done = tasks.filter(\.isDone)
        let minutes = done.reduce(0) { $0 + $1.learnedMinutes }
        var lines = ["\(name) finished \(done.count) of \(tasks.count) tasks (\(LearningProgress.duration(minutes)) of learning)."]

        let bySubject = Dictionary(grouping: tasks, by: { LearningProgress.subjectKey($0.subject) })
            .compactMap { _, tasks -> (subject: String, done: Int, all: Int)? in
                guard tasks.count >= 2, let subject = tasks.first?.subject else { return nil }
                return (subject, tasks.filter(\.isDone).count, tasks.count)
            }
        func share(_ entry: (subject: String, done: Int, all: Int)) -> Double { Double(entry.done) / Double(entry.all) }
        let well = bySubject.filter { share($0) >= wentWellShare }
            .max { (share($0), $0.done, $1.subject) < (share($1), $1.done, $0.subject) }
        let attention = bySubject.filter { share($0) <= needsAttentionShare }
            .min { (share($0), -$0.all, $0.subject) < (share($1), -$1.all, $1.subject) }
        if let well {
            lines.append("Went well: \(well.subject) (\(well.done) of \(well.all)).")
        }
        if let attention {
            lines.append("Needs attention: \(attention.subject) (\(attention.done) of \(attention.all)). "
                + "Sitting together for the next \(attention.subject) task can help.")
        } else if Double(done.count) / Double(tasks.count) >= 0.8 {
            lines.append("A great week. Tell \(name) you noticed!")
        }
        return WeeklySummary(childID: child.id, weekStart: plan.weekStart, isPastWeek: isPastWeek,
                             title: isPastWeek ? "\(name)’s last week" : "\(name)’s week", lines: lines)
    }
}
