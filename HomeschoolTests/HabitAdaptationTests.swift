import Foundation
import XCTest
@testable import Homeschool

/// How the app adapts to a child's habits, on simulated families who use it every day: the planner changes the
/// plan, and the parent is told what is happening with a suggestion (`LearningInsights`).
@MainActor
final class HabitAdaptationTests: XCTestCase {
    private func day(_ offset: Int) -> Date { Simulation.start.adding(days: offset).addingTimeInterval(9 * 3600) }

    private func insights(_ run: Simulation.Run, child: Child, on offset: Int) -> [LearningInsight] {
        LearningInsights.make(child: child, profile: LearnerProfile(events: run.events.filter { $0.occurredAt < day(offset) },
                                                                    now: day(offset)),
                              adaptive: true, today: day(offset))
    }

    // MARK: - A subject skipped every day

    func testParentIsToldWhenEnglishIsSkippedEveryDay() throws {
        var child = PlanFixtures.levelC
        child.id = UUID()
        let run = Simulation.run(child: child, archetype: .steady, weeks: 4, seed: 3, subjectChance: ["English": 0])

        // The first week: Mon, Tue, Thu (three English days skipped) → told by Friday morning at the latest.
        let firstAlert = (1...7).first { offset in insights(run, child: child, on: offset).contains { $0.kind == .skippedSubject } }
        let told = try XCTUnwrap(firstAlert, "The parent is told within the first week")
        expect(told <= 4, "Told by the morning after the third skipped English day (day \(told))")
        let alert = try XCTUnwrap(insights(run, child: child, on: 28).first { $0.kind == .skippedSubject })
        XCTAssertEqual(alert.subject, "English")
        expect(alert.message.contains("Maya") && alert.message.contains("English"), "The message names the child and subject")
        expect(alert.message.contains("sit together"), "It suggests what the parent can do")
        expect(!insights(run, child: child, on: 28).contains { $0.kind == .skippedSubject && $0.subject != "English" },
               "No other subject is flagged")

        // The planner adapts: English is still planned every week, but kept short, unlike subjects that get done.
        let profile = LearnerProfile(events: run.events, now: run.lastDay)
        expect(profile.completionProbability(subject: "English") < 0.2, "English is learned as rarely finished")
        let lastWeek = run.finalWeekAsPlanned
        let english = lastWeek.activities.filter { $0.subject == "English" && $0.isPlannedByModel == true }
        let maths = lastWeek.activities.filter { $0.subject == "Mathematics" && $0.isPlannedByModel == true && !$0.isRevision }
        expect(!english.isEmpty, "English stays in the week")
        expect(english.allSatisfy { $0.minutes <= PlanningConfig.shortTaskMinutes }, "English tasks are kept short")
        let mean = { (tasks: [WeekActivity]) in Double(tasks.reduce(0) { $0 + $1.minutes }) / Double(max(1, tasks.count)) }
        print("Skipped English: English tasks \(mean(english)) min, Mathematics \(mean(maths)) min, told on day \(told)")
        expect(mean(english) < mean(maths), "English tasks are shorter than Mathematics tasks")
    }

    // MARK: - No false alarms

    func testChildrenWhoDoTheirWorkGetNoAlerts() {
        var alerts: [String] = []
        for index in 0..<20 {
            let child = Simulation.child(variant: index)
            let run = Simulation.run(child: child, archetype: .steady, weeks: 4, seed: UInt64(index * 13 + 5))
            for offset in stride(from: 7, through: 28, by: 7) {
                alerts += insights(run, child: child, on: offset).map { "#\(index) day \(offset): \($0.title)" }
            }
        }
        XCTAssertEqual(alerts, [], "A child who finishes 90 % of tasks gives the parent nothing to worry about")
    }

    // MARK: - Other habits

    func testParentIsToldAboutASkippedWeekday() throws {
        var child = PlanFixtures.levelC
        child.id = UUID()
        let run = Simulation.run(child: child, archetype: .skipsFridays, weeks: 4, seed: 9)
        let alert = try XCTUnwrap(insights(run, child: child, on: 28).first { $0.kind == .skippedWeekday })
        XCTAssertEqual(alert.day, "Fri")
        expect(alert.message.contains("learning days"), "It suggests changing the learning days")
        // The planner already adapts: Fridays are lighter than Mondays.
        let week = run.finalWeekAsPlanned
        expect(week.minutes(on: "Fri") < week.minutes(on: "Mon"), "Fridays are planned lighter")
    }

    func testParentIsToldWhenAChildSlowsDown() throws {
        var child = PlanFixtures.levelC
        child.id = UUID()
        let run = Simulation.run(child: child, archetype: .steady, weeks: 4, seed: 4, fadeFromDay: 21)
        expect(!insights(run, child: child, on: 21).contains { $0.kind == .slowingDown }, "Nothing before the change")
        let alert = try XCTUnwrap(insights(run, child: child, on: 28).first { $0.kind == .slowingDown })
        expect(alert.message.contains("lighter"), "It suggests a few lighter days")
        let before = LearnerProfile(events: run.events.filter { $0.occurredAt < day(21) }, now: day(21))
        let after = LearnerProfile(events: run.events, now: run.lastDay)
        expect(after.recentCompletion < before.recentCompletion - 0.3, "The planner sees the drop too")
    }

    func testParentIsToldWhenASubjectFeelsHard() throws {
        var child = PlanFixtures.levelC
        child.id = UUID()
        let run = Simulation.run(child: child, archetype: .steady, weeks: 3, seed: 8, hardSubjects: ["Science"])
        let alert = try XCTUnwrap(insights(run, child: child, on: 21).first { $0.kind == .hardSubject })
        XCTAssertEqual(alert.subject, "Science")
        let profile = LearnerProfile(events: run.events, now: run.lastDay)
        expect(profile.hardShare(subject: "Science") > 0.5, "Science is learned as hard")
        expect(profile.hardTopicIDs.count >= 3, "Its topics will come back sooner for revision")
    }

    func testMessagesOnlyPromiseWhatSmartPlanningDoes() throws {
        var child = PlanFixtures.levelC
        child.id = UUID()
        let run = Simulation.run(child: child, archetype: .steady, weeks: 2, seed: 3, subjectChance: ["English": 0])
        let profile = LearnerProfile(events: run.events, now: run.lastDay)
        let off = try XCTUnwrap(LearningInsights.make(child: child, profile: profile, adaptive: false, today: run.lastDay)
            .first { $0.kind == .skippedSubject })
        expect(!off.message.contains("The plan keeps"), "Without Smart planning the message does not promise shorter tasks")
    }
}

private extension Date {
    func adding(days: Int) -> Date { Calendar.current.date(byAdding: .day, value: days, to: self)! }
}
