import Foundation
import XCTest
@testable import Homeschool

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
