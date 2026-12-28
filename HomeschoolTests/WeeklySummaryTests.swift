import Foundation
import XCTest
@testable import Homeschool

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
