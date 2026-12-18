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
        return LearningInsights.make(child: child, profile: profile,
                                     adaptive: usesAdaptivePlanning(childID) && profile.hasEnoughHistory, today: today)
            .filter { !Self.isQuiet(preferences.dismissedInsights[$0.id], today: today) }
    }

    func dismissInsight(_ insight: LearningInsight, today: Date = .now) {
        preferences.dismissedInsights[insight.id] = today
    }

    /// Schedules a notification for each new alert across the children (once a week at most per alert).
    func syncInsightNotifications(today: Date = .now) {
        guard preferences.notifyLearningAlerts else {
            Task { await InsightNotifications.cancelAll() }
            return
        }
        let fresh = children.flatMap { learningInsights(for: $0.id, today: today) }
            .filter { !Self.isQuiet(preferences.notifiedInsights[$0.id], today: today) }
        guard !fresh.isEmpty else { return }
        Task {
            let sent = await InsightNotifications.schedule(fresh, now: today)
            for id in sent { preferences.notifiedInsights[id] = today }
        }
    }

    private static func isQuiet(_ since: Date?, today: Date) -> Bool {
        guard let since else { return false }
        return Calendar.current.dateComponents([.day], from: since, to: today).day ?? 0 < insightQuietDays
    }
}
