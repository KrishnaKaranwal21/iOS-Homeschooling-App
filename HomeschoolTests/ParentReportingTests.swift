import Foundation
import XCTest
@testable import Homeschool

/// What the parent is shown about time and the plan: real time learned, who rated, and the "why this plan" note.
@MainActor
final class ParentReportingTests: XCTestCase {
    func testTimeLearnedFollowsTheTimeItTookAnswer() {
        var task = WeekActivity(title: "Tall Trees", subject: "English", date: PlanFixtures.wednesday, minutes: 40)
        task.setCompleted(true)
        XCTAssertEqual(task.learnedMinutes, 40, "No answer: the planned time")
        task.timeTaken = .more
        XCTAssertEqual(task.learnedMinutes, 55, "Took longer: 40 × 1.4 = 56, to the nearest 5")
        task.timeTaken = .less
        XCTAssertEqual(task.learnedMinutes, 30, "Quicker: 40 × 0.75")

        var plan = WeeklyPlan.firstWeek(for: PlanFixtures.levelC, now: PlanFixtures.wednesday)
        let index = plan.activities.firstIndex { plan.day(for: $0.date) == "Mon" }!
        plan.activities[index].setCompleted(true)
        plan.activities[index].timeTaken = .more
        let expected = plan.activities[index].learnedMinutes
        XCTAssertEqual(plan.learningSummary(on: "Mon", childName: "Maya").minutes, expected, "The day's wrap-up uses it")
        XCTAssertNotEqual(expected, plan.activities[index].minutes)
    }

    func testRatingsAreLoggedAsTheParents() throws {
        var plan = WeeklyPlan.firstWeek(for: PlanFixtures.levelC, now: PlanFixtures.wednesday)
        let before = plan
        plan.activities[0].setCompleted(true)
        plan.activities[0].difficulty = .hard
        let rated = try XCTUnwrap(LearningEvent.changes(from: before, to: plan, childID: UUID(), cause: .family)
            .first { $0.kind == .rated })
        XCTAssertEqual(rated.ratedBy, .parent)
    }

    func testPlanNoteUsesThePlannersChanceAndTheUsualHour() throws {
        let child = PlanFixtures.levelC
        let run = Simulation.run(child: child, archetype: .steady, weeks: 3, seed: 5)
        let monday = Simulation.start.addingTimeInterval(21 * 86_400 + 9 * 3600)
        let profile = LearnerProfile(events: run.events, now: monday)
        var plan = WeeklyPlan.firstWeek(for: child, now: monday, completedTopicIDs: run.completedTopics,
                                        engine: AdaptivePlanEngine(profile: profile, today: monday))

        // The planner's blended chance says English is rarely finished, so the note explains the short tasks.
        let short = try XCTUnwrap(PlanNoteFacts.make(child: child, plan: plan, profile: profile, today: monday,
                                                     completion: { $0 == "English" ? 0.2 : 0.9 }))
        expect(short.plainText.contains("English tasks are kept short"), short.plainText)

        // With a start time set, the note says harder work sits near the usual hour (10 in the simulation).
        plan.startTimes["Tue"] = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: plan.date(for: "Tue"))
        let timed = try XCTUnwrap(PlanNoteFacts.make(child: child, plan: plan, profile: profile, today: monday))
        expect(timed.plainText.contains("Harder tasks are placed near"), timed.plainText)
        expect(timed.accepts(timed.plainText), "Its own numbers pass the wording check")
    }
}
