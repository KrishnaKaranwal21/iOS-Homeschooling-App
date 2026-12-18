import Foundation
import XCTest
@testable import Homeschool

/// The planner gaps listed after Phase 4: link-less tasks once a subject's topics ran out, rule-based days over the
/// hours or the parent's help time, and task order ignoring the child's usual hour.
@MainActor
final class PlannerGapTests: XCTestCase {
    // MARK: - Topics running out

    func testRulePlannerRevisesOnceASubjectsTopicsRunOut() throws {
        let child = PlanFixtures.grade10
        let painting = try XCTUnwrap(NIOSSyllabus.subject(named: "Painting", level: child.level)?.planningTopics)
        let completed = Set(painting.map(\.id))
        let week = WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday, completedTopicIDs: completed)
        let tasks = week.activities.filter { $0.subject == "Painting" }
        expect(!tasks.isEmpty, "Painting still appears")
        for task in tasks {
            expect(task.isRevision && task.syllabusTopicID.map(completed.contains) == true,
                   "\(task.title) revises a finished Painting topic")
            expect(task.isAutoPlanned, "\(task.title) stays the planner's, so it can be rebuilt")
        }
        XCTAssertEqual(Set(tasks.compactMap(\.syllabusTopicID)).count, tasks.count, "No topic is revised twice in a week")
        let issues = PlanValidator().issues(in: week, for: child, completedTopicIDs: completed)
        XCTAssertEqual(issues, [], "The week passes every rule")
    }

    func testOldLinklessTopicTasksAreRecognisedAsThePlanners() throws {
        let child = PlanFixtures.grade10
        let topic = try XCTUnwrap(NIOSSyllabus.subject(named: "Painting", level: child.level)?.planningTopics.first)
        var task = WeekActivity(title: topic.title, subject: "Painting", date: PlanFixtures.wednesday)
        expect(task.isAutoPlanned, "A topic title saved without its link by an older planner is rebuilt")
        task.isSyllabusGenerated = false
        expect(!task.isAutoPlanned, "The same title saved by the family stays theirs")
    }

    // MARK: - Time limits in the rule planner

    func testRulePlannerKeepsWithinTheHoursWhenLittleTimeIsLeft() {
        let child = PlanFixtures.levelC
        var week = WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday)
        // The family's own task leaves 12 minutes of Monday.
        week.activities.append(WeekActivity(title: "Museum trip", subject: "Social Science", date: week.date(for: "Mon"),
                                            minutes: child.hoursPerDay * 60 - 12, helpMinutes: 0, notes: "With grandpa"))
        let reconciled = week.reconciled(with: child)
        expect(reconciled.minutes(on: "Mon") <= child.hoursPerDay * 60,
               "Monday stays within the hours (\(reconciled.minutes(on: "Mon")) min)")
        let issues = PlanValidator().issues(in: reconciled, for: child).filter { $0.rule == .overDailyTime }
        XCTAssertEqual(issues, [])
    }

    func testRulePlannerKeepsHelpWithinTheSupportHours() {
        var child = PlanFixtures.levelC
        child.supportHours = 0
        let week = WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday)
        expect(week.activities.allSatisfy { $0.helpMinutes == 0 }, "No help is planned when the parent has none")
        child.supportHours = 1
        let oneHour = WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday)
        for day in oneHour.days {
            expect(oneHour.activities(on: day).reduce(0) { $0 + $1.helpMinutes } <= 60, "\(day) needs at most an hour of help")
        }
    }

    // MARK: - Order within a day

    func testHarderWorkComesFirstAndAtTheUsualHour() {
        let profile = Self.profile()
        expect(profile.preferredHour == 11, "Tasks are usually finished at 11")
        let engine = AdaptivePlanEngine(profile: profile, today: PlanFixtures.wednesday, predictor: nil)
        var week = WeeklyPlan.firstWeek(for: PlanFixtures.levelC, now: PlanFixtures.wednesday)
        let date = week.date(for: "Thu")
        func task(_ subject: String, _ minutes: Int, revision: Bool = false) -> WeekActivity {
            var task = WeekActivity(title: subject, subject: subject, date: date, minutes: minutes)
            task.isSyllabusGenerated = true
            if revision { task.taskType = .revision }
            return task
        }
        let tasks = [task("English", 30), task("Science", 30, revision: true), task("Mathematics", 30), task("Social Science", 30)]

        let plain = engine.ordered(tasks, on: "Thu", week: week, kept: []).map(\.subject)
        XCTAssertEqual(plain.first, "Mathematics", "The subject the child finishes least comes first")
        XCTAssertEqual(plain.last, "Science", "Revision comes last")

        // The family starts at 9:00; the child usually finishes tasks at 11, so lighter work comes first.
        week.startTimes["Thu"] = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: date)
        let timed = engine.ordered(tasks, on: "Thu", week: week, kept: []).map(\.subject)
        XCTAssertEqual(timed, ["English", "Social Science", "Mathematics", "Science"],
                       "Mathematics starts at 10:00, as near to 11 as the tasks allow, and revision stays last")
    }

    /// Mathematics usually left undone, English finished at 11 o'clock.
    private static func profile() -> LearnerProfile {
        let child = UUID()
        let start = PlanFixtures.date(2026, 11, 23)
        var events: [LearningEvent] = []
        for offset in 0..<14 {
            let day = Calendar.current.date(byAdding: .day, value: offset, to: start)!
            for (subject, done) in [("Mathematics", false), ("English", true)] {
                let task = UUID()
                events.append(LearningEvent(childID: child, kind: .planned, occurredAt: day, taskID: task, subject: subject,
                                            scheduledDate: LearningEvent.day(day), plannedMinutes: 30, helpMinutes: 0))
                if done {
                    events.append(LearningEvent(childID: child, kind: .completed, occurredAt: day.addingTimeInterval(11 * 3600),
                                                taskID: task, subject: subject, scheduledDate: LearningEvent.day(day),
                                                plannedMinutes: 30))
                }
            }
        }
        return LearnerProfile(events: events, now: PlanFixtures.wednesday)
    }
}
