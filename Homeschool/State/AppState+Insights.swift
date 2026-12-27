import Foundation

/// Habit alerts for parents: shown on Home and sent as a notification (`LearningInsights`).
extension AppState {
    /// A dismissed alert comes back after this many days if the habit is still there.
    static let insightQuietDays = 7

    /// What the parent should hear about this child now, without the alerts they dismissed lately.
    func learningInsights(for childID: Child.ID, today: Date = .now) -> [LearningInsight] {
        guard let child = findChild(childID) else { return [] }
        let profile = learnerProfile(for: childID, today: today)
        // The alerts only promise what Smart planning does once it plans for this child, after the first weeks.
        let isSmartlyPlanned = usesAdaptivePlanning(childID) && profile.hasEnoughHistory
        var insights = LearningInsights.make(child: child, profile: profile, adaptive: isSmartlyPlanned, today: today)
        if let exam = examInsight(for: child, historyDays: profile.historyDays, today: today) {
            insights.insert(exam, at: 0)
        }
        return insights.filter { !Self.isQuiet(preferences.dismissedInsights[$0.id], today: today) }
    }

    private func examInsight(for child: Child, historyDays: Int, today: Date) -> LearningInsight? {
        guard let estimate = ExamReadiness.estimate(child: child, plans: learningPlans(for: child.id),
                                                    currentWeek: currentWeek(for: child.id),
                                                    historyDays: historyDays, today: today) else { return nil }
        return ExamReadiness.insight(for: child, estimate: estimate)
    }

    func dismissInsight(_ insight: LearningInsight, today: Date = .now) {
        preferences.dismissedInsights[insight.id] = today
    }

    /// The weekly look back for the parent: the current week on Saturday and Sunday, last week on Monday; nil on
    /// other days, when dismissed, or with too little planned.
    func weeklySummary(for childID: Child.ID, today: Date = .now) -> WeeklySummary? {
        guard let child = findChild(childID), let current = currentWeek(for: childID) else { return nil }
        let summary: WeeklySummary?
        switch current.day(for: today) {
        case "Sat", "Sun":
            guard today >= current.weekStart else { return nil }
            summary = WeeklySummary.make(child: child, plan: current, through: today, isPastWeek: false)
        case "Mon":
            guard let last = weekBefore(current, for: childID) else { return nil }
            summary = WeeklySummary.make(child: child, plan: last, through: nil, isPastWeek: true)
        default:
            return nil
        }
        guard let summary, preferences.dismissedInsights[summary.id] == nil else { return nil }
        return summary
    }

    private func weekBefore(_ week: WeeklyPlan, for childID: Child.ID) -> WeeklyPlan? {
        let start = Calendar.current.adding(days: -7, to: week.weekStart)
        return learningPlans(for: childID).first { Calendar.current.isDate($0.weekStart, inSameDayAs: start) }
    }

    func dismissWeeklySummary(_ summary: WeeklySummary, today: Date = .now) {
        preferences.dismissedInsights[summary.id] = today
    }

    /// Schedules a notification for each new alert across the children (once a week at most per alert).
    func syncInsightNotifications(today: Date = .now) {
        guard preferences.notifyLearningAlerts else {
            Task { await InsightNotifications.cancelAll() }
            return
        }
        let newAlerts = children.flatMap { learningInsights(for: $0.id, today: today) }
            .filter { !Self.isQuiet(preferences.notifiedInsights[$0.id], today: today) }
        // The weekly summary goes out once, on Sunday evening.
        let summaries = children.compactMap { weeklySummary(for: $0.id, today: today) }
            .filter { !$0.isPastWeek && preferences.notifiedInsights[$0.id] == nil }
        guard !newAlerts.isEmpty || !summaries.isEmpty else { return }
        Task {
            var scheduledIDs = await InsightNotifications.schedule(newAlerts, now: today)
            scheduledIDs += await InsightNotifications.scheduleSummaries(summaries, now: today)
            for id in scheduledIDs { preferences.notifiedInsights[id] = today }
        }
    }

    /// True for the first days after an alert was dismissed or sent.
    private static func isQuiet(_ since: Date?, today: Date) -> Bool {
        guard let since else { return false }
        let daysPassed = Calendar.current.dateComponents([.day], from: since, to: today).day ?? 0
        return daysPassed < insightQuietDays
    }
}
