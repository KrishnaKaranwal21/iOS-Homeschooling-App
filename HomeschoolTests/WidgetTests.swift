import Foundation
import XCTest
@testable import Homeschool

/// What the widgets show comes from the same week the app shows.
@MainActor
final class WidgetTests: XCTestCase {
    private let child = PlanFixtures.levelC

    func testTheSnapshotHoldsEachDayOfTheWeekInHomeOrder() throws {
        var plan = WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday)
        plan.activities[0].isDone = true
        plan = plan.shiftingDays(from: "Thu", child: child).plan
        let snapshot = WidgetSnapshot.make(children: [child], plans: [child.id.uuidString: plan], selectedChildID: child.id)
        let entry = try XCTUnwrap(snapshot.child(nil))
        XCTAssertEqual(entry.name, child.displayName)
        for day in WeeklyPlan.dayNames {
            XCTAssertEqual(entry.tasks(on: plan.date(for: day)).map(\.id), plan.activities(on: day).map(\.id), day)
        }
        let monday = entry.tasks(on: plan.date(for: "Mon"))
        XCTAssertEqual(monday.filter(\.isDone).count, plan.activities(on: "Mon").filter(\.isDone).count)
        expect(entry.isDayOff(plan.date(for: "Thu")), "The day off shows as off")
        expect(monday.allSatisfy { !$0.symbol.isEmpty }, "Every task has its subject's symbol")
    }

    func testAChosenChildWinsElseTheOneOpenInTheApp() {
        var other = PlanFixtures.grade10
        other.id = UUID()
        let plans = [child.id.uuidString: WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday),
                     other.id.uuidString: WeeklyPlan.firstWeek(for: other, now: PlanFixtures.wednesday)]
        let snapshot = WidgetSnapshot.make(children: [child, other], plans: plans, selectedChildID: other.id)
        XCTAssertEqual(snapshot.child(nil)?.id, other.id, "No choice: the child open in the app")
        XCTAssertEqual(snapshot.child(child.id)?.id, child.id, "A chosen child")
        XCTAssertEqual(snapshot.child(UUID())?.id, other.id, "A removed child falls back")
    }

    func testAWidgetTickKeepsItsTime() {
        var task = WeekActivity(title: "Fractions", subject: "Mathematics", date: PlanFixtures.wednesday, minutes: 30, helpMinutes: 0)
        let tickedAt = PlanFixtures.wednesday.addingTimeInterval(10 * 3600)
        task.setCompleted(true, at: tickedAt)
        XCTAssertEqual(task.completedAt, tickedAt, "Counted at the time it was ticked in the widget")
        task.setCompleted(false, at: tickedAt.addingTimeInterval(60))
        expect(!task.isDone && task.completedAt == nil, "Unticking clears it")
    }

    func testTheSnapshotSurvivesSavingAndLoading() throws {
        let plan = WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday)
        let snapshot = WidgetSnapshot.make(children: [child], plans: [child.id.uuidString: plan], selectedChildID: child.id)
        let decoded = try JSONDecoder().decode(WidgetSnapshot.self, from: JSONEncoder().encode(snapshot))
        XCTAssertEqual(decoded, snapshot)
    }
}
