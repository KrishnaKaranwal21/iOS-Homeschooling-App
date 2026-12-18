import Foundation
import XCTest
@testable import Homeschool

/// Does the smart plan help? Children here respond to the plan: they tire after a long day (stamina) and drop tasks
/// that run long for them (patience), and each likes some subjects more. The 18 Dec 2026 audit found the smart plan
/// finished a bigger share of its tasks but 22 % less real study time than the usual plan, because days kept
/// shrinking; this test keeps that from coming back. Since the fix (a 1.4 day stretch and the top-up of task
/// lengths): 94 % of the study time, 4 % more new topics, 65 % of tasks finished instead of 57 %.
@MainActor
final class LearningBenefitTests: XCTestCase {
    struct Learner {
        var base: Double
        var patience: Double
        var stamina: Double
        var affinity: [String: Double]
        var pace: Double

        func chance(minutes planned: Int, subject: String, afterMinutes done: Double) -> Double {
            let minutes = Double(planned) * pace
            var logit = base + (affinity[subject] ?? 0)
            logit -= 0.05 * max(0, minutes - patience)
            logit -= 0.02 * max(0, done - stamina)
            return 1 / (1 + exp(-logit))
        }
    }

    struct Totals {
        var planned = 0, finished = 0, tasks = 0, done = 0
        /// Real minutes spent on finished tasks (planned × the child's pace), and new syllabus topics finished.
        var studied = 0.0, topics = 0
        var share: Double { Double(finished) / Double(max(1, planned)) }
    }

    /// Six weeks of daily use; weeks 4–6 are counted (the smart plan starts after the cold start).
    static func run(child: Child, learner: Learner, adaptive: Bool, seed: UInt64) -> Totals {
        var random = SeededRandom(seed: seed)
        let log = LearningEventLog(persists: false)
        var plan: WeeklyPlan?
        var archive: [WeeklyPlan] = []
        var totals = Totals()
        for offset in 0..<42 {
            let today = Simulation.start.addingTimeInterval(Double(offset) * 86_400 + 9 * 3600)
            let completed = Set((archive + (plan.map { [$0] } ?? [])).flatMap(\.activities).filter(\.isDone)
                .compactMap(\.syllabusTopicID))
            let profile = LearnerProfile(events: log.events(for: child.id), now: today)
            let engine: any PlanEngine = adaptive ? AdaptivePlanEngine(profile: profile, today: today) : RuleBasedPlanEngine()
            var current = WeeklyPlan.homeWeek(for: child, savedPlan: plan, now: today, completedTopicIDs: completed, engine: engine)
            if let plan, !Calendar.current.isDate(plan.weekStart, inSameDayAs: current.weekStart) { archive.append(plan) }
            if adaptive, profile.hasEnoughHistory {
                current = current.reconciled(with: child, completedTopicIDs: completed, engine: engine)
            }
            log.record(LearningEvent.changes(from: plan, to: current, childID: child.id, cause: .planner, now: today), for: child.id)
            var after = current
            var doneMinutes = 0.0
            for task in current.activities(on: current.day(for: today)) where !task.isDone {
                let counted = offset >= 21
                if counted { totals.planned += task.minutes; totals.tasks += 1 }
                guard random.nextUnit() < learner.chance(minutes: task.minutes, subject: task.subject, afterMinutes: doneMinutes),
                      let index = after.activities.firstIndex(where: { $0.id == task.id }) else { continue }
                doneMinutes += Double(task.minutes) * learner.pace
                after.activities[index].setCompleted(true, at: today.addingTimeInterval(3600))
                after.activities[index].timeTaken = learner.pace > 1.15 ? .more : learner.pace < 0.87 ? .less : .aboutRight
                if counted {
                    totals.finished += task.minutes
                    totals.done += 1
                    totals.studied += Double(task.minutes) * learner.pace
                    if task.syllabusTopicID != nil, !task.isRevision { totals.topics += 1 }
                }
            }
            log.record(LearningEvent.changes(from: current, to: after, childID: child.id, cause: .family,
                                             now: today.addingTimeInterval(3600)), for: child.id)
            plan = after
        }
        return totals
    }

    static func learner(for child: Child, index: Int) -> Learner {
        var random = SeededRandom(seed: UInt64(index * 97 + 11))
        let subjects = Set(child.subjectNames + NIOSSyllabus.selectedSubjects(for: child).map(\.name)).sorted()
        var affinity: [String: Double] = [:]
        for subject in subjects { affinity[subject] = (random.nextUnit() - 0.5) * 2 }
        if index % 4 == 0, let first = subjects.first { affinity[first] = -3 }
        return Learner(base: 0.5 + random.nextUnit() * 2, patience: 20 + random.nextUnit() * 30,
                       stamina: 60 + random.nextUnit() * 120, affinity: affinity, pace: 0.75 + random.nextUnit() * 0.6)
    }

    func testSmartPlanKeepsTheLearningAndRaisesTheShareFinished() {
        var usual = Totals(), smart = Totals()
        for index in 0..<40 {
            let child = Simulation.child(variant: index)
            let learner = Self.learner(for: child, index: index)
            let a = Self.run(child: child, learner: learner, adaptive: false, seed: UInt64(index * 7 + 1))
            let b = Self.run(child: child, learner: learner, adaptive: true, seed: UInt64(index * 7 + 1))
            usual.planned += a.planned; usual.finished += a.finished; usual.tasks += a.tasks; usual.done += a.done
            smart.planned += b.planned; smart.finished += b.finished; smart.tasks += b.tasks; smart.done += b.done
            usual.studied += a.studied; usual.topics += a.topics; smart.studied += b.studied; smart.topics += b.topics
        }
        let ratio = Double(smart.finished) / Double(max(1, usual.finished))
        print(String(format: "Benefit real time: usual %.0f, smart %.0f (%.0f%%); new topics: usual %d, smart %d (%.0f%%)",
                     usual.studied, smart.studied, 100 * smart.studied / max(1, usual.studied), usual.topics, smart.topics,
                     100 * Double(smart.topics) / Double(max(1, usual.topics))))
        print(String(format: "Benefit: usual %d of %d min (%.0f%%), smart %d of %d min (%.0f%%), learning kept %.0f%%",
                     usual.finished, usual.planned, 100 * usual.share, smart.finished, smart.planned, 100 * smart.share, 100 * ratio))
        // Real study time (planned × pace) and new topics finished, not planned minutes: a quick child's longer
        // planned task is the same topic, so planned minutes alone would flatter the smart plan.
        expect(smart.share >= usual.share + 0.05, "The smart plan's tasks are finished more often (\(smart.share) vs \(usual.share))")
        expect(smart.studied >= 0.9 * usual.studied, "It keeps the study time: \(Int(100 * smart.studied / usual.studied)) %")
        expect(smart.topics >= usual.topics, "It finishes at least as many new topics (\(smart.topics) vs \(usual.topics))")
    }
}
