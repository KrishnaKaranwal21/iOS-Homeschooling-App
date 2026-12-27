import Foundation
import XCTest
@testable import Homeschool

/// Shorthand used across the logic tests: a boolean check with a plain-English message that names the rule
/// being protected, reported against the calling line rather than this file.
func expect(_ condition: Bool, _ message: String, file: StaticString = #filePath, line: UInt = #line) {
    XCTAssertTrue(condition, message, file: file, line: line)
}

/// The average, 0 for an empty list.
func mean(_ values: [Double]) -> Double { values.reduce(0, +) / Double(max(1, values.count)) }

extension Date {
    /// The same time of day some days later, or earlier for a negative number.
    func adding(days: Int) -> Date { Calendar.current.adding(days: days, to: self) }
}

/// Fixed children, dates and plans shared by the planner tests. Every scenario is deterministic: fixed dates,
/// fixed profiles, and the bundled syllabus.
@MainActor
enum PlanFixtures {
    static func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: year, month: month, day: day))!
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

    static func completedTopics(in weeks: [WeeklyPlan]) -> Set<String> {
        Set(weeks.flatMap(\.activities).filter(\.isDone).compactMap(\.syllabusTopicID))
    }

    /// What the log says about one task: planned at the start of `day` and, unless it stays undone, finished some hours
    /// later.
    static func taskEvents(child: UUID, day: Date, subject: String = "Mathematics", topicID: String? = nil,
                           minutes: Int = 30, type: TaskType = .new, doneAfterHours hours: Double? = nil) -> [LearningEvent] {
        let task = UUID()
        func event(_ kind: LearningEvent.Kind, at time: Date) -> LearningEvent {
            LearningEvent(childID: child, kind: kind, occurredAt: time, taskID: task, subject: subject, topicID: topicID,
                          scheduledDate: day.dayKey(), plannedMinutes: minutes, helpMinutes: 0, taskType: type)
        }
        guard let hours else { return [event(.planned, at: day)] }
        return [event(.planned, at: day), event(.completed, at: day.addingTimeInterval(hours * 3600))]
    }

    /// A readable, ID-free description of a plan. Two plans with the same fingerprint schedule the same tasks.
    static func fingerprint(_ plan: WeeklyPlan) -> String {
        let header = "start=\(plan.weekStart.dayKey()) days=\(plan.days.joined(separator: ",")) hours=\(plan.hoursPerDay)"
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
        let completed = completedTopics(in: [edited])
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
