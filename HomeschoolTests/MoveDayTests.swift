import Foundation
import XCTest
@testable import Homeschool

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
