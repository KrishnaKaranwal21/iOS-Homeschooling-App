import Foundation

/// The facts behind "why this plan", computed in code from the learner profile and the week. The plain text is
/// always correct and is shown as is when the on-device model is unavailable; the model may only reword it, and a
/// wording with any number not found here is rejected.
struct PlanNoteFacts: Equatable {
    let sentences: [String]
    let childID: UUID
    let day: String

    var plainText: String { sentences.joined(separator: " ") }

    var cacheKey: String { "\(childID.uuidString)|\(day)|\(plainText.hashValue)" }

    /// Every number in the model's wording must appear in the facts.
    func accepts(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (10...400).contains(trimmed.count) else { return false }
        let allowed = Set(Self.numbers(in: plainText))
        return Self.numbers(in: trimmed).allSatisfy(allowed.contains)
    }

    static func numbers(in text: String) -> [String] {
        text.split(whereSeparator: { !$0.isNumber }).map(String.init)
    }

    /// Facts for the coming days of `plan`, or nil when there is nothing adaptive to explain.
    /// - Parameter completion: the chance of finishing a usual task in a subject as the planner sees it (the Core ML
    ///   model blended with the profile, `LearnerPredictor`); the profile's own estimate when nil.
    static func make(child: Child, plan: WeeklyPlan, profile: LearnerProfile, today: Date = .now,
                     completion: ((String) -> Double)? = nil) -> PlanNoteFacts? {
        guard profile.hasEnoughHistory else { return nil }
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: today)
        let name = child.displayName
        let hours = child.hoursPerDay * 60
        var sentences: [String] = []

        let coming = plan.days.filter { child.learningDays.contains($0) && plan.date(for: $0) >= start }
        let lighter = coming.filter { plan.minutes(on: $0) > 0 && Double(plan.minutes(on: $0)) < Double(hours) * 0.85 }
        if let day = lighter.min(by: { plan.minutes(on: $0) < plan.minutes(on: $1) }) {
            let full = WeeklyPlan.fullDayNames[WeeklyPlan.dayNames.firstIndex(of: day) ?? 0]
            let usual = Int(profile.capacity(on: day, hoursPerDay: child.hoursPerDay) / 5) * 5
            sentences.append("\(full) has \(LearningProgress.duration(plan.minutes(on: day))) planned instead of "
                + "\(LearningProgress.duration(hours)), because \(name) usually finishes about "
                + "\(LearningProgress.duration(usual)) on \(full)s.")
        }

        let subjects = Array(Set(plan.activities.filter { $0.isPlannedByModel == true && plan.date(for: plan.day(for: $0.date)) >= start }
            .map(\.subject))).sorted()
        if let slower = subjects.first(where: { profile.pace(subject: $0) >= 1.15 }) {
            sentences.append("\(slower) tasks are a little longer, because they usually take \(name) more time than planned.")
        }
        if let quicker = subjects.first(where: { profile.pace(subject: $0) <= 0.87 }) {
            sentences.append("\(quicker) tasks are shorter, because \(name) usually finishes them quickly.")
        }
        let chance = completion ?? { profile.completionProbability(subject: $0) }
        if let shorter = subjects.first(where: { chance($0) < PlanningConfig.shortTaskBelowCompletion }) {
            sentences.append("\(shorter) tasks are kept short, to make them easier to finish.")
        }
        if let hour = profile.preferredHour, coming.contains(where: { plan.startTimes[$0] != nil }) {
            let time = Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: start)?
                .formatted(date: .omitted, time: .shortened) ?? "\(hour):00"
            sentences.append("Harder tasks are placed near \(time), when \(name) usually gets work done.")
        }
        let revision = plan.activities.filter { $0.isRevision && !$0.isDone && plan.date(for: plan.day(for: $0.date)) >= start }
        if !revision.isEmpty {
            let tasks = revision.count == 1 ? "1 revision task" : "\(revision.count) revision tasks"
            if let days = RevisionSchedule.daysUntilExam(child, from: today), days > 0,
               RevisionSchedule.share(daysUntilExam: days) >= 0.1 {
                sentences.append("The coming days include \(tasks) of finished topics, because exams start in \(days) days.")
            } else {
                sentences.append("The coming days include \(tasks) of finished topics, so they stay fresh.")
            }
        } else if let days = child.daysUntilExam, days > 0 {
            sentences.append("Exams start in \(days) days.")
        }
        if sentences.isEmpty { sentences.append("The coming days follow \(name)'s usual pace.") }
        return PlanNoteFacts(sentences: sentences, childID: child.id, day: LearningEvent.day(today))
    }
}
