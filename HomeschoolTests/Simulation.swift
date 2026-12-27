import Foundation
@testable import Homeschool

/// A made-up family that uses the app every day. Every morning the week is planned again, the way
/// `AppState.prepareHomeWeek` does it. During the day the child finishes some of the tasks: the seed decides which, so a
/// run can be repeated.
@MainActor
enum Simulation {
    /// Monday 4 January 2027.
    nonisolated static let start = Calendar.current.date(from: DateComponents(year: 2027, month: 1, day: 4))!

    /// The kinds of children: how likely they are to finish a task, and how long it takes them.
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

    /// What happened in the simulated weeks.
    @MainActor struct Run {
        var events: [LearningEvent] = []
        var lastDay = Simulation.start
        /// Every week as it ended, oldest first.
        var finishedWeeks: [WeeklyPlan] = []
        /// The last week as planned on its Monday morning, before any task was done.
        var finalWeekAsPlanned = WeeklyPlan(weekStart: Simulation.start, days: [], hoursPerDay: 0, activities: [])
        /// Rules that the adaptive planner broke in its drafts.
        var draftIssues: [String] = []
        /// How often planning the same day twice gave two different weeks.
        var unstableReplans = 0

        var completedTopics: Set<String> { PlanFixtures.completedTopics(in: finishedWeeks) }
    }

    /// Children with different levels, subjects, hours, help and learning days.
    static func child(variant: Int) -> Child {
        var random = SplitMix64(seed: UInt64(variant) &* 2_654_435_761 &+ 1)
        var child = [PlanFixtures.levelC, PlanFixtures.grade10, PlanFixtures.levelCSourceOnly][variant % 3]
        child.id = UUID()
        child.hoursPerDay = 2 + random.next(below: 4)
        child.supportHours = random.next(below: 4)
        let dayChoices: [Set<String>] = [["Mon", "Tue", "Thu", "Fri"], ["Mon", "Wed", "Fri"],
                                         ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat"], ["Mon", "Tue", "Wed", "Thu", "Fri"]]
        child.learningDays = dayChoices[random.next(below: dayChoices.count)]
        return child
    }

    /// Lets a child use the app for some weeks. Habits can be added to the archetype: the chance to finish a task of a
    /// subject (`subjectChance`, for example English 0), a drop to 30 % of the usual chance from the day `fadeFromDay` on,
    /// and subjects the family rates hard.
    static func run(child: Child, archetype: Archetype, weeks: Int, seed: UInt64,
                    subjectChance: [String: Double] = [:], fadeFromDay: Int? = nil,
                    hardSubjects: Set<String> = []) -> Run {
        var random = SplitMix64(seed: seed)
        let log = LearningEventLog(persists: false)
        var run = Run()
        var plan: WeeklyPlan?
        for offset in 0..<(weeks * 7) {
            let today = start.adding(days: offset).addingTimeInterval(9 * 3600)
            run.lastDay = today

            // Morning: the same steps as AppState.prepareHomeWeek with Smart planning on.
            let completed = PlanFixtures.completedTopics(in: run.finishedWeeks + (plan.map { [$0] } ?? []))
            let profile = LearnerProfile(events: log.events(for: child.id), now: today)
            let engine = AdaptivePlanEngine(profile: profile, today: today)
            var week = WeeklyPlan.homeWeek(for: child, savedPlan: plan, now: today, completedTopicIDs: completed, engine: engine)
            if let plan, plan.weekStart != week.weekStart { run.finishedWeeks.append(plan) }
            if profile.hasEnoughHistory {
                let draft = draftWeek(week, child: child, completed: completed, engine: engine)
                run.draftIssues += PlanValidator().issues(in: draft, for: child, completedTopicIDs: completed)
                    .map { "\(today.formatted(date: .numeric, time: .omitted)) \($0)" }
            }
            week = week.reconciled(with: child, completedTopicIDs: completed, engine: engine)
            if week.reconciled(with: child, completedTopicIDs: completed, engine: engine) != week { run.unstableReplans += 1 }
            if offset == (weeks - 1) * 7 { run.finalWeekAsPlanned = week }
            log.record(LearningEvent.changes(from: plan, to: week, childID: child.id, cause: .planner, now: today), for: child.id)

            // During the day: the child finishes some of today's tasks.
            let planned = week, later = today.addingTimeInterval(3600), day = week.day(for: today)
            for task in planned.activities(on: day) where !task.isDone {
                var chance = subjectChance[task.subject] ?? archetype.completionChance(on: day)
                if let fadeFromDay, offset >= fadeFromDay { chance *= 0.3 }
                guard random.unit() < chance,
                      let index = week.activities.firstIndex(where: { $0.id == task.id }) else { continue }
                week.activities[index].setCompleted(true, at: later)
                week.activities[index].timeTaken = archetype.timeTaken
                if hardSubjects.contains(task.subject) { week.activities[index].difficulty = .hard }
            }
            log.record(LearningEvent.changes(from: planned, to: week, childID: child.id, cause: .family, now: later), for: child.id)
            plan = week
        }
        if let plan { run.finishedWeeks.append(plan) }
        run.events = log.events(for: child.id)
        return run
    }

    /// The adaptive draft for planning `plan` again, built from the same request `WeeklyPlan.reconciled` makes.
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

private extension SplitMix64 {
    mutating func next(below bound: Int) -> Int { Int(next() % UInt64(bound)) }
}
