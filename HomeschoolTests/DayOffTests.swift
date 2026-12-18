import Foundation
import XCTest
@testable import Homeschool

/// One-tap day off: tasks move on, nothing counts as skipped, planners leave the day empty.
@MainActor
final class DayOffTests: XCTestCase {
    private let child = PlanFixtures.levelC

    private func ids(_ plan: WeeklyPlan, _ day: String) -> [UUID] {
        plan.activities(on: day).filter { !$0.isDone }.map(\.id)
    }

    func testEverythingShiftsOneLearningDayInOrder() throws {
        // Level C learns Mon, Tue, Thu, Fri. Tuesday off: Tue → Thu, Thu → Fri, Friday's planner tasks to next week.
        var plan = WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday)
        var family = WeekActivity(title: "Library visit", subject: "English", date: plan.date(for: "Fri"), minutes: 30, helpMinutes: 0)
        family.notes = "Return the books"
        plan.activities.append(family)
        var done = plan.activities(on: "Thu")[0]
        done.isDone = true
        plan.activities[plan.activities.firstIndex { $0.id == done.id }!] = done

        let result = plan.shiftingDays(from: "Tue", child: child)
        XCTAssertEqual(Set(ids(result.plan, "Thu")), Set(ids(plan, "Tue")), "Tuesday's tasks are now on Thursday")
        XCTAssertEqual(Set(ids(result.plan, "Fri")), Set(ids(plan, "Thu")).union([family.id]),
                       "Thursday's tasks are on Friday; the family's own Friday task stays")
        XCTAssertEqual(Set(result.dropped.map(\.id)), Set(ids(plan, "Fri")).subtracting([family.id]),
                       "Friday's planner tasks come back next week")
        expect(result.plan.activities(on: "Thu").contains { $0.id == done.id }, "A finished task never moves")
        expect(result.plan.activities(on: "Tue").filter { !$0.isDone }.isEmpty && result.plan.offDays == ["Tue"], "Tuesday is off")
        XCTAssertEqual(result.plan.activities(on: "Mon"), plan.activities(on: "Mon"), "Earlier days are untouched")
        XCTAssertEqual(result.plan.days, plan.days, "No day added")
    }

    func testAFreeDayCatchesTheShift() throws {
        let plan = WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday)
        XCTAssertEqual(plan.freeDays(after: "Tue", child: child), ["Wed", "Sat", "Sun"])

        // Saturday: the whole chain moves and ends there; nothing goes to next week.
        let saturday = plan.shiftingDays(from: "Tue", child: child, freeDay: "Sat")
        XCTAssertEqual(Set(ids(saturday.plan, "Thu")), Set(ids(plan, "Tue")))
        XCTAssertEqual(Set(ids(saturday.plan, "Fri")), Set(ids(plan, "Thu")))
        XCTAssertEqual(Set(ids(saturday.plan, "Sat")), Set(ids(plan, "Fri")))
        expect(saturday.dropped.isEmpty, "Nothing goes to next week")
        expect(saturday.plan.days.contains("Sat"), "Saturday joins the week")
        expect(saturday.plan.activities(on: "Sat").allSatisfy { $0.isPinned == true }, "Pinned, so planners keep them")
        let replanned = saturday.plan.reconciled(with: child)
        XCTAssertEqual(Set(ids(replanned, "Sat")), Set(ids(plan, "Fri")), "Re-planning keeps Saturday")
        expect(replanned.activities(on: "Tue").isEmpty, "and the day off empty")

        // Wednesday, right after: only Tuesday moves; Thursday and Friday stay as they were.
        let wednesday = plan.shiftingDays(from: "Tue", child: child, freeDay: "Wed")
        XCTAssertEqual(Set(ids(wednesday.plan, "Wed")), Set(ids(plan, "Tue")))
        XCTAssertEqual(wednesday.plan.activities(on: "Thu"), plan.activities(on: "Thu"))
        XCTAssertEqual(wednesday.plan.activities(on: "Fri"), plan.activities(on: "Fri"))
        expect(wednesday.dropped.isEmpty, "Nothing goes to next week")
    }

    func testEverySevenDaysJustShifts() throws {
        var everyDay = child
        everyDay.learningDays = Set(WeeklyPlan.dayNames)
        let plan = WeeklyPlan.firstWeek(for: everyDay, now: PlanFixtures.wednesday)
        expect(plan.freeDays(after: "Wed", child: everyDay).isEmpty, "No free day to offer: just confirm")
        let result = plan.shiftingDays(from: "Wed", child: everyDay)
        for (from, to) in [("Wed", "Thu"), ("Thu", "Fri"), ("Fri", "Sat"), ("Sat", "Sun")] {
            XCTAssertEqual(Set(ids(result.plan, to)), Set(ids(plan, from)), "\(from) → \(to)")
        }
        XCTAssertEqual(Set(result.dropped.map(\.id)), Set(ids(plan, "Sun")), "Sunday's tasks come back next week")
    }

    func testTheLastLearningDayGoesToNextWeek() {
        let plan = WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday)
        let result = plan.shiftingDays(from: "Fri", child: child)
        XCTAssertEqual(Set(result.dropped.map(\.id)), Set(ids(plan, "Fri")))
        expect(result.moved.isEmpty, "Nothing to shift into")
    }

    func testPlannersLeaveTheDayOffEmpty() {
        let plan = WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday).shiftingDays(from: "Thu", child: child).plan
        let replanned = plan.reconciled(with: child)
        expect(replanned.activities(on: "Thu").isEmpty, "The rule planner plans nothing on the day off")
        expect(replanned.days.contains("Thu"), "The day stays in the week")
        let decoded = try? JSONDecoder().decode(WeeklyPlan.self, from: JSONEncoder().encode(plan))
        XCTAssertEqual(decoded?.offDays, ["Thu"], "Saved and loaded")
    }

    func testADayOffIsNotCountedAsSkipped() throws {
        let before = WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday)
        let result = before.shiftingDays(from: "Tue", child: child)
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
