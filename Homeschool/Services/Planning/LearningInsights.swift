import Foundation

/// Spots habits in a child's learning log that a parent should hear about (`LearningInsight`). Only days that have
/// passed count, and every rule needs a clear pattern, so an ordinary missed task or two says nothing.
struct LearningInsights {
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

    private let child: Child
    private let profile: LearnerProfile
    private let adaptive: Bool
    private let today: Date
    /// Outcomes of the days before today, newest day first.
    private let past: [LearnerProfile.Outcome]

    private var name: String { child.displayName }

    /// Every habit worth telling the parent about.
    /// - Parameter adaptive: whether Smart planning plans this child, so messages only promise what it does.
    static func make(child: Child, profile: LearnerProfile, adaptive: Bool, today: Date = .now) -> [LearningInsight] {
        let habits = LearningInsights(child: child, profile: profile, adaptive: adaptive, today: today)
        let insights = habits.skippedSubjects() + habits.skippedWeekdays() + habits.slowingDown() + habits.hardSubjects()
        return insights.sorted {
            ($0.kind.rawValue, $0.subject ?? $0.day ?? "") < ($1.kind.rawValue, $1.subject ?? $1.day ?? "")
        }
    }

    private init(child: Child, profile: LearnerProfile, adaptive: Bool, today: Date) {
        self.child = child
        self.profile = profile
        self.adaptive = adaptive
        self.today = today
        let todayKey = LearningEvent.day(today)
        past = profile.outcomes.filter { $0.day < todayKey }
    }

    private func outcomes(lastDays days: Int) -> [LearnerProfile.Outcome] {
        let start = LearningEvent.day(Calendar.current.adding(days: -days, to: today))
        return past.filter { $0.day >= start }
    }

    private func insight(_ kind: LearningInsight.Kind, subject: String? = nil, day: String? = nil,
                         title: String, message: String) -> LearningInsight {
        LearningInsight(childID: child.id, kind: kind, subject: subject, day: day, title: title, message: message)
    }

    // MARK: - Habits

    /// A subject left undone on its last planned days, while something else got done on those days.
    private func skippedSubjects() -> [LearningInsight] {
        let finishedDays = Set(past.filter(\.finished).map(\.day))
        let bySubject = Dictionary(grouping: outcomes(lastDays: 21)) { LearningProgress.subjectKey($0.subject) }
        return bySubject.values.compactMap { outcomes in
            let subject = outcomes[0].subject
            // A day counts as done when any of its tasks in the subject was done.
            let doneDays = Set(outcomes.filter(\.finished).map(\.day))
            let plannedDays = Set(outcomes.map(\.day)).sorted(by: >)
            let skippedDays = plannedDays.prefix { !doneDays.contains($0) }
            guard skippedDays.count >= Self.skippedSubjectStreak,
                  skippedDays.filter(finishedDays.contains).count >= 2 else { return nil }
            let lighter = adaptive ? " The plan keeps \(subject) tasks short for now, so they are easier to start." : ""
            return insight(
                .skippedSubject, subject: subject, title: "\(name) keeps skipping \(subject)",
                message: "\(name) hasn’t done \(subject) on the last \(skippedDays.count) days it was planned, while other "
                    + "subjects got done. Ask \(name) what feels hard about it, and sit together for the next "
                    + "\(subject) task.\(lighter)")
        }
    }

    /// A weekday whose work is rarely done, over the last four weeks.
    private func skippedWeekdays() -> [LearningInsight] {
        let byWeekday = Dictionary(grouping: outcomes(lastDays: 28)) { weekday(of: $0) }
        return byWeekday.compactMap { weekday, outcomes in
            let otherDays = byWeekday.filter { $0.key != weekday }.flatMap(\.value)
            guard let weekday, Set(outcomes.map(\.day)).count >= 2, outcomes.count >= 4, !otherDays.isEmpty,
                  finishedShare(outcomes) <= Self.skippedWeekdayShare,
                  finishedShare(otherDays) >= Self.otherDaysShare else { return nil }
            let day = WeeklyPlan.fullDayNames[weekday]
            let done = outcomes.filter(\.finished).count
            let lighter = adaptive ? " The plan already makes \(day)s lighter." : ""
            return insight(
                .skippedWeekday, day: WeeklyPlan.dayNames[weekday], title: "\(day)s are hard for \(name)",
                message: "\(name) finished \(done) of \(outcomes.count) \(day) tasks in the last four weeks, much fewer "
                    + "than on other days. If \(day)s are busy, you could take \(day) out of \(name)’s learning days "
                    + "in the profile.\(lighter)")
        }
    }

    /// Much less finished this past week than usual.
    private func slowingDown() -> [LearningInsight] {
        let week = outcomes(lastDays: PlanningConfig.recentDays)
        guard week.count >= Self.slowingMinimumTasks,
              finishedShare(week) <= profile.overallCompletion - Self.slowingDrop else { return [] }
        let done = week.filter(\.finished).count
        return [insight(
            .slowingDown, title: "A slower week for \(name)",
            message: "\(name) finished \(done) of \(week.count) tasks this past week, fewer than usual. Check in "
                + "on how \(name) is feeling; a few lighter days can help get back on track.")]
    }

    /// A subject that keeps feeling hard.
    private func hardSubjects() -> [LearningInsight] {
        let rated = past.filter { $0.finished && $0.difficulty != nil }
        let bySubject = Dictionary(grouping: rated) { LearningProgress.subjectKey($0.subject) }
        return bySubject.values.compactMap { outcomes in
            let subject = outcomes[0].subject
            let latest = outcomes.prefix(Self.hardWindow)
            let hardCount = latest.filter { $0.difficulty == .hard }.count
            guard hardCount >= Self.hardRatings else { return nil }
            let sooner = adaptive ? " Topics marked hard come back sooner for revision." : ""
            return insight(
                .hardSubject, subject: subject, title: "\(subject) feels hard for \(name)",
                message: "You marked \(hardCount) of the last \(latest.count) \(subject) tasks as hard. Going over them "
                    + "together or asking a tutor may help.\(sooner)")
        }
    }

    // MARK: - Counting

    /// Monday is 0, as in `WeeklyPlan.dayNames`. Nil when the day is unreadable.
    private func weekday(of outcome: LearnerProfile.Outcome) -> Int? {
        LearnerProfile.date(outcome.day).map { Calendar.current.mondayBasedWeekday(of: $0) }
    }

    private func finishedShare(_ outcomes: [LearnerProfile.Outcome]) -> Double {
        Double(outcomes.filter(\.finished).count) / Double(outcomes.count)
    }
}
