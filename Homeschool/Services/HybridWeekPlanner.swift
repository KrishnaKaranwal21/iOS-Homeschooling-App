import Foundation
import FoundationModels

/// A candidate number refers to a verified topic in a fixed day slot.
/// Keeping the slots fixed preserves syllabus order, coverage and activity links.
enum HybridWeekPlanner {
    static func candidates(in plan: WeeklyPlan, child: Child, now: Date) -> [[Int]] {
        let today = Calendar.current.startOfDay(for: now)
        let subjects = NIOSSyllabus.selectedSubjects(for: child)
        let selected = Set(subjects.map { $0.name })
        let dates = Dictionary(uniqueKeysWithValues: subjects.map {
            ($0.name, child.examCutoff(for: $0, asOf: today) ?? Date.distantFuture)
        })
        return plan.days.compactMap { day in
            let date = plan.date(for: day)
            guard date >= today, child.learningDays.contains(day) else { return nil }
            let indices = plan.activities.indices.filter { i in
                let a = plan.activities[i]
                guard Calendar.current.isDate(a.date, inSameDayAs: date),
                      a.isAutoPlanned, a.isSyllabusGenerated == true, a.minutes >= 10,
                      selected.contains(a.subject), date < (dates[a.subject] ?? .distantFuture), let id = a.syllabusTopicID,
                      let subject = NIOSSyllabus.subject(named: a.subject, level: child.level)
                else { return false }
                return subject.planningTopics.contains { $0.id == id && $0.title == a.title }
            }
            // Adapt only within a deadline group so a later paper cannot take priority.
            guard let earliest = indices.compactMap({ dates[plan.activities[$0].subject] }).min() else { return nil }
            let eligible = indices.filter { dates[plan.activities[$0].subject] == earliest }
            return eligible.count >= 2 && eligible.reduce(0, { $0 + plan.activities[$1].minutes }) > eligible.count * 10 ? eligible : nil
        }
    }

    static func adapt(_ plan: WeeklyPlan, child: Child, history: [WeeklyPlan]) async -> WeeklyPlan? {
        let now = Date()
        let groups = candidates(in: plan, child: child, now: now)
        guard !groups.isEmpty else { return nil }
        let past = Dictionary(grouping: history.flatMap(\.activities).filter {
            $0.date < Calendar.current.startOfDay(for: now) || $0.isDone
        }, by: \.subject)
        func rate(_ index: Int) -> Int {
            guard let tasks = past[plan.activities[index].subject], !tasks.isEmpty else { return 50 }
            return tasks.filter(\.isDone).count * 100 / tasks.count
        }
        // Reserve one focus slot per day. Rotate ties on a cold start.
        var choices = groups.enumerated().map { offset, group in
            let sorted = group.sorted { rate($0) < rate($1) }
            let tied = sorted.filter { rate($0) == rate(sorted[0]) }
            return tied[offset % tied.count]
        }
        if #available(iOS 26, *), !past.isEmpty, SystemLanguageModel.default.isAvailable {
            let rows = groups.map { group in
                group.sorted { rate($0) < rate($1) }.prefix(4).map { i in
                    let a = plan.activities[i]
                    let score = past[a.subject] == nil ? "unknown" : "\(rate(i))%"
                    return "\(i) | \(a.subject) | \(a.title) | \(score)"
                }
            }
            let session = LanguageModelSession(instructions: """
            Pick one topic per day to receive extra study time. Prefer subjects with lower
            completion rates, varying subjects across the week. Each row gives candidate
            number, subject, topic and completion rate. Return exactly one candidate number per day in day order, chosen from that day’s list.
            """)
            let prompt = rows.map { $0.joined(separator: "\n") }.joined(separator: "\nNext day\n")
            if let draft = try? await session.respond(to: prompt, generating: [Int].self,
                                                      options: GenerationOptions(temperature: 0.1)).content,
               draft.count == rows.count,
               zip(rows, draft).allSatisfy({ row, choice in
                   row.contains { $0.hasPrefix("\(choice) |") }
               }) {
                choices = draft
            }
        }
        guard !Task.isCancelled else { return nil }
        return balanced(plan, child: child, groups: groups, choices: choices)
    }

    static func balanced(_ plan: WeeklyPlan, child: Child, groups: [[Int]], choices: [Int]) -> WeeklyPlan? {
        var result = plan
        for (group, focus) in zip(groups, choices) {
            guard group.contains(focus) else { return nil }
            let day = plan.day(for: plan.activities[focus].date)
            let fixed = plan.activities(on: day).filter { task in
                !group.contains { plan.activities[$0].id == task.id }
            }
            var help = child.supportHours * 60 - fixed.reduce(0) { $0 + $1.helpMinutes }
            let total = group.reduce(0) { $0 + plan.activities[$1].minutes }
            guard help >= 0, total + fixed.reduce(0, { $0 + $1.minutes }) <= child.hoursPerDay * 60 else { return nil }
            let base = total / group.count
            let extra = min(15, base / 3, total - base - 10 * (group.count - 1))
            let regular = (total - base - extra) / (group.count - 1)
            let order = [focus] + group.filter { $0 != focus }
            for (position, i) in order.enumerated() {
                let minutes = i == focus ? total - regular * (group.count - 1) : regular
                result.activities[i].minutes = minutes
                let support = min(15, minutes, help / (group.count - position))
                result.activities[i].helpMinutes = support
                help -= support
            }
        }
        return result
    }
}
