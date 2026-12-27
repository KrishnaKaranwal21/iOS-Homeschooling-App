import Foundation
import XCTest
@testable import Homeschool

/// Locks the rule-based planner's behaviour so it stays the same behind `PlanEngine` and stays a dependable fallback
/// for the adaptive engine.
@MainActor
final class PlannerCharacterizationTests: XCTestCase {
    func testScenariosMatchRecordedPlans() {
        let scenarios = PlanFixtures.scenarios()
        XCTAssertEqual(Set(scenarios.map(\.name)), Set(PlannerGolden.fingerprints.keys), "Every scenario has a recording")
        for scenario in scenarios {
            XCTAssertEqual(PlanFixtures.fingerprint(scenario.plan), PlannerGolden.fingerprints[scenario.name],
                           "Planner output changed for \(scenario.name)")
        }
    }

    func testReconcilingAnUnchangedWeekKeepsItEqual() {
        let child = PlanFixtures.levelC
        let plan = WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday)
        expect(plan.reconciled(with: child) == plan, "Regenerated tasks reuse their IDs, so nothing changes")
    }

    func testReconcileIsIdempotent() {
        let edited = PlanFixtures.editedLevelCWeek()
        let completed = PlanFixtures.completedTopics(in: [edited])
        let once = edited.reconciled(with: PlanFixtures.editedLevelC, completedTopicIDs: completed)
        let twice = once.reconciled(with: PlanFixtures.editedLevelC, completedTopicIDs: completed)
        expect(once == twice, "Running reconcile twice gives the same plan")
    }

    func testFamilyTasksSurviveReconcile() {
        let edited = PlanFixtures.editedLevelCWeek()
        let reconciled = edited.reconciled(with: PlanFixtures.editedLevelC,
                                           completedTopicIDs: PlanFixtures.completedTopics(in: [edited]))
        for activity in edited.activities where !activity.isAutoPlanned {
            expect(reconciled.activities.contains(activity), "Kept unchanged: \(activity.title)")
        }
    }

    func testHomeWeekReturnsTheSavedPlanForTheSameWeek() {
        let saved = PlanFixtures.editedLevelCWeek()
        let home = WeeklyPlan.homeWeek(for: PlanFixtures.levelC, savedPlan: saved, now: PlanFixtures.wednesday)
        expect(home == saved, "A saved week in the current calendar week is used as it is")
    }

    func testPlanningUsesTheGivenEngine() {
        let engine = RecordingEngine()
        let child = PlanFixtures.levelC
        let plan = WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday, engine: engine)
        expect(plan.activities.map(\.title) == ["From engine"], "firstWeek takes its tasks from the engine")
        expect(engine.requests.first?.days == ["Mon", "Tue", "Thu", "Fri"], "The engine is asked for the learning days")

        let edited = PlanFixtures.editedLevelCWeek()
        _ = edited.reconciled(with: child, completedTopicIDs: ["done-topic"], engine: engine)
        let request = engine.requests.last!
        expect(request.kept.allSatisfy { !$0.isAutoPlanned }, "Only family and completed tasks are passed as kept")
        expect(request.reusing.allSatisfy(\.isAutoPlanned), "Only untouched planner tasks are offered for reuse")
        expect(request.kept.count + request.reusing.count == edited.activities.count, "Every task is either kept or reused")
        expect(request.completedTopicIDs == ["done-topic"], "Completed topics reach the engine")
    }
}

/// Returns one fixed task and remembers what it was asked.
@MainActor
private final class RecordingEngine: PlanEngine {
    var requests: [PlanRequest] = []

    func plannedActivities(for request: PlanRequest) -> [WeekActivity] {
        requests.append(request)
        guard let day = request.days.first else { return [] }
        var activity = WeekActivity(title: "From engine", subject: "Mathematics", date: request.week.date(for: day))
        activity.isSyllabusGenerated = true
        return [activity]
    }
}
