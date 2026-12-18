import Foundation
import XCTest
@testable import Homeschool

/// Phase 5: spaced revision, the exam-driven revision share and the task bandit.
@MainActor
final class RevisionPlannerTests: XCTestCase {
    // MARK: - Revision schedule

    func testRevisionWeightFollowsTheExamCurve() {
        XCTAssertEqual(RevisionSchedule.weight(daysUntilExam: 60), 0.5, accuracy: 1e-12)
        expect(RevisionSchedule.weight(daysUntilExam: 120) < 0.01, "Four months out there is almost no revision")
        expect(RevisionSchedule.share(daysUntilExam: 10) == PlanningConfig.maxRevisionShare, "Close to the exam it is capped")
        expect(RevisionSchedule.share(daysUntilExam: nil) == 0, "No exam date, no exam revision")
        expect(RevisionSchedule.share(daysUntilExam: -1) == 0, "None once the exam has started")
        let shares = (0...150).map { RevisionSchedule.share(daysUntilExam: $0) }
        expect(zip(shares, shares.dropFirst()).allSatisfy { $0 >= $1 }, "The share only grows as the exam nears")
    }

    func testFinishedTopicsComeBackAfterTwoSevenAndTwentyOneDays() {
        let done = PlanFixtures.date(2027, 1, 4)
        func dueIn(_ completions: Int, hard: Bool = false) -> Int {
            let review = LearnerProfile.TopicReview(subject: "Mathematics", lastDone: done, completions: completions)
            return Calendar.current.dateComponents([.day], from: done,
                                                   to: RevisionSchedule.dueDate(for: review, hard: hard)).day ?? -1
        }
        XCTAssertEqual([1, 2, 3, 6].map { dueIn($0) }, [2, 7, 21, 21])
        XCTAssertEqual([1, 2, 3].map { dueIn($0, hard: true) }, [1, 4, 11], "Topics marked hard come back sooner")
    }

    // MARK: - Planning with an exam

    /// 4 kinds of children × 6 profiles × 14 weeks, exam 16 weeks after the start.
    func testRevisionShareRisesTowardTheExamAndStaysCapped() {
        var issues: [String] = []
        var unstable = 0
        var shareByWeek: [[Double]] = Array(repeating: [], count: 14)
        for archetype in Simulation.Archetype.allCases {
            for index in 0..<6 {
                var child = Simulation.child(variant: index)
                child.examDate = Calendar.current.date(byAdding: .day, value: 112, to: Simulation.start)
                let run = Simulation.run(child: child, archetype: archetype, weeks: 14, seed: UInt64(index * 17 + 3))
                issues += run.draftIssues.map { "\(archetype) #\(index): \($0)" }
                unstable += run.unstableReplans
                for (week, plan) in run.finishedWeeks.enumerated() where week < 14 && !plan.activities.isEmpty {
                    shareByWeek[week].append(Double(plan.activities.filter(\.isRevision).count) / Double(plan.activities.count))
                }
            }
        }
        XCTAssertEqual(issues, [], "Every adaptive week passes the plan rules")
        XCTAssertEqual(unstable, 0, "Re-planning twice on the same day changes nothing")

        let all = shareByWeek.flatMap { $0 }
        expect(all.allSatisfy { $0 <= PlanningConfig.maxRevisionShare + 1e-9 }, "No week is more than 70 % revision")
        func mean(_ values: [Double]) -> Double { values.reduce(0, +) / Double(max(1, values.count)) }
        let means = shareByWeek.map(mean)
        print("Revision share by week:", means.map { String(format: "%.2f", $0) }.joined(separator: " "))
        expect(means[2] < 0.2, "Three months before the exam there is little revision (\(means[2]))")
        expect(means[13] > 0.5, "In the last weeks most tasks are revision (\(means[13]))")
        for week in 3..<14 {
            expect(means[week] >= means[week - 1] - 0.05, "The share rises smoothly (week \(week + 1): \(means[week]))")
        }
    }

    // MARK: - Validator

    func testValidatorAllowsRevisionOfFinishedTopicsOnly() throws {
        let child = PlanFixtures.levelC
        // The first topic is finished, so the week starts at the second; Thursday goes back to revise the first.
        let finished = try XCTUnwrap(NIOSSyllabus.subject(named: "Mathematics", level: child.level)?.planningTopics.first)
        var plan = WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday, completedTopicIDs: [finished.id])
        let maths = try XCTUnwrap(plan.activities.firstIndex { $0.subject == "Mathematics" && plan.day(for: $0.date) == "Thu" })
        plan.activities[maths].title = finished.title
        plan.activities[maths].syllabusTopicID = finished.id
        plan.activities[maths].taskType = .revision
        let completed: Set<String> = [finished.id]
        let rules = Set(PlanValidator().issues(in: plan, for: child, completedTopicIDs: completed).map(\.rule))
        expect(!rules.contains(.repeatedTopic), "Revision of a finished topic is not a repeat")
        expect(!rules.contains(.outOfSyllabusOrder), "Revision may go back in the syllabus")
        let unfinished = Set(PlanValidator().issues(in: plan, for: child, completedTopicIDs: []).map(\.rule))
        expect(unfinished.contains(.revisionOfUnfinishedTopic), "Only finished topics are revised")
    }

    func testValidatorCapsTheRevisionShare() {
        let child = PlanFixtures.levelC
        var plan = WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday)
        let topics = NIOSSyllabus.subject(named: "Mathematics", level: child.level)?.planningTopics ?? []
        for (offset, index) in plan.activities.indices.enumerated() {
            plan.activities[index].subject = "Mathematics"
            plan.activities[index].syllabusTopicID = topics[offset].id
            plan.activities[index].taskType = .revision
        }
        let rules = Set(PlanValidator().issues(in: plan, for: child, completedTopicIDs: Set(topics.map(\.id))).map(\.rule))
        expect(rules.contains(.tooMuchRevision), "A week of nothing but revision is caught")
    }

    // MARK: - Bandit

    func testBanditShortensOnlyWhenShorterTasksWorkBetter() {
        let shortWins = profile(finished: 15, undone: 30)
        let longWins = profile(finished: 30, undone: 15)
        let keys = (0..<40).map { "Mon|Subject \($0)" }
        let shortened = keys.filter { TaskBandit(profile: shortWins, seed: "2027-02-01").shorter(than: 30, type: .new, key: $0) != nil }
        let kept = keys.filter { TaskBandit(profile: longWins, seed: "2027-02-01").shorter(than: 30, type: .new, key: $0) == nil }
        expect(shortened.count >= 36, "Clearly better short tasks win almost always (\(shortened.count) of 40)")
        expect(kept.count >= 38, "Short tasks that go undone are hardly tried (\(kept.count) of 40 kept)")
        expect(TaskBandit(profile: shortWins, seed: "s").shorter(than: 15, type: .new, key: "k") == nil,
               "Nothing is shorter than 15 minutes")
        let first = TaskBandit(profile: shortWins, seed: "2027-02-01").sample(TaskArm(type: .new, minutes: 30), key: "Mon")
        let again = TaskBandit(profile: shortWins, seed: "2027-02-01").sample(TaskArm(type: .new, minutes: 30), key: "Mon")
        expect(first == again, "The same seed gives the same draw, so re-planning is stable")
    }

    func testProfileRecordsArmsAndTopicReviews() {
        let child = UUID()
        let topic = "nios:test-topic"
        var events: [LearningEvent] = []
        let start = PlanFixtures.date(2027, 1, 4)
        for (offset, type) in [(0, TaskType.new), (3, .revision)] {
            let day = Calendar.current.date(byAdding: .day, value: offset, to: start)!
            let task = UUID()
            events.append(LearningEvent(childID: child, kind: .planned, occurredAt: day, taskID: task, subject: "Mathematics",
                                        topicID: topic, scheduledDate: LearningEvent.day(day), plannedMinutes: 30,
                                        helpMinutes: 0, taskType: type))
            events.append(LearningEvent(childID: child, kind: .completed, occurredAt: day.addingTimeInterval(3600),
                                        taskID: task, subject: "Mathematics", topicID: topic,
                                        scheduledDate: LearningEvent.day(day), plannedMinutes: 30))
        }
        let profile = LearnerProfile(events: events, now: Calendar.current.date(byAdding: .day, value: 5, to: start)!)
        XCTAssertEqual(profile.topicReviews[topic]?.completions, 2)
        XCTAssertEqual(profile.topicReviews[topic]?.lastDone, Calendar.current.date(byAdding: .day, value: 3, to: start))
        expect((profile.arms[TaskArm(type: .revision, minutes: 30)]?.reward ?? 0) > 0, "The revision arm learned from it")
    }

    func testRevisionTasksAreLoggedWithTheirType() throws {
        let child = PlanFixtures.levelC
        var plan = WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday)
        plan.activities[0].taskType = .revision
        let events = LearningEvent.changes(from: nil, to: plan, childID: child.id, cause: .planner)
        let event = try XCTUnwrap(events.first { $0.taskID == plan.activities[0].id })
        XCTAssertEqual(event.taskType, .revision)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: LearningEventLog.encoder.encode(event)) as? [String: Any])
        XCTAssertEqual(object["taskType"] as? String, "revision")
    }

    // MARK: - Helpers

    /// A profile whose finished tasks were all `finished` minutes long and whose undone ones were `undone` long.
    private func profile(finished: Int, undone: Int) -> LearnerProfile {
        let child = UUID()
        let start = PlanFixtures.date(2027, 1, 4)
        var events: [LearningEvent] = []
        for offset in 0..<20 {
            let day = Calendar.current.date(byAdding: .day, value: offset, to: start)!
            for (minutes, done) in [(finished, true), (undone, false)] {
                let task = UUID()
                events.append(LearningEvent(childID: child, kind: .planned, occurredAt: day, taskID: task,
                                            subject: "Mathematics", scheduledDate: LearningEvent.day(day),
                                            plannedMinutes: minutes, helpMinutes: 0, taskType: .new))
                if done {
                    events.append(LearningEvent(childID: child, kind: .completed, occurredAt: day.addingTimeInterval(3600),
                                                taskID: task, subject: "Mathematics",
                                                scheduledDate: LearningEvent.day(day), plannedMinutes: minutes))
                }
            }
        }
        return LearnerProfile(events: events, now: Calendar.current.date(byAdding: .day, value: 21, to: start)!)
    }
}

