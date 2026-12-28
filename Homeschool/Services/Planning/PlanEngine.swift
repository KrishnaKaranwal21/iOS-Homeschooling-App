import Foundation

// MARK: - PlanRequest

/// Everything a planning engine needs to fill the auto-planned part of one week.
struct PlanRequest {
    /// The child whose profile (level, subjects, hours) the week follows.
    let child: Child
    /// Learning days to plan, in week order.
    let days: [String]
    /// The week being filled. Engines read its dates; its activities are already split into `kept` and `reusing`.
    let week: WeeklyPlan
    /// Activities that stay as they are (completed or made by the family). They use up time and subjects first.
    let kept: [WeekActivity]
    /// Earlier auto-planned activities, so regenerated tasks keep their IDs and an unchanged plan stays equal.
    let reusing: [WeekActivity]
    /// Syllabus topics the child has completed in any week.
    let completedTopicIDs: Set<String>
}

// MARK: - PlanEngine

/// Builds the auto-planned tasks of a week. `WeeklyPlan` decides which tasks are kept and which are rebuilt; the
/// engine only decides what the rebuilt tasks are.
///
/// `RuleBasedPlanEngine` is the default and the fallback. The adaptive engine described in
/// `Docs/AdaptivePlanner-HybridPlan.md` implements the same protocol, and its weeks are checked by `PlanValidator`.
protocol PlanEngine {
    func plannedActivities(for request: PlanRequest) -> [WeekActivity]
}

// MARK: - Shared by both engines

extension Child {
    /// Every subject to plan: the ones the family chose and the level's compulsory ones, sorted by name.
    var subjectsToPlan: [String] {
        Set(subjectNames + NIOSSyllabus.selectedSubjects(for: self).map(\.name)).sorted()
    }

    /// The length of a task before it is fitted to the child: the day shared equally between the subjects, in steps
    /// of 5 minutes.
    func usualTaskMinutes(subjectCount: Int) -> Int {
        let equalShare = hoursPerDay * 60 / subjectCount / 5 * 5
        return min(PlanningConfig.maxTaskMinutes, max(PlanningConfig.minTaskMinutes, equalShare))
    }
}

extension WeekActivity {
    /// Makes this the task for a syllabus topic.
    mutating func setTopic(_ topic: SyllabusTopic) {
        title = topic.title
        syllabusTopicID = topic.id
        isSyllabusGenerated = true
    }
}
