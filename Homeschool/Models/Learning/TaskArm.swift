import Foundation

/// One arm of the task bandit: a kind of task at a length bucket (15, 30, 45 or 60 minutes).
struct TaskArm: Hashable {
    let type: TaskType
    let bucket: Int

    init(type: TaskType, minutes: Int) {
        self.type = type
        bucket = Self.bucket(for: minutes)
    }

    /// The nearest of 15, 30, 45 and 60 minutes.
    static func bucket(for minutes: Int) -> Int {
        let step = PlanningConfig.lengthBucketMinutes
        let nearest = Int((Double(minutes) / Double(step)).rounded()) * step
        return min(PlanningConfig.maxTaskMinutes, max(step, nearest))
    }
}
