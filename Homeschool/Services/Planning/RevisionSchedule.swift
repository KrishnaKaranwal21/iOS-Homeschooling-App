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
    static func dueDate(for review: LearnerProfile.TopicReview, hard: Bool) -> Date {
        let intervals = PlanningConfig.revisionIntervalDays
        let position = min(max(0, review.completions - 1), intervals.count - 1)
        var days = intervals[position]
        if hard { days = max(1, Int((Double(days) * PlanningConfig.hardIntervalFactor).rounded())) }
        return Calendar.current.adding(days: days, to: review.lastDone)
    }
}
