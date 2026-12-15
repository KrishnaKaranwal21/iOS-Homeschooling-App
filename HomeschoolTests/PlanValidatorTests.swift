import Foundation
import XCTest
@testable import Homeschool

/// The rules any planning engine's week must pass before it reaches the family.
@MainActor
final class PlanValidatorTests: XCTestCase {
    private let child = PlanFixtures.levelC
    private var week: WeeklyPlan { WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday) }

    private func rules(_ plan: WeeklyPlan, for child: Child? = nil, previous: WeeklyPlan? = nil,
                       completed: Set<String> = []) -> Set<PlanValidator.Rule> {
        Set(PlanValidator().issues(in: plan, for: child ?? self.child, previous: previous,
                                   completedTopicIDs: completed).map(\.rule))
    }

    private func index(on day: String, subject: String, in plan: WeeklyPlan) -> Int {
        plan.activities.firstIndex { plan.day(for: $0.date) == day && $0.subject == subject }!
    }

    /// The rule-based planner is the fallback, so it must pass every rule it is responsible for today.
    /// It does not limit parent help yet (`helpMinutes` is a fixed 15 per task); the adaptive engine will.
    func testRuleBasedScenariosPass() {
        var validator = PlanValidator()
        validator.rules.remove(.overSupportTime)
        let edited = PlanFixtures.editedLevelCWeek()
        let completed = PlanFixtures.completedTopics(in: edited)
        let cases: [(String, WeeklyPlan, Child, WeeklyPlan?, Set<String>)] = [
            ("levelC", week, child, nil, []),
            ("grade10", WeeklyPlan.firstWeek(for: PlanFixtures.grade10, now: PlanFixtures.wednesday,
                                             completedTopicIDs: PlanFixtures.mathematicsTopicIDs(for: PlanFixtures.grade10, count: 3)),
             PlanFixtures.grade10, nil, PlanFixtures.mathematicsTopicIDs(for: PlanFixtures.grade10, count: 3)),
            ("sourceOnly", WeeklyPlan.firstWeek(for: PlanFixtures.levelCSourceOnly, now: PlanFixtures.wednesday),
             PlanFixtures.levelCSourceOnly, nil, []),
            ("reconciled", edited.reconciled(with: PlanFixtures.editedLevelC, completedTopicIDs: completed),
             PlanFixtures.editedLevelC, edited, completed)
        ]
        for (name, plan, child, previous, completed) in cases {
            let issues = validator.issues(in: plan, for: child, previous: previous, completedTopicIDs: completed)
            XCTAssertEqual(issues, [], "\(name) breaks no rule")
        }
    }

    func testUnknownTopic() {
        var plan = week
        plan.activities[index(on: "Mon", subject: "Mathematics", in: plan)].syllabusTopicID = "nios:made-up"
        expect(rules(plan).contains(.unknownTopic), "A topic outside the verified syllabus is caught")
    }

    func testOffLearningDay() {
        var plan = week
        plan.activities[index(on: "Mon", subject: "Mathematics", in: plan)].date = plan.date(for: "Wed")
        expect(rules(plan).contains(.offLearningDay), "Planner tasks stay on learning days")
    }

    func testOverDailyTime() {
        var plan = week
        plan.activities[index(on: "Tue", subject: "Science", in: plan)].minutes = 120
        expect(rules(plan).contains(.overDailyTime), "A day longer than the child's hours is caught")
    }

    func testOverSupportTime() {
        var limited = child
        limited.supportHours = 0
        expect(rules(week, for: limited).contains(.overSupportTime), "Help minutes must fit the parent's time")
        expect(!rules(week).contains(.overSupportTime), "Five 15-minute helps fit two support hours")
    }

    func testSubjectMissing() {
        var plan = week
        plan.activities.removeAll { $0.subject == "Science" }
        expect(rules(plan).contains(.subjectMissing), "Every chosen subject appears in the week")
    }

    func testOutOfSyllabusOrder() {
        var plan = week
        let monday = index(on: "Mon", subject: "Mathematics", in: plan)
        let friday = index(on: "Fri", subject: "Mathematics", in: plan)
        let early = plan.activities[monday].syllabusTopicID
        plan.activities[monday].syllabusTopicID = plan.activities[friday].syllabusTopicID
        plan.activities[friday].syllabusTopicID = early
        expect(rules(plan).contains(.outOfSyllabusOrder), "Later topics do not come before earlier ones")
    }

    func testRepeatedTopic() {
        var plan = week
        let monday = index(on: "Mon", subject: "Mathematics", in: plan)
        plan.activities[index(on: "Tue", subject: "Mathematics", in: plan)].syllabusTopicID = plan.activities[monday].syllabusTopicID
        expect(rules(plan).contains(.repeatedTopic), "A topic is not planned twice")

        let completed: Set<String> = [week.activities[index(on: "Mon", subject: "Science", in: week)].syllabusTopicID!]
        expect(rules(week, completed: completed).contains(.repeatedTopic), "A completed topic is not planned again")
    }

    func testFamilyTaskChanged() {
        let previous = PlanFixtures.editedLevelCWeek()
        var plan = previous
        plan.activities.removeAll { $0.title == "Library visit" }
        expect(rules(plan, previous: previous).contains(.familyTaskChanged), "Family tasks are never dropped")
        expect(!rules(previous, previous: previous).contains(.familyTaskChanged), "An untouched week passes")
    }
}
