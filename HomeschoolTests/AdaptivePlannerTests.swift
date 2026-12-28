import Foundation
import XCTest
@testable import Homeschool

/// The learner profile and the adaptive planner, checked on simulated children.
@MainActor
final class AdaptivePlannerTests: XCTestCase {
    // MARK: - Cold start and profile

    func testColdStartKeepsTheRuleBasedPlan() {
        let child = PlanFixtures.levelC
        let engine = AdaptivePlanEngine(profile: LearnerProfile(events: []), today: PlanFixtures.wednesday)
        let adaptive = WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday, engine: engine)
        let rules = WeeklyPlan.firstWeek(for: child, now: PlanFixtures.wednesday)
        expect(PlanFixtures.fingerprint(adaptive) == PlanFixtures.fingerprint(rules), "No history: same plan as the rules")
    }

    func testProfileLearnsFromTheLog() {
        let run = Simulation.run(child: PlanFixtures.levelC, archetype: .slow, weeks: 3, seed: 7)
        let profile = LearnerProfile(events: run.events, now: run.lastDay)
        expect(profile.hasEnoughHistory, "Three weeks of activity is enough history")
        expect(profile.pace(subject: "Mathematics") > 1.1, "Tasks that took longer raise the pace")
        expect(profile.overallCompletion < 0.7, "Undone tasks lower the completion rate")
        expect(profile.capacity(on: "Mon", hoursPerDay: 4) < 200, "The usual Monday is shorter than the four hours set")
        expect(profile.preferredHour == 10, "Tasks were finished at 10 o'clock")
    }

    func testMissedTasksMoveForward() throws {
        let child = PlanFixtures.levelC
        let run = Simulation.run(child: child, archetype: .steady, weeks: 3, seed: 11)
        let monday = Simulation.start.adding(days: 21)
        let profile = LearnerProfile(events: run.events, now: monday)
        // Plan week 4 on Monday, then let Monday pass with nothing done and re-plan on Tuesday.
        var week = WeeklyPlan.firstWeek(for: child, now: monday, completedTopicIDs: run.completedTopics,
                                        engine: AdaptivePlanEngine(profile: profile, today: monday))
        let mondayTasks = week.activities(on: "Mon")
        let tuesday = monday.adding(days: 1)
        week = week.reconciled(with: child, completedTopicIDs: run.completedTopics,
                               engine: AdaptivePlanEngine(profile: profile, today: tuesday))
        let maths = try XCTUnwrap(mondayTasks.first { $0.subject == "Mathematics" })
        let moved = try XCTUnwrap(week.activities.first { $0.id == maths.id }, "The missed task is kept")
        expect(week.day(for: moved.date) != "Mon", "It moved to a coming day")
        expect(moved.syllabusTopicID == maths.syllabusTopicID, "With the same topic")
        let laterMaths = week.activities.filter { $0.subject == "Mathematics" && $0.id != maths.id && !$0.isRevision }
        expect(laterMaths.allSatisfy { $0.date >= moved.date }, "The next topics come after it")
    }

    // MARK: - Simulated children

    /// 4 kinds of children × 50 profiles × 5 weeks = 1,000 weeks, re-planned every morning as the app does.
    func testSimulatedChildren() {
        var weeks = 0
        var issues: [String] = []
        var unstable = 0
        var finalLoad: [Simulation.Archetype: [Double]] = [:]
        var fridayRatio: [Double] = []
        var revisionShare: [Simulation.Archetype: [Double]] = [:]
        for archetype in Simulation.Archetype.allCases {
            for index in 0..<50 {
                let child = Simulation.child(variant: index)
                let run = Simulation.run(child: child, archetype: archetype, weeks: 5, seed: UInt64(index * 31 + 7))
                weeks += run.finishedWeeks.count
                issues += run.draftIssues.map { "\(archetype) #\(index): \($0)" }
                unstable += run.unstableReplans
                let monday = run.finalWeekAsPlanned
                let days = monday.days.filter { child.learningDays.contains($0) }
                let average = Double(days.reduce(0) { $0 + monday.minutes(on: $1) }) / Double(max(1, days.count))
                finalLoad[archetype, default: []].append(average / Double(child.hoursPerDay * 60))
                let all = run.finishedWeeks.flatMap(\.activities)
                revisionShare[archetype, default: []].append(Double(all.filter(\.isRevision).count) / Double(max(1, all.count)))
                if archetype == .skipsFridays, days.contains("Fri"), days.contains("Mon") {
                    fridayRatio.append(Double(monday.minutes(on: "Fri")) / Double(max(1, monday.minutes(on: "Mon"))))
                }
            }
        }
        XCTAssertEqual(weeks, 1000)
        XCTAssertEqual(issues, [], "Every adaptive week passes the plan rules")
        XCTAssertEqual(unstable, 0, "Re-planning twice on the same day changes nothing")

        let slow = mean(finalLoad[.slow] ?? []), steady = mean(finalLoad[.steady] ?? [])
        expect(slow < steady * 0.85, "Slow children get lighter days (\(slow) vs \(steady) of their hours)")
        // Fast children finish quicker; the time that frees goes into learning (the top-up), so their days stay full.
        let fast = mean(finalLoad[.fast] ?? [])
        expect(fast >= 0.85, "Fast children's days stay full (\(fast) of their hours)")
        // Without an exam date, revision only fills spare time, and only for children who finish their days.
        // Slow children get revision only for a subject whose topics have all been used (Painting has 9).
        expect(mean(revisionShare[.slow] ?? []) < 0.02,
               "Slow children get no spare-time revision (\(mean(revisionShare[.slow] ?? [])) of their tasks)")
        expect(mean(revisionShare[.fast] ?? []) > 0.05,
               "Fast children's spare time gets revision (\(mean(revisionShare[.fast] ?? [])) of their tasks)")
        print("Week 5 Monday load:", finalLoad.mapValues { String(format: "%.2f", mean($0)) },
              "revision share:", revisionShare.mapValues { String(format: "%.2f", mean($0)) })
        expect(!fridayRatio.isEmpty && mean(fridayRatio) < 0.6,
               "Children who skip Fridays get lighter Fridays (\(mean(fridayRatio)) of Monday)")
    }
}
