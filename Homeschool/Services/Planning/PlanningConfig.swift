import Foundation

/// Starting values for the adaptive planner, to be tuned on pilot data.
/// They mirror `MLBackend/src/learnook_ml/config.py`; change both together.
enum PlanningConfig {
    /// Evidence loses half its weight every three weeks.
    static let halfLifeDays = 21.0
    /// Cold start: the rule-based planner runs until the child has this much history.
    static let minimumResolvedTasks = 10
    static let minimumHistoryDays = 14
    /// "Recent completion" looks back this many days.
    static let recentDays = 7

    static let maxTasksPerDay = 5
    static let minTaskMinutes = 15
    static let maxTaskMinutes = 60

    /// A day may ask a little more than the child usually finishes, so the load can grow.
    static let capacityStretch = 1.1
    /// A day never shrinks below this share of the hours per day.
    static let capacityFloor = 0.4
    /// Subjects finished less often than this get short tasks.
    static let shortTaskBelowCompletion = 0.5
    static let shortTaskMinutes = 30

    /// What the family's quick time answer means compared with the planned minutes.
    static func paceRatio(_ timeTaken: TimeTaken) -> Double {
        switch timeTaken {
        case .less: 0.75
        case .aboutRight: 1.0
        case .more: 1.4
        }
    }
}
