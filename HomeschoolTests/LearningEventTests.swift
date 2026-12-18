import Foundation
import XCTest
@testable import Homeschool

/// The learning log: which changes to a week become which events, and that the events match the backend schema.
@MainActor
final class LearningEventTests: XCTestCase {
    private let childID = PlanFixtures.levelC.id
    /// Each call plans a fresh week with new task IDs, so a test takes one copy and compares against it.
    private func makeWeek() -> WeeklyPlan { WeeklyPlan.firstWeek(for: PlanFixtures.levelC, now: PlanFixtures.wednesday) }

    private func kinds(from old: WeeklyPlan?, to new: WeeklyPlan, cause: PlanChangeCause = .family) -> [LearningEvent.Kind] {
        LearningEvent.changes(from: old, to: new, childID: childID, cause: cause).map(\.kind)
    }

    private func firstIndex(_ plan: WeeklyPlan, day: String = "Mon") -> Int {
        plan.activities.firstIndex { plan.day(for: $0.date) == day }!
    }

    func testANewWeekIsLoggedAsPlannedByTheRules() {
        let week = makeWeek()
        let lastWeek = WeeklyPlan.firstWeek(for: PlanFixtures.levelC, now: PlanFixtures.date(2026, 12, 9))
        let events = LearningEvent.changes(from: lastWeek, to: week, childID: childID, cause: .planner)
        expect(events.count == week.activities.count, "One event per new task")
        expect(events.allSatisfy { $0.kind == .planned && $0.source == .rules }, "Planner tasks are planned by the rules")
        expect(!events.contains { $0.kind == .removed || $0.kind == .withdrawn }, "Last week's tasks are not removed")
        expect(events.first?.scheduledDate == "2026-12-14", "Days are local calendar days")
    }

    func testCompletingAndUndoing() {
        let week = makeWeek()
        var done = week
        done.activities[firstIndex(done)].setCompleted(true)
        expect(kinds(from: week, to: done) == [.completed], "Ticking a task logs a completion")
        expect(kinds(from: done, to: week) == [.uncompleted], "Unticking logs it too")
    }

    func testFamilyRemovalVersusPlannerWithdrawal() {
        let week = makeWeek()
        var fewer = week
        fewer.activities.remove(at: 0)
        expect(kinds(from: week, to: fewer, cause: .family) == [.removed], "The family removed it")
        expect(kinds(from: week, to: fewer, cause: .planner) == [.withdrawn], "The planner dropped it")
    }

    func testFamilyMovesAndResizes() {
        let week = makeWeek()
        var edited = week
        let index = firstIndex(edited)
        edited.activities[index].date = edited.date(for: "Wed")
        edited.activities[index].minutes = 20
        let events = LearningEvent.changes(from: week, to: edited, childID: childID, cause: .family)
        expect(events.map(\.kind) == [.moved, .minutesEdited], "A move and a new length are both logged")
        expect(events[0].fromDate == "2026-12-14" && events[0].toDate == "2026-12-16", "The move keeps both days")
        expect(events[1].oldMinutes == 45 && events[1].newMinutes == 20, "The edit keeps both lengths")
    }

    func testPlannerResizeIsARePlan() {
        let week = makeWeek()
        var shorter = PlanFixtures.levelC
        shorter.hoursPerDay = 2
        let reconciled = week.reconciled(with: shorter)
        let events = LearningEvent.changes(from: week, to: reconciled, childID: childID, cause: .planner)
        expect(!events.isEmpty && events.allSatisfy { $0.kind == .planned }, "New lengths from a profile edit are re-plans")
        expect(!events.contains { $0.kind == .minutesEdited }, "The family did not edit the minutes")
    }

    func testFeedbackIsLoggedAndClearedWhenUndone() {
        let week = makeWeek()
        var done = week
        let index = firstIndex(done)
        done.activities[index].setCompleted(true)
        var rated = done
        rated.activities[index].timeTaken = .more
        rated.activities[index].difficulty = .hard
        let events = LearningEvent.changes(from: done, to: rated, childID: childID, cause: .family)
        expect(events.map(\.kind) == [.timeReported, .rated], "Both answers are logged")
        expect(events[0].actualEstimate == .more && events[1].rating == .hard, "With their values")

        rated.activities[index].setCompleted(false)
        expect(rated.activities[index].timeTaken == nil && rated.activities[index].difficulty == nil,
               "Undoing a task clears its feedback")
    }

    func testUndoingARemovalIsLoggedAsRestored() {
        let week = makeWeek()
        let log = LearningEventLog(persists: false)
        var fewer = week
        let removed = fewer.activities.remove(at: 0)
        log.record(LearningEvent.changes(from: week, to: fewer, childID: childID, cause: .family), for: childID)
        log.record(LearningEvent.changes(from: fewer, to: week, childID: childID, cause: .family), for: childID)
        let kinds = log.events(for: childID).filter { $0.taskID == removed.id }.map(\.kind)
        expect(kinds == [.removed, .restored], "Undo puts the task back rather than planning a new one")
    }

    func testOlderSavesStillLoad() throws {
        let activityJSON = #"{"id":"6F1C3C1E-0E43-4B3A-9C1A-2D7F2A0B9A11","title":"Fractions","subject":"Mathematics","date":0,"minutes":30,"helpMinutes":10,"repeatRule":"Does not repeat","reminder":false,"smallSteps":"","notes":"","isDone":true}"#
        let activity = try JSONDecoder().decode(WeekActivity.self, from: Data(activityJSON.utf8))
        expect(activity.timeTaken == nil && activity.difficulty == nil, "Tasks saved before feedback have none")

        var child = PlanFixtures.levelC
        child.examDate = nil
        let childData = try JSONEncoder().encode(child)
        let decoded = try JSONDecoder().decode(Child.self, from: childData)
        expect(decoded.examDate == nil && decoded.daysUntilExam == nil, "Children saved before exam dates have none")
    }

    /// The Swift encoding must stay inside MLBackend/schema/learning_event.schema.json.
    func testEventsMatchTheBackendSchema() throws {
        let week = makeWeek()
        let schemaURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("MLBackend/schema/learning_event.schema.json")
        let schema = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: schemaURL)) as? [String: Any])
        let properties = try XCTUnwrap(schema["properties"] as? [String: Any])
        let kindEnum = try XCTUnwrap((properties["kind"] as? [String: Any])?["enum"] as? [String])

        var done = week
        let index = firstIndex(done)
        done.activities[index].setCompleted(true)
        var rated = done
        rated.activities[index].timeTaken = .less
        rated.activities[index].difficulty = .easy
        rated.activities[firstIndex(rated, day: "Tue")].date = rated.date(for: "Wed")
        rated.activities[firstIndex(rated, day: "Thu")].minutes = 10
        rated.activities.removeLast()
        let events = LearningEvent.changes(from: nil, to: week, childID: childID, cause: .planner)
            + LearningEvent.changes(from: week, to: done, childID: childID, cause: .family)
            + LearningEvent.changes(from: done, to: rated, childID: childID, cause: .family)

        let rfc3339 = try Regex(#"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(Z|[+-]\d{2}:\d{2})$"#)
        for event in events {
            let data = try LearningEventLog.encoder.encode(event)
            let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
            for key in object.keys { expect(properties[key] != nil, "\(key) is in the schema") }
            for key in schema["required"] as? [String] ?? [] { expect(object[key] != nil, "\(key) is always present") }
            expect(kindEnum.contains(event.kind.rawValue), "\(event.kind.rawValue) is a schema kind")
            let time = try XCTUnwrap(object["occurredAt"] as? String)
            expect(time.wholeMatch(of: rfc3339) != nil, "\(time) is an RFC 3339 date-time")
        }
        expect(Set(events.map(\.kind)) == [.planned, .completed, .timeReported, .rated, .moved, .minutesEdited, .removed],
               "The sample covers the kinds the family can cause")
    }
}

/// "How did it go?" right after ticking.
@MainActor
final class FeedbackPromptTests: XCTestCase {
    func testOnlyFinishedTasksWithoutBothAnswersAreAsked() {
        var task = WeekActivity(title: "Tall Trees", subject: "English", date: PlanFixtures.wednesday)
        expect(!task.needsFeedback, "A task still to do is not asked about")
        task.setCompleted(true)
        expect(task.needsFeedback, "A task just ticked is asked about")
        task.timeTaken = .aboutRight
        expect(task.needsFeedback, "One answer still leaves the other to ask")
        task.difficulty = .hard
        expect(!task.needsFeedback, "Both answered: not asked again")
        task.setCompleted(false)
        task.setCompleted(true)
        expect(task.needsFeedback, "Undoing clears the answers, so ticking again asks again")
    }

    func testAskingIsOnByDefaultAndRemembered() throws {
        let name = "FeedbackPromptTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let preferences = AppPreferences(defaults: defaults)
        expect(preferences.askAfterTicking, "On by default")
        preferences.askAfterTicking = false
        expect(!AppPreferences(defaults: defaults).askAfterTicking, "Turning it off is remembered")
    }
}
