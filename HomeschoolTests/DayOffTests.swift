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

/// "Move the whole day…": the family picks the day, so the tasks stay there.
@MainActor
final class MoveDayTests: XCTestCase {
    private let child = PlanFixtures.levelC

    func testTheWholeDayMovesTogetherAndStaysPut() throws {
        let plan = WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday)
        let tuesday = plan.activities(on: "Tue").filter { !$0.isDone }
        XCTAssertEqual(plan.daysAfter("Tue"), ["Wed", "Thu", "Fri", "Sat", "Sun"], "Any later day, learning day or not")

        let result = plan.movingDay("Tue", to: "Sat")
        XCTAssertEqual(Set(result.moved.map(\.id)), Set(tuesday.map(\.id)))
        expect(result.plan.activities(on: "Tue").isEmpty && result.plan.offDays == ["Tue"], "Tuesday is off")
        expect(result.plan.days.contains("Sat"), "Saturday joins this week")
        expect(result.plan.activities(on: "Sat").allSatisfy { $0.isPinned == true && !$0.isAutoPlanned },
               "Pinned, so planners keep them")

        // Re-planning (rules or Smart planning) leaves them on Saturday and Tuesday empty.
        let replanned = result.plan.reconciled(with: child)
        XCTAssertEqual(Set(replanned.activities(on: "Sat").map(\.id)), Set(tuesday.map(\.id)))
        expect(replanned.activities(on: "Tue").isEmpty, "Nothing is planned on the day off")
        let run = Simulation.run(child: child, archetype: .steady, weeks: 3, seed: 2)
        let profile = LearnerProfile(events: run.events, now: PlanFixtures.wednesday)
        let adaptive = result.plan.reconciled(with: child, engine: AdaptivePlanEngine(profile: profile, today: PlanFixtures.wednesday))
        XCTAssertEqual(Set(adaptive.activities(on: "Sat").map(\.id)), Set(tuesday.map(\.id)))
    }
}

/// The start date asked at setup: nothing is planned before it.
@MainActor
final class StartDateTests: XCTestCase {
    func testNothingIsPlannedBeforeTheStart() {
        var child = PlanFixtures.levelC
        child.startDate = PlanFixtures.date(2026, 12, 17)   // Thursday of the fixture week
        let week = WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday)
        XCTAssertEqual(week.days, ["Thu", "Fri"], "Monday and Tuesday come before the start")
        expect(week.activities.allSatisfy { !child.isBeforeStart($0.date) }, "No task before Thursday")
        expect(week.reconciled(with: child) == week, "Re-planning keeps it")
        let issues = PlanValidator().issues(in: week, for: child).filter { $0.rule != .subjectMissing }
        XCTAssertEqual(issues, [])
    }

    func testAStartNextWeekLeavesThisWeekEmptyAndPlansNextWeek() {
        var child = PlanFixtures.levelC
        child.startDate = PlanFixtures.date(2026, 12, 21)   // next Monday
        let thisWeek = WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday)
        expect(thisWeek.activities.isEmpty && thisWeek.days.isEmpty, "Nothing this week")
        let nextWeek = WeeklyPlan.homeWeek(for: child, savedPlan: thisWeek, now: PlanFixtures.nextWednesday)
        XCTAssertEqual(nextWeek.days, ["Mon", "Tue", "Thu", "Fri"], "The usual week from the start")
        expect(!nextWeek.activities.isEmpty, "with tasks")
    }

    func testChildrenSetUpBeforeKeepTheirPlans() throws {
        XCTAssertNil(PlanFixtures.levelC.startDate)
        let json = try JSONEncoder().encode(PlanFixtures.levelC)
        let decoded = try JSONDecoder().decode(Child.self, from: json)
        XCTAssertNil(decoded.startDate, "Older children load without a start date and plan as before")
    }
}
