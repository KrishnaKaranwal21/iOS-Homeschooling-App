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
    /// A week with this share finished and nothing to worry about is called great.
    private static let greatWeekShare = 0.8

    /// How one subject went.
    private struct SubjectResult {
        let subject: String
        let done: Int
        let total: Int
        var share: Double { Double(done) / Double(total) }
    }

    /// The summary of `plan` up to and including `through` (a whole past week when nil), or nil when fewer than three
    /// tasks were planned.
    static func make(child: Child, plan: WeeklyPlan, through: Date?, isPastWeek: Bool,
                     calendar: Calendar = .current) -> WeeklySummary? {
        var tasks = plan.activities
        if let through {
            let lastDay = calendar.startOfDay(for: through)
            tasks = tasks.filter { calendar.startOfDay(for: $0.date) <= lastDay }
        }
        guard tasks.count >= 3 else { return nil }

        let name = child.displayName
        let done = tasks.filter(\.isDone)
        let time = LearningProgress.duration(done.totalLearnedMinutes)
        var lines = ["\(name) finished \(done.count) of \(tasks.count) tasks (\(time) of learning)."]

        let results = subjectResults(tasks)
        if let best = bestSubject(results) {
            lines.append("Went well: \(best.subject) (\(best.done) of \(best.total)).")
        }
        if let worst = subjectNeedingAttention(results) {
            lines.append("Needs attention: \(worst.subject) (\(worst.done) of \(worst.total)). "
                + "Sitting together for the next \(worst.subject) task can help.")
        } else if Double(done.count) / Double(tasks.count) >= greatWeekShare {
            lines.append("A great week. Tell \(name) you noticed!")
        }
        return WeeklySummary(childID: child.id, weekStart: plan.weekStart, isPastWeek: isPastWeek,
                             title: isPastWeek ? "\(name)’s last week" : "\(name)’s week", lines: lines)
    }

    /// One result for each subject with at least two tasks; a single task says too little.
    private static func subjectResults(_ tasks: [WeekActivity]) -> [SubjectResult] {
        let tasksBySubject = Dictionary(grouping: tasks) { LearningProgress.subjectKey($0.subject) }
        return tasksBySubject.values.filter { $0.count >= 2 }.map { subjectTasks in
            SubjectResult(subject: subjectTasks[0].subject, done: subjectTasks.filter(\.isDone).count,
                          total: subjectTasks.count)
        }
    }

    /// The largest share finished, then the most tasks done, then the first by name.
    private static func bestSubject(_ results: [SubjectResult]) -> SubjectResult? {
        results.filter { $0.share >= wentWellShare }
            .min { (-$0.share, -$0.done, $0.subject) < (-$1.share, -$1.done, $1.subject) }
    }

    /// The smallest share finished, then the most tasks planned, then the first by name.
    private static func subjectNeedingAttention(_ results: [SubjectResult]) -> SubjectResult? {
        results.filter { $0.share <= needsAttentionShare }
            .min { ($0.share, -$0.total, $0.subject) < ($1.share, -$1.total, $1.subject) }
    }
}
