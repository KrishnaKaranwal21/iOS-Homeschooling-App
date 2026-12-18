import Foundation

/// Spots habits in a child's learning log that a parent should hear about (`LearningInsight`). Only days that have
/// passed count, and every rule needs a clear pattern, so an ordinary missed task or two says nothing.
enum LearningInsights {
    /// Undone planned days in a row for one subject before the parent is told.
    static let skippedSubjectStreak = 3
    /// A weekday whose work is finished this rarely, over the last four weeks, while other days mostly are.
    static let skippedWeekdayShare = 0.25
    static let otherDaysShare = 0.6
    /// This much below the usual completion over the past week, with at least `slowingMinimumTasks` tasks.
    static let slowingDrop = 0.3
    static let slowingMinimumTasks = 5
    /// Rated hard this often among the last ratings of a subject.
    static let hardRatings = 3
    static let hardWindow = 5

    /// - Parameter adaptive: whether Smart planning plans this child, so messages only promise what it does.
    static func make(child: Child, profile: LearnerProfile, adaptive: Bool, today: Date = .now,
                     calendar: Calendar = .current) -> [LearningInsight] {
        let name = child.displayName
        let todayKey = LearningEvent.day(today, calendar: calendar)
        let past = profile.outcomes.filter { $0.day < todayKey }
        var insights: [LearningInsight] = []
        func days(back count: Int) -> String {
            LearningEvent.day(calendar.date(byAdding: .day, value: -count, to: today) ?? today, calendar: calendar)
        }

        // A subject skipped on its last planned days, while something else got done on those days.
        let finishedDays = Set(past.filter(\.finished).map(\.day))
        let recent = past.filter { $0.day >= days(back: 21) }
        for (_, outcomes) in Dictionary(grouping: recent, by: { LearningProgress.subjectKey($0.subject) }) {
            // One entry per day: done if any task of the subject was done that day.
            let byDay = Dictionary(grouping: outcomes, by: \.day).map { (day: $0.key, done: $0.value.contains(where: \.finished)) }
                .sorted { $0.day > $1.day }
            let streak = byDay.prefix { !$0.done }
            guard streak.count >= skippedSubjectStreak,
                  streak.filter({ finishedDays.contains($0.day) }).count >= 2,
                  let subject = outcomes.first?.subject else { continue }
            let lighter = adaptive ? " The plan keeps \(subject) tasks short for now, so they are easier to start." : ""
            insights.append(LearningInsight(
                childID: child.id, kind: .skippedSubject, subject: subject, day: nil,
                title: "\(name) keeps skipping \(subject)",
                message: "\(name) hasn’t done \(subject) on the last \(streak.count) days it was planned, while other "
                    + "subjects got done. Ask \(name) what feels hard about it, and sit together for the next "
                    + "\(subject) task.\(lighter)"))

        }

        // A weekday whose work is rarely done, over the last four weeks.
        let month = past.filter { $0.day >= days(back: 28) }
        var weekday: [String: (done: Int, all: Int, dates: Set<String>)] = [:]
        for outcome in month {
            guard let date = LearnerProfile.date(outcome.day, calendar: calendar) else { continue }
            let name = WeeklyPlan.dayNames[(calendar.component(.weekday, from: date) + 5) % 7]
            weekday[name, default: (0, 0, [])].all += 1
            if outcome.finished { weekday[name, default: (0, 0, [])].done += 1 }
            weekday[name, default: (0, 0, [])].dates.insert(outcome.day)
        }
        for (day, stats) in weekday where stats.dates.count >= 2 && stats.all >= 4 {
            let share = Double(stats.done) / Double(stats.all)
            let others = weekday.filter { $0.key != day }.values
            let otherAll = others.reduce(0) { $0 + $1.all }
            guard share <= skippedWeekdayShare, otherAll > 0,
                  Double(others.reduce(0) { $0 + $1.done }) / Double(otherAll) >= otherDaysShare else { continue }
            let full = WeeklyPlan.fullDayNames[WeeklyPlan.dayNames.firstIndex(of: day) ?? 0]
            let lighter = adaptive ? " The plan already makes \(full)s lighter." : ""
            insights.append(LearningInsight(
                childID: child.id, kind: .skippedWeekday, subject: nil, day: day,
                title: "\(full)s are hard for \(name)",
                message: "\(name) finished \(stats.done) of \(stats.all) \(full) tasks in the last four weeks, much fewer "
                    + "than on other days. If \(full)s are busy, you could take \(full) out of \(name)’s learning days "
                    + "in the profile.\(lighter)"))
        }

        // Much less finished this past week than usual.
        let week = past.filter { $0.day >= days(back: PlanningConfig.recentDays) }
        if week.count >= slowingMinimumTasks {
            let done = week.filter(\.finished).count
            let share = Double(done) / Double(week.count)
            if share <= profile.overallCompletion - slowingDrop {
                insights.append(LearningInsight(
                    childID: child.id, kind: .slowingDown, subject: nil, day: nil,
                    title: "A slower week for \(name)",
                    message: "\(name) finished \(done) of \(week.count) tasks this past week, fewer than usual. Check in "
                        + "on how \(name) is feeling; a few lighter days can help get back on track."))
            }
        }

        // A subject that keeps feeling hard.
        let rated = past.filter { $0.finished && $0.difficulty != nil }
        for (_, outcomes) in Dictionary(grouping: rated, by: { LearningProgress.subjectKey($0.subject) }) {
            let last = outcomes.prefix(hardWindow)
            let hard = last.filter { $0.difficulty == .hard }.count
            guard hard >= hardRatings, let subject = outcomes.first?.subject else { continue }
            let sooner = adaptive ? " Topics marked hard come back sooner for revision." : ""
            insights.append(LearningInsight(
                childID: child.id, kind: .hardSubject, subject: subject, day: nil,
                title: "\(subject) feels hard for \(name)",
                message: "You marked \(hard) of the last \(last.count) \(subject) tasks as hard. Going over them together "
                    + "or asking a tutor may help.\(sooner)"))
        }
        return insights.sorted { ($0.kind.rawValue, $0.subject ?? $0.day ?? "") < ($1.kind.rawValue, $1.subject ?? $1.day ?? "") }
    }
}
