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
            let date = plan.date(for: day)
            let home = LearningProgress(plan: plan, selectedSubjects: child.subjectNames).homeTasks(on: date)
            XCTAssertEqual(entry.tasks(on: date).map(\.id), home.map(\.id), "\(day): Home's order")
            XCTAssertEqual(entry.tasks(on: date).map(\.tint), home.map { $0.subjectIndex % SubjectCardPalette.all.count },
                           "\(day): Home's colours")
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

    func testGatheringsPutTheFamilysOwnFirstAndDropFinishedOnes() throws {
        var events = Array(MockData.events.prefix(4))
        let now = PlanFixtures.wednesday
        for index in events.indices {
            events[index].start = now.addingTimeInterval(Double(index + 1) * 86_400)
            events[index].end = events[index].start.addingTimeInterval(3_600)
        }
        events[0].end = now.addingTimeInterval(-60)          // already over
        events[0].start = now.addingTimeInterval(-3_660)
        let saved = events[3].storageKey
        let items = WidgetSnapshot.events(events, saved: [saved], registered: [events[2].id], now: now)
        XCTAssertEqual(items.map(\.id), [events[2].storageKey, events[3].storageKey, events[1].storageKey],
                       "Going and saved first, then the rest; a finished one is gone")
        expect(items[0].isGoing && items[1].isSaved, "Marked as the family's")
    }

    func testLockedAndBlockedChatsNeverReachTheHomeScreen() {
        var open = ChatThread(title: "Aditi Joshi")
        open.messages = [ChatMessage(text: "Hi!", date: PlanFixtures.wednesday, isMine: false)]
        open.unreadCount = 2
        var locked = ChatThread(title: "Private")
        locked.isLocked = true
        var blocked = ChatThread(title: "Blocked")
        blocked.isBlocked = true
        let chats = WidgetSnapshot.chats([open, locked, blocked])
        XCTAssertEqual(chats.map(\.title), ["Aditi Joshi"])
        XCTAssertEqual(chats.first?.unread, 2)
        XCTAssertEqual(chats.first?.preview, "Hi!")
    }

    func testWidgetLinksOpenTheRightPlace() {
        let key = "Family Singalong|1797000000"
        let url = WidgetLink.event(key)
        XCTAssertEqual(url.host, "event")
        XCTAssertEqual(url.pathComponents.dropFirst().first, key, "The event key survives the link")
        XCTAssertEqual(WidgetLink.chat(PlanFixtures.levelC.id).pathComponents.last, PlanFixtures.levelC.id.uuidString)
    }
}
