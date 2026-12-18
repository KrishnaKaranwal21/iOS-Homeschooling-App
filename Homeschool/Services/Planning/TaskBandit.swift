import Foundation

/// Thompson sampling over task types and lengths (stage C of `Docs/AdaptivePlanner-HybridPlan.md`).
///
/// Every arm (`TaskArm`) starts at Beta(1, 1) and learns from the child's own outcomes (`LearnerProfile.arms`):
/// a finished task adds 1, a finished task that felt hard adds `PlanningConfig.hardReward`, an undone task adds 0.
/// The planner asks it two small questions and keeps everything else exact:
///
/// - should this task be one length bucket shorter than predicted? Only when shorter tasks look clearly better;
/// - does the odd revision slot near the exam go to revision or new learning?
///
/// Draws are seeded by the week, the day and the subject, so re-planning gives the same answer and a plan does not
/// jump about from one morning to the next.
struct TaskBandit {
    let profile: LearnerProfile
    /// Mixed into every seed; the week being planned.
    let seed: String

    /// A draw from the arm's Beta posterior.
    func sample(_ arm: TaskArm, key: String) -> Double {
        let stats = profile.arms[arm] ?? LearnerProfile.ArmStats()
        var random = SplitMix64(seed: Self.hash("\(seed)|\(key)|\(arm.type.rawValue)|\(arm.bucket)"))
        return random.beta(alpha: 1 + stats.reward, beta: 1 + max(0, stats.weight - stats.reward))
    }

    /// A draw for a task type over all its lengths.
    func sample(_ type: TaskType, key: String) -> Double {
        let matching = profile.arms.filter { $0.key.type == type }.values
        let reward = matching.reduce(0) { $0 + $1.reward }
        let weight = matching.reduce(0) { $0 + $1.weight }
        var random = SplitMix64(seed: Self.hash("\(seed)|\(key)|\(type.rawValue)"))
        return random.beta(alpha: 1 + reward, beta: 1 + max(0, weight - reward))
    }

    /// A length one bucket shorter than `minutes`, when the shorter arm's draw beats this one's by
    /// `PlanningConfig.banditShortenMargin`; otherwise nil and the predicted length stands.
    func shorter(than minutes: Int, type: TaskType, key: String) -> Int? {
        let current = TaskArm(type: type, minutes: minutes)
        let step = PlanningConfig.lengthBucketMinutes
        guard current.bucket - step >= PlanningConfig.minTaskMinutes else { return nil }
        let short = TaskArm(type: type, minutes: current.bucket - step)
        guard sample(short, key: key) > sample(current, key: key) + PlanningConfig.banditShortenMargin else { return nil }
        return min(minutes, short.bucket)
    }

    /// Whether a slot that is `share` revision (0–1) goes to revision: the share weighs each type's draw.
    func prefersRevision(share: Double, key: String) -> Bool {
        share * sample(.revision, key: key) > (1 - share) * sample(.new, key: key)
    }

    /// FNV-1a, stable across launches (unlike `Hasher`).
    static func hash(_ text: String) -> UInt64 {
        text.utf8.reduce(0xCBF2_9CE4_8422_2325) { ($0 ^ UInt64($1)) &* 0x0000_0100_0000_01B3 }
    }
}

// MARK: - SplitMix64

/// A small seeded generator with the draws the bandit needs.
struct SplitMix64 {
    private var state: UInt64
    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// Uniform in (0, 1).
    mutating func unit() -> Double { (Double(next() >> 11) + 0.5) / Double(1 << 53) }

    mutating func normal() -> Double {
        sqrt(-2 * log(unit())) * cos(2 * .pi * unit())
    }

    /// Marsaglia and Tsang; every shape here is at least 1 because of the Beta(1, 1) prior.
    mutating func gamma(shape: Double) -> Double {
        let d = shape - 1.0 / 3.0
        let c = 1 / sqrt(9 * d)
        while true {
            let x = normal()
            let v = pow(1 + c * x, 3)
            guard v > 0 else { continue }
            let u = unit()
            if log(u) < 0.5 * x * x + d - d * v + d * log(v) { return d * v }
        }
    }

    mutating func beta(alpha: Double, beta: Double) -> Double {
        let x = gamma(shape: alpha)
        return x / (x + gamma(shape: beta))
    }
}
