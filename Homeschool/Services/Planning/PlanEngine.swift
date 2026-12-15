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
