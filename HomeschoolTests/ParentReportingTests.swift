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

    }
}

/// The weekly look back for parents.
@MainActor
final class WeeklySummaryTests: XCTestCase {
    func testSummaryCountsTimeAndNamesWhatWentWellAndWhatNeedsAttention() throws {
        let child = PlanFixtures.levelC
        var plan = WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday)
        for index in plan.activities.indices {
            switch plan.activities[index].subject {
            case "Mathematics":
                plan.activities[index].setCompleted(true)
                plan.activities[index].timeTaken = .more
            case "English": break
            default:
                if plan.day(for: plan.activities[index].date) != "Fri" { plan.activities[index].setCompleted(true) }
            }
        }
        let summary = try XCTUnwrap(WeeklySummary.make(child: child, plan: plan, through: nil, isPastWeek: true))
        let done = plan.activities.filter(\.isDone)
        XCTAssertEqual(summary.title, "Maya’s last week")
        expect(summary.lines[0].hasPrefix("Maya finished \(done.count) of \(plan.activities.count) tasks"), summary.lines[0])
        expect(summary.lines[0].contains(LearningProgress.duration(done.reduce(0) { $0 + $1.learnedMinutes })),
               "Time learned uses the time-it-took answers")
        expect(summary.lines.contains { $0.hasPrefix("Went well: Mathematics") }, "\(summary.lines)")
        expect(summary.lines.contains { $0.hasPrefix("Needs attention: English (0 of") }, "\(summary.lines)")
    }

    func testOnlyUpToTodayAndNotForATinyWeek() {
        let child = PlanFixtures.levelC
        let plan = WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday)
        let monday = plan.date(for: "Mon")
        let summary = WeeklySummary.make(child: child, plan: plan, through: monday, isPastWeek: false)
        XCTAssertEqual(summary?.lines.first, "Maya finished 0 of \(plan.activities(on: "Mon").count) tasks (0 min of learning).")
        var tiny = plan
        tiny.activities = Array(plan.activities.prefix(2))
        XCTAssertNil(WeeklySummary.make(child: child, plan: tiny, through: nil, isPastWeek: true), "Too little to sum up")
    }
}
