import Foundation
import UserNotifications

/// Local notifications for habit alerts (`LearningInsight`), sent to the parent in the evening, when there is time
/// to talk with the child. Nothing leaves the phone.
@MainActor enum InsightNotifications {
    private static let prefix = "learning-insight-"
    /// 7 pm.
    static let hour = 19

    /// Schedules each alert for the next 7 pm (tomorrow's once today's has passed) and returns the ids it scheduled.
    /// Nothing is scheduled without notification permission.
    static func schedule(_ insights: [LearningInsight], now: Date = .now) async -> [String] {
        let center = UNUserNotificationCenter.current()
        let status = await center.notificationSettings().authorizationStatus
        guard status == .authorized || status == .provisional || status == .ephemeral else { return [] }
        let pending = await center.pendingNotificationRequests()
        guard pending.count < 60 else { return [] }
        let calendar = Calendar.current
        let evening = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: now) ?? now
        let fireDate = evening > now ? evening : (calendar.date(byAdding: .day, value: 1, to: evening) ?? now)
        var sent: [String] = []
        for insight in insights.prefix(60 - pending.count) {
            let content = UNMutableNotificationContent()
            content.title = insight.title
            content.body = insight.message
            content.sound = .default
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
            let request = UNNotificationRequest(identifier: prefix + insight.id, content: content,
                                                trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false))
            if (try? await center.add(request)) != nil { sent.append(insight.id) }
        }
        return sent
    }

    static func cancelAll() async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(prefix) })
    }
}
