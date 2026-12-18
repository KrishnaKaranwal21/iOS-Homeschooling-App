import Foundation
import XCTest
@testable import Homeschool

/// Phase 2: the learner profile and the adaptive planner, checked on simulated children.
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
        var taskLength: [Simulation.Archetype: [Double]] = [:]
        var fridayRatio: [Double] = []
        var revisionShare: [Simulation.Archetype: [Double]] = [:]
        for archetype in Simulation.Archetype.allCases {
            for index in 0..<50 {
                let child = Simulation.child(variant: index)
                let run = Simulation.run(child: child, archetype: archetype, weeks: 5, seed: UInt64(index * 31 + 7))
                weeks += run.weeks
                issues += run.draftIssues.map { "\(archetype) #\(index): \($0)" }
                unstable += run.unstableReplans
                let monday = run.finalWeekAsPlanned
                let days = monday.days.filter { child.learningDays.contains($0) }
                let average = Double(days.reduce(0) { $0 + monday.minutes(on: $1) }) / Double(max(1, days.count))
                finalLoad[archetype, default: []].append(average / Double(child.hoursPerDay * 60))
                taskLength[archetype, default: []] += monday.activities.filter { $0.isPlannedByModel == true }
                    .map { Double($0.minutes) / Double(child.hoursPerDay * 60) }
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

        func mean(_ values: [Double]) -> Double { values.reduce(0, +) / Double(max(1, values.count)) }
        let slow = mean(finalLoad[.slow] ?? []), steady = mean(finalLoad[.steady] ?? [])
        expect(slow < steady * 0.85, "Slow children get lighter days (\(slow) vs \(steady) of their hours)")
        // Fast children finish quicker, so each task is planned shorter (the realistic time for them).
        let fastTask = mean(taskLength[.fast] ?? []), steadyTask = mean(taskLength[.steady] ?? [])
        expect(fastTask < steadyTask * 0.9, "Fast children get shorter tasks (\(fastTask) vs \(steadyTask) of their hours)")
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

// MARK: - Simulation

/// A deterministic stand-in for a family using the app: every morning the week is re-planned like
/// `AppState.prepareHomeWeek`, then the child finishes each of the day's tasks with their archetype's chance.
@MainActor
enum Simulation {
    enum Archetype: CaseIterable, Hashable {
        case steady, slow, fast, skipsFridays

        func completionChance(on day: String) -> Double {
            switch self {
            case .steady: 0.9
            case .slow: 0.5
            case .fast: 1.0
            case .skipsFridays: day == "Fri" ? 0.05 : 0.95
            }
        }

        var timeTaken: TimeTaken {
            switch self {
            case .steady, .skipsFridays: .aboutRight
            case .slow: .more
            case .fast: .less
            }
        }
    }

    struct Run {
        var events: [LearningEvent] = []
        var completedTopics: Set<String> = []
        var draftIssues: [String] = []
        var unstableReplans = 0
        var weeks = 0
        var lastDay = Simulation.start
        /// The last week as planned on its Monday morning, before any task was done.
        var finalWeekAsPlanned = WeeklyPlan(weekStart: Simulation.start, days: [], hoursPerDay: 0, activities: [])
        /// Every week as it ended, oldest first.
        var finishedWeeks: [WeeklyPlan] = []
        /// The week before re-planning and the draft the validator rejected, for diagnosing a failure.
        var rejectedDrafts: [(before: WeeklyPlan, draft: WeeklyPlan)] = []
    }

    /// Monday 4 January 2027.
    nonisolated static let start = Calendar.current.date(from: DateComponents(year: 2027, month: 1, day: 4))!

    /// Children with different levels, subjects, hours, help and learning days.
    static func child(variant: Int) -> Child {
        var random = SeededRandom(seed: UInt64(variant) &* 2_654_435_761 &+ 1)
        var child = [PlanFixtures.levelC, PlanFixtures.grade10, PlanFixtures.levelCSourceOnly][variant % 3]
        child.id = UUID()
        child.hoursPerDay = 2 + random.next(below: 4)
        child.supportHours = random.next(below: 4)
        let dayChoices: [Set<String>] = [["Mon", "Tue", "Thu", "Fri"], ["Mon", "Wed", "Fri"],
                                         ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat"], ["Mon", "Tue", "Wed", "Thu", "Fri"]]
        child.learningDays = dayChoices[random.next(below: dayChoices.count)]
        return child
    }

    /// Habits on top of the archetype: per-subject chances of finishing (`subjectChance`, e.g. English 0), a drop to
    /// 30 % of the usual chance from day `fadeFromDay`, and subjects the family rates hard.
    static func run(child: Child, archetype: Archetype, weeks: Int, seed: UInt64,
                    subjectChance: [String: Double] = [:], fadeFromDay: Int? = nil,
                    hardSubjects: Set<String> = []) -> Run {
        var random = SeededRandom(seed: seed)
        let log = LearningEventLog(persists: false)
        var run = Run()
        var plan: WeeklyPlan?
        var archive: [WeeklyPlan] = []
        for offset in 0..<(weeks * 7) {
            let today = start.adding(days: offset).addingTimeInterval(9 * 3600)
            run.lastDay = today
            let completed = Set((archive + (plan.map { [$0] } ?? [])).flatMap(\.activities)
                .filter(\.isDone).compactMap(\.syllabusTopicID))
            let profile = LearnerProfile(events: log.events(for: child.id), now: today)
            let engine = AdaptivePlanEngine(profile: profile, today: today)

            // Morning: the same steps as AppState.prepareHomeWeek with Smart planning on.
            var current = WeeklyPlan.homeWeek(for: child, savedPlan: plan, now: today, completedTopicIDs: completed, engine: engine)
            if let plan, !Calendar.current.isDate(plan.weekStart, inSameDayAs: current.weekStart) {
                archive.append(plan)
                run.finishedWeeks.append(plan)
                run.weeks += 1
            }
            if profile.hasEnoughHistory {
                let draft = draftWeek(current, child: child, completed: completed, engine: engine)
                let issues = PlanValidator().issues(in: draft, for: child, completedTopicIDs: completed)
                if !issues.isEmpty { run.rejectedDrafts.append((current, draft)) }
                run.draftIssues += issues.map { "\(today.formatted(date: .numeric, time: .omitted)) \($0)" }
            }
            current = current.reconciled(with: child, completedTopicIDs: completed, engine: engine)
            if current.reconciled(with: child, completedTopicIDs: completed, engine: engine) != current { run.unstableReplans += 1 }
            log.record(LearningEvent.changes(from: plan, to: current, childID: child.id, cause: .planner, now: today), for: child.id)
            if offset == (weeks - 1) * 7 { run.finalWeekAsPlanned = current }

            // During the day: the child finishes some of today's tasks.
            var after = current
            let day = current.day(for: today)
            for task in current.activities(on: day) where !task.isDone {
                var chance = subjectChance[task.subject] ?? archetype.completionChance(on: day)
                if let fadeFromDay, offset >= fadeFromDay { chance *= 0.3 }
                guard random.nextUnit() < chance,
                      let index = after.activities.firstIndex(where: { $0.id == task.id }) else { continue }
                after.activities[index].setCompleted(true, at: today.addingTimeInterval(3600))
                after.activities[index].timeTaken = archetype.timeTaken
                if hardSubjects.contains(task.subject) { after.activities[index].difficulty = .hard }
            }
            log.record(LearningEvent.changes(from: current, to: after, childID: child.id, cause: .family,
                                             now: today.addingTimeInterval(3600)), for: child.id)
            plan = after
        }
        run.weeks += 1
        if let plan { run.finishedWeeks.append(plan) }
        run.events = log.events(for: child.id)
        run.completedTopics = Set((archive + (plan.map { [$0] } ?? [])).flatMap(\.activities)
            .filter(\.isDone).compactMap(\.syllabusTopicID))
        return run
    }

    /// The adaptive draft for re-planning `plan`, built from the same request `WeeklyPlan.reconciled` makes.
    private static func draftWeek(_ plan: WeeklyPlan, child: Child, completed: Set<String>,
                                  engine: AdaptivePlanEngine) -> WeeklyPlan {
        let kept = plan.activities.filter { !$0.isAutoPlanned }
        let days = WeeklyPlan.dayNames.filter { child.learningDays.contains($0) }
        var week = plan
        week.activities = kept
        let request = PlanRequest(child: child, days: days, week: week, kept: kept,
                                  reusing: plan.activities.filter(\.isAutoPlanned), completedTopicIDs: completed)
        week.activities = kept + engine.draft(for: request)
        return week
    }
}

/// SplitMix64: the same numbers on every run.
struct SeededRandom {
    private var state: UInt64
    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func nextUnit() -> Double { Double(next() >> 11) / Double(1 << 53) }
    mutating func next(below bound: Int) -> Int { Int(next() % UInt64(bound)) }
}

private extension Date {
    func adding(days: Int) -> Date { Calendar.current.date(byAdding: .day, value: days, to: self)! }
}
