import CoreML
import Foundation

/// Stage B of `Docs/AdaptivePlanner-HybridPlan.md`: predicts whether a planned task will be finished and how long it
/// will really take, with the Core ML model trained in `MLBackend/` (`LearnerOutcomes.mlmodel`), blended with the
/// learner profile's own estimates (stage A). Runs on the device; nothing is sent anywhere.
final class LearnerPredictor {
    /// A prediction for one task.
    struct Outcome: Equatable {
        /// Chance the task is finished, 0–1.
        var completion: Double
        /// Time taken ÷ planned time (1 = as planned).
        var pace: Double
    }

    /// The bundled model, or nil if it cannot be loaded (the planner then uses stage A alone).
    static let shared = LearnerPredictor()

    private let model: MLModel
    /// Re-planning asks the same questions many times a day; trees give the same answer, so it is kept.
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
        Self.blend(model: modelOutcome(for: features), stageA: Self.stageA(profile: profile, subject: subject),
                   resolvedTasks: profile.resolvedTasks, subjectEvidence: profile.evidence(subject: subject))
    }

    /// The learner profile's own estimate for a subject.
    static func stageA(profile: LearnerProfile, subject: String) -> Outcome {
        Outcome(completion: profile.completionProbability(subject: subject), pace: profile.pace(subject: subject))
    }

    /// Which estimate to trust, from held-out simulated children (`MLBackend/.../evaluate.py`): the model predicts
    /// completion better at every amount of history, but time taken only once the cold start is over.
    ///
    /// Safety net: when the child's own record in the subject is solid (`subjectEvidence` weighted outcomes) and the
    /// model disagrees with it by more than `PlanningConfig.modelDisagreement`, the child is unlike the children the
    /// model learned from (for example one who never does English), so the record wins for both answers.
    static func blend(model: Outcome?, stageA: Outcome, resolvedTasks: Int, subjectEvidence: Double = 0) -> Outcome {
        guard let model else { return stageA }
        if subjectEvidence >= PlanningConfig.solidSubjectEvidence,
           abs(model.completion - stageA.completion) > PlanningConfig.modelDisagreement {
            return stageA
        }
        let pace = resolvedTasks >= PlanningConfig.minimumResolvedTasks ? model.pace : stageA.pace
        return Outcome(completion: model.completion, pace: pace)
    }
}
