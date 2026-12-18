import Foundation

/// When finished topics come back for revision, and how much of a week is revision as the exam nears.
enum RevisionSchedule {
    /// Revision weight w = 1 / (1 + e^(k × (daysUntilExam − T0))): near 0 months ahead, 0.5 at T0, near 1 at the end.
    static func weight(daysUntilExam days: Int) -> Double {
        1 / (1 + exp(PlanningConfig.revisionSteepness * (Double(days) - PlanningConfig.revisionMidpointDays)))
    }

    /// Share of the coming tasks that should be revision: the weight, capped. None without an exam date or once the
    /// exam has started.
    static func share(daysUntilExam days: Int?) -> Double {
        guard let days, days >= 0 else { return 0 }
        return min(PlanningConfig.maxRevisionShare, weight(daysUntilExam: days))
    }

    /// The day a finished topic is due again: 2, 7, then every 21 days after it was last done, half as long for a
    /// topic the family marked hard.
    static func dueDate(for review: LearnerProfile.TopicReview, hard: Bool, calendar: Calendar = .current) -> Date {
        let intervals = PlanningConfig.revisionIntervalDays
        let base = intervals[min(max(0, review.completions - 1), intervals.count - 1)]
        let days = hard ? max(1, Int((Double(base) * PlanningConfig.hardIntervalFactor).rounded())) : base
        return calendar.date(byAdding: .day, value: days, to: review.lastDone) ?? review.lastDone
    }

    /// Whole days from `today` to the child's exam date, or nil without one.
    static func daysUntilExam(_ child: Child, from today: Date, calendar: Calendar = .current) -> Int? {
        guard let examDate = child.examDate else { return nil }
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: today),
                                       to: calendar.startOfDay(for: examDate)).day
    }
}
