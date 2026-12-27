import Foundation

/// Notifications for habit alerts (`LearningInsight`) and the weekly summary. They reach the parent in the evening,
/// when there is time to talk with the child.
@MainActor enum InsightNotifications {
    private static let prefix = "learning-insight-"

    /// Schedules the alerts for the next 7 pm: tomorrow's once today's has passed. Returns the ids of the ones it scheduled.
    static func schedule(_ insights: [LearningInsight], now: Date = .now) async -> [String] {
        guard await AppNotifications.isAllowed() else { return [] }
        let calendar = Calendar.current
        let thisEvening = calendar.date(bySettingHour: 19, minute: 0, second: 0, of: now) ?? now
        let nextEvening = thisEvening > now ? thisEvening : calendar.adding(days: 1, to: thisEvening)
        // iOS keeps 64 notifications for an app. A few stay free for the other reminders.
        let room = max(0, 60 - (await AppNotifications.scheduledCount()))
        var scheduledIDs: [String] = []
        for insight in insights.prefix(room) {
            let isScheduled = await AppNotifications.schedule(
                id: prefix + insight.id, title: insight.title, body: insight.message, at: nextEvening)
            if isScheduled { scheduledIDs.append(insight.id) }
        }
        return scheduledIDs
    }

    /// Schedules each summary for 6 pm on the Sunday of its week, or in a minute when that has passed. Returns the ids of
    /// the ones it scheduled.
    static func scheduleSummaries(_ summaries: [WeeklySummary], now: Date = .now) async -> [String] {
        guard !summaries.isEmpty, await AppNotifications.isAllowed() else { return [] }
        let calendar = Calendar.current
        var scheduledIDs: [String] = []
        for summary in summaries {
            let sunday = calendar.adding(days: 6, to: summary.weekStart)
            let evening = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: sunday) ?? now
            let isScheduled = await AppNotifications.schedule(
                id: prefix + summary.id, title: summary.title, body: summary.lines.joined(separator: " "),
                at: evening > now ? evening : now.addingTimeInterval(60))
            if isScheduled { scheduledIDs.append(summary.id) }
        }
        return scheduledIDs
    }

    static func cancelAll() async {
        await AppNotifications.removeAll(withPrefix: prefix)
    }
}
