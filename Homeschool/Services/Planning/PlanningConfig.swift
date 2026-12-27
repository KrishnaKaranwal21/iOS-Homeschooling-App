import Foundation

/// Starting values for the adaptive planner, to be tuned on pilot data.
/// `MLBackend/src/learnook_ml/config.py` repeats the ones that training needs; change both together.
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
    /// How long a parent helps with a planned task, when their support hours allow it.
    static let helpMinutesPerTask = 15

    /// A day asks 40 % more than the child usually finishes. With 1.1 days kept shrinking (plan less, finish less,
    /// plan less), and children learned 23 % less than with the usual plan; with 1.4 and the top-up of task lengths
    /// they keep about 93 % of the usual plan's learning while finishing more of their tasks (`LearningBenefitTests`).
    static let capacityStretch = 1.4
    /// A day never shrinks below this share of the hours per day.
    static let capacityFloor = 0.4
    /// Subjects finished less often than this get short tasks.
    static let shortTaskBelowCompletion = 0.5
    static let shortTaskMinutes = 30

    // MARK: - Revision

    /// Revision weight 1 / (1 + e^(k × (daysUntilExam − T0))).
    static let revisionMidpointDays = 60.0
    static let revisionSteepness = 0.1
    /// Revision never takes more than this share of the planned tasks.
    static let maxRevisionShare = 0.7
    /// Days after a topic was last done before it is revised: after the first time, the second, then every time.
    static let revisionIntervalDays = [2, 7, 21]
    /// Topics marked hard come back sooner.
    static let hardIntervalFactor = 0.5
    /// A revision task is never longer than this.
    static let revisionMaxMinutes = 30
    /// Spare time on a day is filled with short revision, only for children who finish at least this share.
    static let spareRevisionMinCompletion = 0.75
    static let spareRevisionMinutes = 20

    // MARK: - Bandit

    static let lengthBucketMinutes = 15
    /// Reward for a finished task that felt hard (a finished task that did not counts 1).
    static let hardReward = 0.5
    /// A shorter length must look this much better in the draw before a task is shortened.
    static let banditShortenMargin = 0.1

    // MARK: - Core ML model

    /// The child's own record in a subject overrides the Core ML model when it holds at least this many (weighted)
    /// outcomes and the two disagree on the chance of finishing by more than `modelDisagreement`.
    static let solidSubjectEvidence = 5.0
    static let modelDisagreement = 0.25

    // MARK: - Time answers

    /// What the family's quick time answer means compared with the planned minutes.
    static func paceRatio(_ timeTaken: TimeTaken) -> Double {
        switch timeTaken {
        case .less: 0.75
        case .aboutRight: 1.0
        case .more: 1.4
        }
    }
}
