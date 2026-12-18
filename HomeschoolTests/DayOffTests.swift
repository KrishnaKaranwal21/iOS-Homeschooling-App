import Foundation
import XCTest
@testable import Homeschool

/// One-tap day off: tasks move on, nothing counts as skipped, planners leave the day empty.
@MainActor
final class DayOffTests: XCTestCase {
    private let child = PlanFixtures.levelC

    func testTasksMoveWhereThereIsRoomAndFamilyTasksAlwaysMove() throws {
        var plan = WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday)
        var family = WeekActivity(title: "Library visit", subject: "English", date: plan.date(for: "Tue"), minutes: 30, helpMinutes: 0)
        family.notes = "Return the books"
        plan.activities.append(family)
        let tuesday = plan.activities(on: "Tue").filter { !$0.isDone }

        // Thursday and Friday are full (4 hours each), so only the family's own task moves.
        let full = plan.takingDayOff("Tue", child: child)
        expect(full.plan.offDays == ["Tue"], "Tuesday is marked off")
        expect(full.plan.activities(on: "Tue").isEmpty, "Nothing is left on Tuesday")
        XCTAssertEqual(full.moved.map(\.id), [family.id], "The family's own task moves even to a full day")
        XCTAssertEqual(full.dropped.count, tuesday.count - 1, "Planner tasks with no room come back later")

        // With more hours, planner tasks move too, to the least busy later days, without going over.
        var roomy = child
        roomy.hoursPerDay = 8
        let moved = plan.takingDayOff("Tue", child: roomy)
        XCTAssertEqual(moved.moved.count, tuesday.count)
        XCTAssertEqual(moved.dropped.count, 0)
        for day in ["Thu", "Fri"] { expect(moved.plan.minutes(on: day) <= roomy.hoursPerDay * 60, "\(day) stays within the hours") }
        expect(moved.plan.activities(on: "Mon") == plan.activities(on: "Mon"), "Earlier days are untouched")
    }

    func testPlannersLeaveTheDayOffEmpty() {
        let plan = WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday).takingDayOff("Thu", child: child).plan
        let replanned = plan.reconciled(with: child)
        expect(replanned.activities(on: "Thu").isEmpty, "The rule planner plans nothing on the day off")
        expect(replanned.days.contains("Thu"), "The day stays in the week")
        let decoded = try? JSONDecoder().decode(WeeklyPlan.self, from: JSONEncoder().encode(plan))
        XCTAssertEqual(decoded?.offDays, ["Thu"], "Saved and loaded")
    }

    func testADayOffIsNotCountedAsSkipped() throws {
        let before = WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday)
        let result = before.takingDayOff("Tue", child: child)
        var withDropped = result.plan
        withDropped.activities += result.dropped
        let id = child.id
        let tuesday = before.date(for: "Tue").addingTimeInterval(8 * 3600)
        let events = LearningEvent.changes(from: nil, to: before, childID: id, cause: .planner, now: before.weekStart)
            + LearningEvent.changes(from: before, to: withDropped, childID: id, cause: .family, now: tuesday)
            + LearningEvent.changes(from: withDropped, to: result.plan, childID: id, cause: .planner, now: tuesday)
        expect(!events.contains { $0.kind == .removed }, "Nothing is logged as removed by the family")
        let profile = LearnerProfile(events: events, now: PlanFixtures.nextWednesday)
        expect(!profile.outcomes.contains { $0.day == LearningEvent.day(before.date(for: "Tue")) },
               "No outcome is recorded for the day off")
    }
}
