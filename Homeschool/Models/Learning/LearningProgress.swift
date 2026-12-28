import Foundation

// MARK: - LearningProgress

/// A child's progress for one week, worked out from the same saved tasks the week planner shows.
/// A planned task never counts as learning until it is done.
struct LearningProgress {
    let plan: WeeklyPlan
    let subjects: [SubjectLearningProgress]

    init(plan: WeeklyPlan, selectedSubjects: [String], creditedActivities: [WeekActivity]? = nil) {
        self.plan = plan
        // The chosen subjects first, then any other subject that has a task. Each subject appears once.
        let allNames = selectedSubjects + plan.activities.map(\.subject) + (creditedActivities ?? []).map(\.subject)
        var seenKeys: Set<String> = []
        let names = allNames.filter { seenKeys.insert(Self.subjectKey($0)).inserted }

        subjects = names.map { name in
            let key = Self.subjectKey(name)
            return SubjectLearningProgress(
                name: name,
                activities: plan.activities.filter { Self.subjectKey($0.subject) == key },
                creditedActivities: creditedActivities?.filter { Self.subjectKey($0.subject) == key })
        }
    }

    static func fraction(_ value: Int, of total: Int) -> Double {
        guard total > 0 else { return 0 }
        return min(1, max(0, Double(value) / Double(total)))
    }

    /// 100 only when every task is done, so a short task that is left never rounds up to "complete".
    static func completionPercentage(for activities: [WeekActivity]) -> Int {
        guard !activities.isEmpty else { return 0 }
        if activities.allSatisfy(\.isDone) { return 100 }
        let finishedMinutes = activities.filter(\.isDone).totalMinutes
        let share = fraction(finishedMinutes, of: activities.totalMinutes)
        return min(99, Int((share * 100).rounded()))
    }

    /// "45 min", "2h" or "1h 30 min".
    static func duration(_ minutes: Int) -> String {
        guard minutes > 0 else { return "0 min" }
        let hours = minutes / 60
        let rest = minutes % 60
        if hours == 0 { return "\(rest) min" }
        if rest == 0 { return "\(hours)h" }
        return "\(hours)h \(rest) min"
    }

    /// The name used to compare subjects, so "Maths" and "Mathematics" count as one subject.
    static func subjectKey(_ name: String) -> String {
        let key = name.trimmed.lowercased()
        switch key {
        case "math", "maths": return "mathematics"
        case "coding": return "computer skills"
        case "art", "art and craft": return "art & craft"
        default: return key
        }
    }
}

// MARK: - SubjectLearningProgress

/// One subject's tasks in the period being shown.
struct SubjectLearningProgress: Identifiable {
    let name: String
    /// Tasks planned in the period.
    let activities: [WeekActivity]
    /// Tasks finished in the period, whichever day they were planned for. Nil means the finished ones in `activities`.
    var creditedActivities: [WeekActivity]? = nil

    var id: String { LearningProgress.subjectKey(name) }
    private var finished: [WeekActivity] { activities.filter(\.isDone) }
    var completedCount: Int { finished.count }
    var plannedMinutes: Int { activities.totalMinutes }
    var loggedMinutes: Int { finished.totalMinutes }
    /// Time really learned, from the "Time it took" answers.
    var creditedMinutes: Int { (creditedActivities ?? finished).totalLearnedMinutes }
    var fraction: Double { LearningProgress.fraction(loggedMinutes, of: plannedMinutes) }
    var completionPercentage: Int { LearningProgress.completionPercentage(for: activities) }
    var isComplete: Bool { !activities.isEmpty && completedCount == activities.count }
}

// MARK: - DayLearningProgress

/// Tasks of one day, or of a longer period, split into done and still to do.
struct DayLearningProgress {
    let activities: [WeekActivity]

    var completed: [WeekActivity] { activities.filter(\.isDone) }
    var remaining: [WeekActivity] { activities.filter { !$0.isDone } }
    var plannedMinutes: Int { activities.totalMinutes }
    var loggedMinutes: Int { completed.totalMinutes }
    var remainingMinutes: Int { max(0, plannedMinutes - loggedMinutes) }
    var isComplete: Bool { !activities.isEmpty && remaining.isEmpty }
}

// MARK: - DayLearningSummary

/// The totals shown when a day's work is done. They are copied when the card opens, so switching child or day
/// cannot change an open card.
struct DayLearningSummary: Identifiable, Equatable {
    let id = UUID()
    let day: String
    let childName: String
    let minutes: Int
    let activityCount: Int
}
