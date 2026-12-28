import Foundation

/// Tries out which kinds of task and which lengths work for a child, and learns from what gets finished. The method is
/// called Thompson sampling: a choice that worked often draws high numbers, one with little history draws anything, so
/// now and then it still gets its turn.
///
/// Every choice (`TaskArm`) learns from the child's own results (`LearnerProfile.arms`): a finished task adds 1, a finished
/// task that felt hard adds `PlanningConfig.hardReward`, an undone task adds 0. The planner asks only two small questions:
///
/// - should this task be a little shorter than predicted? Only when shorter tasks look clearly better;
/// - does a slot near the exam go to revision or to new learning?
///
/// The numbers depend on the week, the day and the subject, so planning the same day again gives the same answer.
/// Background: stage C of `Docs/AdaptivePlanner-HybridPlan.md`.
struct TaskBandit {
    let profile: LearnerProfile
    /// Part of every draw: the week being planned.
    let seed: String

    /// A draw for one kind of task at one length.
    func sample(_ arm: TaskArm, key: String) -> Double {
        let stats = profile.arms[arm] ?? LearnerProfile.ArmStats()
        return draw(reward: stats.reward, weight: stats.weight, key: "\(key)|\(arm.type.rawValue)|\(arm.bucket)")
    }

    /// A draw for one kind of task, all lengths together.
    func sample(_ type: TaskType, key: String) -> Double {
        let stats = profile.arms.filter { $0.key.type == type }.values
        return draw(reward: stats.reduce(0) { $0 + $1.reward }, weight: stats.reduce(0) { $0 + $1.weight },
                    key: "\(key)|\(type.rawValue)")
    }

    private func draw(reward: Double, weight: Double, key: String) -> Double {
        var random = SplitMix64(seed: Self.hash("\(seed)|\(key)"))
        return random.beta(alpha: 1 + reward, beta: 1 + max(0, weight - reward))
    }

    /// The next shorter length, when its draw beats this one's by `PlanningConfig.banditShortenMargin`. Otherwise nil, and
    /// the predicted length stays.
    func shorter(than minutes: Int, type: TaskType, key: String) -> Int? {
        let current = TaskArm(type: type, minutes: minutes)
        let step = PlanningConfig.lengthBucketMinutes
        guard current.bucket - step >= PlanningConfig.minTaskMinutes else { return nil }
        let short = TaskArm(type: type, minutes: current.bucket - step)
        guard sample(short, key: key) > sample(current, key: key) + PlanningConfig.banditShortenMargin else { return nil }
        return min(minutes, short.bucket)
    }

    /// Whether a slot goes to revision. `share` is how much revision the day should have, from 0 to 1.
    func prefersRevision(share: Double, key: String) -> Bool {
        share * sample(.revision, key: key) > (1 - share) * sample(.new, key: key)
    }

    /// Turns text into a number that is the same at every launch, unlike Swift's own `Hasher` (the method is FNV-1a).
    static func hash(_ text: String) -> UInt64 {
        text.utf8.reduce(0xCBF2_9CE4_8422_2325) { ($0 ^ UInt64($1)) &* 0x0000_0100_0000_01B3 }
    }
}
