import CoreML
import Foundation

/// Predicts whether a planned task will be finished and how long it will really take. It blends the Core ML model trained
/// in `MLBackend/` (`LearnerOutcomes.mlmodel`) with the child's own record. Runs on the device; nothing is sent anywhere.
/// Background: stage B of `Docs/AdaptivePlanner-HybridPlan.md`.
final class LearnerPredictor {
    /// A prediction for one task.
    struct Outcome: Equatable {
        /// Chance the task is finished, 0–1.
        var completion: Double
        /// Time taken ÷ planned time (1 = as planned).
        var pace: Double
    }

    /// The model that comes with the app. Nil if it can't be loaded: the planner then uses the child's own record alone.
    static let shared = LearnerPredictor()

    private let model: MLModel
    /// Planning asks the same questions many times a day. The model always answers them the same, so answers are kept.
    private var cache: [[Double]: Outcome] = [:]

    init?(bundle: Bundle = .main) {
        let configuration = MLModelConfiguration()
        configuration.computeUnits = .cpuOnly
        guard let url = bundle.url(forResource: "LearnerOutcomes", withExtension: "mlmodelc"),
              let model = try? MLModel(contentsOf: url, configuration: configuration) else { return nil }
        self.model = model
    }

    /// The model's prediction alone, or nil if Core ML fails.
    func modelOutcome(for features: LearnerFeatures) -> Outcome? {
        let values = features.values
        if let cached = cache[values] { return cached }
        let inputs = Dictionary(uniqueKeysWithValues: zip(LearnerFeatures.names, values.map { MLFeatureValue(double: $0) }))
        guard let provider = try? MLDictionaryFeatureProvider(dictionary: inputs),
              let output = try? model.prediction(from: provider),
              let completion = output.featureValue(for: "completionProbability")?.doubleValue,
              let logPace = output.featureValue(for: "logPace")?.doubleValue else { return nil }
        let outcome = Outcome(completion: min(1, max(0, completion)), pace: exp(logPace))
        if cache.count > 20_000 { cache.removeAll() }
        cache[values] = outcome
        return outcome
    }

    /// The prediction the planner uses for a task.
    func outcome(for features: LearnerFeatures, profile: LearnerProfile, subject: String) -> Outcome {
        Self.blend(model: modelOutcome(for: features), ownRecord: Self.ownRecord(in: subject, profile: profile),
                   resolvedTasks: profile.resolvedTasks, subjectEvidence: profile.evidence(subject: subject))
    }

    /// What to expect in a subject from the child's own results alone.
    static func ownRecord(in subject: String, profile: LearnerProfile) -> Outcome {
        Outcome(completion: profile.completionProbability(subject: subject), pace: profile.pace(subject: subject))
    }

    /// Chooses which estimate to trust. In tests with simulated children (`MLBackend/.../evaluate.py`) the model was better
    /// at predicting whether a task gets finished, but it needs some history before it is better at the time.
    ///
    /// Sometimes a child is unlike the ones the model learned from, for example one who never does English. So when the
    /// child has enough results in the subject and the model clearly disagrees with them, the child's own record wins.
    static func blend(model: Outcome?, ownRecord: Outcome, resolvedTasks: Int, subjectEvidence: Double = 0) -> Outcome {
        guard let model else { return ownRecord }
        if subjectEvidence >= PlanningConfig.solidSubjectEvidence,
           abs(model.completion - ownRecord.completion) > PlanningConfig.modelDisagreement {
            return ownRecord
        }
        let pace = resolvedTasks >= PlanningConfig.minimumResolvedTasks ? model.pace : ownRecord.pace
        return Outcome(completion: model.completion, pace: pace)
    }
}
