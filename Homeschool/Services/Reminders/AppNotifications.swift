import Foundation
import UserNotifications

/// What all reminders share: asking for permission, scheduling a notification and taking scheduled ones back.
/// iOS shows them itself when it is time, so nothing leaves the phone.
@MainActor enum AppNotifications {
    private static var center: UNUserNotificationCenter { .current() }

    // MARK: - Permission

    static func authorizationStatus() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    static func isAllowed() async -> Bool {
        let status = await authorizationStatus()
        return status == .authorized || status == .provisional || status == .ephemeral
    }

    /// Asks the parent, which iOS does only once. Returns whether notifications are allowed.
    @discardableResult
    static func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    // MARK: - Scheduled notifications

    static func scheduledCount() async -> Int {
        await center.pendingNotificationRequests().count
    }

    /// Schedules a notification with a sound, exact to the minute. Returns whether iOS accepted it.
    @discardableResult
    static func schedule(id: String, title: String, body: String, at date: Date) async -> Bool {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let minute = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: minute, repeats: false)
        do {
            try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            return true
        } catch {
            return false
        }
    }

    /// Takes back the scheduled notifications whose id starts with `prefix`. Returns how many new ones fit, because iOS
    /// keeps at most 64 for an app.
    @discardableResult
    static func removeAll(withPrefix prefix: String) async -> Int {
        let ids = await center.pendingNotificationRequests().map(\.identifier)
        let removed = ids.filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: removed)
        return max(0, 64 - (ids.count - removed.count))
    }
}
