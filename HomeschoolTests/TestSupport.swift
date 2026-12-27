import Foundation
import XCTest
@testable import Homeschool

/// Shorthand used across the logic tests: a boolean check with a plain-English message that names the rule
/// being protected, reported against the calling line rather than this file.
func expect(_ condition: Bool, _ message: String, file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertTrue(condition, message, file: file, line: line)
}

/// Fixed children, dates and plans shared by the planner tests. Every scenario is deterministic: fixed dates,
/// fixed profiles, and the bundled syllabus.
@MainActor
enum PlanFixtures {
    static let calendar = Calendar.current

    static func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    /// A Wednesday, so the week runs Monday 14 to Sunday 20 December 2026.
    static let wednesday = date(2026, 12, 16)
    static let nextWednesday = date(2026, 12, 23)

    /// Level C, four learning days, four hours, five subjects with verified outlines.
    static let levelC = Child(name: "Maya", curriculum: "NIOS", level: "Level C",
                              birthDate: Date(timeIntervalSince1970: 1_368_576_000),
                              interests: ["Coding", "Art"], learningDays: ["Mon", "Tue", "Thu", "Fri"],
                              hoursPerDay: 4, supportHours: 2,
                              selectedSubjects: ["core|Mathematics", "core|Science", "core|Social Science",
                                                 "lang|English", "skill|Computer Skills"])

    /// Grade 10, six learning days, three hours, five subjects including a short one (Painting, 9 topics).
    static var grade10: Child {
        var child = Child.empty
        child.name = "Riya"
        child.level = "Grade 10"
        child.levelChosenManually = true
        child.learningDays = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
        child.hoursPerDay = 3
        child.supportHours = 1
        child.selectedSubjects = ["langA|English", "gB|Mathematics", "gB|Science & Technology",
                                  "gB|Social Science", "gB|Painting"]
        return child
    }

    /// Level C with source-only choices (no verified topics), so the planner must use generic titles.
    static var levelCSourceOnly: Child {
        var child = levelC
        child.name = "Kabir"
        child.learningDays = ["Mon", "Wed", "Fri"]
        child.hoursPerDay = 2
        child.selectedSubjects = ["core|Mathematics", "core|Science", "core|Social Science",
                                  "lang|Urdu", "skill|Yoga & Health"]
        return child
    }

    static func mathematicsTopicIDs(for child: Child, count: Int) -> Set<String> {
        let topics = NIOSSyllabus.subject(named: "Mathematics", level: child.level)?.planningTopics ?? []
        return Set(topics.prefix(count).map(\.id))
    }

    /// Plan A with family activity: Monday's first task done, Tuesday's first task customised, one hand-made
    /// task on Thursday.
    static func editedLevelCWeek() -> WeeklyPlan {
        var plan = WeeklyPlan.firstWeek(for: levelC, now: wednesday)
        let monday = plan.activities(on: "Mon")[0].id
        plan.activities[plan.activities.firstIndex { $0.id == monday }!].setCompleted(true)
        let tuesday = plan.activities(on: "Tue")[0].id
        plan.activities[plan.activities.firstIndex { $0.id == tuesday }!].notes = "Use the blue workbook"
        plan.add(WeekActivity(title: "Library visit", subject: "English", date: plan.date(for: "Thu"),
                              minutes: 30, helpMinutes: 0))
        return plan
    }

    /// The Level C child after a profile edit: Tuesday swapped for Wednesday, three hours, Computer Skills dropped.
    static var editedLevelC: Child {
        var child = levelC
        child.learningDays = ["Mon", "Wed", "Thu", "Fri"]
        child.hoursPerDay = 3
        child.selectedSubjects.remove("skill|Computer Skills")
        return child
    }

    static func completedTopics(in plan: WeeklyPlan) -> Set<String> {
        Set(plan.activities.filter(\.isDone).compactMap(\.syllabusTopicID))
    }

    /// A readable, ID-free description of a plan. Two plans with the same fingerprint schedule the same tasks.
    static func fingerprint(_ plan: WeeklyPlan) -> String {
        // Local calendar day, not ISO-8601 (which prints UTC and shifts a local midnight to the previous day).
        let parts = calendar.dateComponents([.year, .month, .day], from: plan.weekStart)
        let start = String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
        let header = "start=\(start) days=\(plan.days.joined(separator: ",")) hours=\(plan.hoursPerDay)"
        let rows = plan.activities
            .sorted { ($0.date, $0.subject, $0.title) < ($1.date, $1.subject, $1.title) }
            .map { activity in
                [plan.day(for: activity.date), activity.subject, "\(activity.minutes)", "\(activity.helpMinutes)",
                 activity.title, activity.syllabusTopicID ?? "-", activity.isDone ? "done" : "open",
                 activity.isAutoPlanned ? "auto" : "kept"].joined(separator: " | ")
            }
        return ([header] + rows).joined(separator: "\n")
    }

    /// The planner scenarios locked by `PlannerGolden`. Names are stable keys.
    static func scenarios() -> [(name: String, plan: WeeklyPlan)] {
        let edited = editedLevelCWeek()
        let completed = completedTopics(in: edited)
        return [
            ("levelC.firstWeek", WeeklyPlan.firstWeek(for: levelC, now: wednesday)),
            ("grade10.firstWeek.mathsStarted",
             WeeklyPlan.firstWeek(for: grade10, now: wednesday,
                                  completedTopicIDs: mathematicsTopicIDs(for: grade10, count: 3))),
            ("levelC.sourceOnly.firstWeek", WeeklyPlan.firstWeek(for: levelCSourceOnly, now: wednesday)),
            ("levelC.reconciled.afterProfileEdit",
             edited.reconciled(with: editedLevelC, completedTopicIDs: completed)),
            ("levelC.homeWeek.nextWeek",
             WeeklyPlan.homeWeek(for: levelC, savedPlan: edited, now: nextWednesday, completedTopicIDs: completed))
        ]
    }
}
