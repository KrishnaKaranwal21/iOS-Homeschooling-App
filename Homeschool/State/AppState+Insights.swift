import Foundation

/// Habit alerts for parents: shown on Home and sent as a notification (`LearningInsights`).
extension AppState {
    /// A dismissed alert comes back after this many days if the habit is still there.
    static let insightQuietDays = 7

    /// What the parent should hear about this child now, without the alerts they dismissed lately.
    func learningInsights(for childID: Child.ID, today: Date = .now) -> [LearningInsight] {
        guard let child = children.first(where: { $0.id == childID }) else { return [] }
        let profile = learnerProfile(for: childID, today: today)
        // Messages only promise what Smart planning does once it plans this child (after the first weeks).
        var insights = LearningInsights.make(child: child, profile: profile,
                                             adaptive: usesAdaptivePlanning(childID) && profile.hasEnoughHistory, today: today)
        if let estimate = ExamReadiness.estimate(child: child, plans: learningPlans(for: childID),
                                                 currentWeek: weeklyPlans[childID.uuidString],
                                                 historyDays: profile.historyDays, today: today),
           let examInsight = ExamReadiness.insight(for: child, estimate: estimate) {
            insights.insert(examInsight, at: 0)
        }
        return insights
            .filter { !Self.isQuiet(preferences.dismissedInsights[$0.id], today: today) }
    }

    func dismissInsight(_ insight: LearningInsight, today: Date = .now) {
        preferences.dismissedInsights[insight.id] = today
    }

    /// The weekly look back for the parent: the current week on Saturday and Sunday, last week on Monday; nil on
    /// other days, when dismissed, or with too little planned.
    func weeklySummary(for childID: Child.ID, today: Date = .now) -> WeeklySummary? {
        guard let child = children.first(where: { $0.id == childID }), let current = weeklyPlans[childID.uuidString]
        else { return nil }
        let calendar = Calendar.current
        let summary: WeeklySummary?
        switch current.day(for: today) {
        case "Sat", "Sun":
            guard today >= current.weekStart else { return nil }
            summary = WeeklySummary.make(child: child, plan: current, through: today, isPastWeek: false)
        case "Mon":
            let lastStart = calendar.date(byAdding: .day, value: -7, to: current.weekStart) ?? current.weekStart
            guard let last = learningPlans(for: childID).first(where: { calendar.isDate($0.weekStart, inSameDayAs: lastStart) })
            else { return nil }
            summary = WeeklySummary.make(child: child, plan: last, through: nil, isPastWeek: true)
        default:
            return nil
        }
        guard let summary, preferences.dismissedInsights[summary.id] == nil else { return nil }
        return summary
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
        let fresh = children.flatMap { learningInsights(for: $0.id, today: today) }
            .filter { !Self.isQuiet(preferences.notifiedInsights[$0.id], today: today) }
        // The weekly summary goes out once, on Sunday evening.
        let summaries = children.compactMap { weeklySummary(for: $0.id, today: today) }
            .filter { !$0.isPastWeek && preferences.notifiedInsights[$0.id] == nil }
        guard !fresh.isEmpty || !summaries.isEmpty else { return }
        Task {
            var sent = await InsightNotifications.schedule(fresh, now: today)
            sent += await InsightNotifications.scheduleSummaries(summaries, now: today)
            for id in sent { preferences.notifiedInsights[id] = today }
        }
    }

    private static func isQuiet(_ since: Date?, today: Date) -> Bool {
        guard let since else { return false }
        return Calendar.current.dateComponents([.day], from: since, to: today).day ?? 0 < insightQuietDays
    }
}
