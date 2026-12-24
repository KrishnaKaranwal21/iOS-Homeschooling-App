import Foundation

/// "Why this plan", written by the app from the learner profile and the week, so every fact and number is exact.
/// It is shown as is: an earlier version let the on-device model reword it, but the model dropped facts, wrote
/// numbers as words that no check could verify, and guessed the child's pronouns from their name (18 Dec 2026 audit).
struct PlanNote {
    let child: Child
    let plan: WeeklyPlan
    let profile: LearnerProfile
    var today: Date = .now
    /// The planner's own chance that a usual task in a subject gets finished. Without it, the profile's estimate is used.
    var chanceOfFinishing: ((String) -> Double)?

    /// The note for the coming days, or nil until there is enough history to explain anything.
    var text: String? {
        guard profile.hasEnoughHistory else { return nil }
        let sentences = [lighterDay, longerTasks, quickerTasks, shortTasks, bestHour, revisionAndExam].compactMap { $0 }
        return sentences.isEmpty ? "The coming days follow \(name)'s usual pace." : sentences.joined(separator: " ")
    }

    private var name: String { child.displayName }
    private var startOfToday: Date { Calendar.current.startOfDay(for: today) }

    private var comingDays: [String] {
        plan.days.filter { child.learningDays.contains($0) && plan.date(for: $0) >= startOfToday }
    }

    /// Subjects Smart planning planned for the coming days, sorted by name.
    private var plannedSubjects: [String] {
        let comingTasks = plan.activities.filter { $0.isPlannedByModel == true && $0.date >= startOfToday }
        return Set(comingTasks.map(\.subject)).sorted()
    }

    // MARK: - Sentences

    /// About the shortest coming day, when it is clearly shorter than the hours the family set.
    private var lighterDay: String? {
        let fullDay = child.hoursPerDay * 60
        let lighterDays = comingDays.filter { plan.minutes(on: $0) > 0 && Double(plan.minutes(on: $0)) < Double(fullDay) * 0.85 }
        guard let day = lighterDays.min(by: { plan.minutes(on: $0) < plan.minutes(on: $1) }) else { return nil }
        let dayName = WeeklyPlan.fullDayNames[WeeklyPlan.dayNames.firstIndex(of: day) ?? 0]
        let usual = Int(profile.capacity(on: day, hoursPerDay: child.hoursPerDay) / 5) * 5
        return "\(dayName) has \(LearningProgress.duration(plan.minutes(on: day))) planned instead of "
            + "\(LearningProgress.duration(fullDay)), because \(name) usually finishes about "
            + "\(LearningProgress.duration(usual)) on \(dayName)s."
    }

    private var longerTasks: String? {
        guard let subject = plannedSubjects.first(where: { profile.pace(subject: $0) >= 1.15 }) else { return nil }
        return "\(subject) tasks are a little longer, because they usually take \(name) more time than planned."
    }

    private var quickerTasks: String? {
        guard let subject = plannedSubjects.first(where: { profile.pace(subject: $0) <= 0.87 }) else { return nil }
        return "\(subject) tasks are shorter, because \(name) usually finishes them quickly."
    }

    private var shortTasks: String? {
        let chance = chanceOfFinishing ?? { profile.completionProbability(subject: $0) }
        guard let subject = plannedSubjects.first(where: { chance($0) < PlanningConfig.shortTaskBelowCompletion })
        else { return nil }
        return "\(subject) tasks are kept short, to make them easier to finish."
    }

    /// Only when a coming day has a start time, because only those days are ordered by the hour.
    private var bestHour: String? {
        guard let hour = profile.preferredHour, comingDays.contains(where: { plan.startTimes[$0] != nil }) else { return nil }
        let time = Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: startOfToday)?
            .formatted(date: .omitted, time: .shortened) ?? "\(hour):00"
        return "Harder tasks are placed near \(time), when \(name) usually gets work done."
    }

    private var revisionAndExam: String? {
        let daysUntilExam = child.daysUntilExam(from: today) ?? 0
        let revisions = plan.activities.filter { $0.isRevision && !$0.isDone && $0.date >= startOfToday }.count
        guard revisions > 0 else { return daysUntilExam > 0 ? "Exams start in \(daysUntilExam) days." : nil }

        let tasks = revisions == 1 ? "1 revision task" : "\(revisions) revision tasks"
        let isForExam = daysUntilExam > 0 && RevisionSchedule.share(daysUntilExam: daysUntilExam) >= 0.1
        return "The coming days include \(tasks) of finished topics, "
            + (isForExam ? "because exams start in \(daysUntilExam) days." : "so they stay fresh.")
    }
}
