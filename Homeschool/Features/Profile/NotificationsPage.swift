import SwiftUI
import UserNotifications

/// Which notifications the family gets.
struct NotificationsPage: View {
    @Environment(AppState.self) private var state
    @Environment(\.openURL) private var openURL
    /// What the family allowed in iOS.
    @State private var permission: UNAuthorizationStatus = .notDetermined

    var body: some View {
        @Bindable var preferences = state.preferences
        ProfileCard(symbol: "bell", title: "Notifications") {
            VStack(spacing: 12) {
                permissionRow
                SettingsToggle(title: "Chat messages", symbol: "bubble.left", isOn: $preferences.notifyChats)
                ProfileDivider()
                SettingsToggle(title: "Connection requests", symbol: "person.badge.plus", isOn: $preferences.notifyCommunity)
                ProfileDivider()
                SettingsToggle(title: "Gathering reminders", detail: "One hour before registered or saved events.",
                               symbol: "calendar", isOn: $preferences.notifyGatherings)
                ProfileDivider()
                SettingsToggle(title: "Learning alerts", detail: "When a child keeps skipping a subject or a day, slows down, or finds a subject hard, and a short summary on Sunday evening.",
                               symbol: "lightbulb", isOn: $preferences.notifyLearningAlerts)
            }
        }
        .task { await refresh() }
        .onChange(of: preferences.notifyLearningAlerts) { state.syncInsightNotifications() }
    }

    /// Only shown while iOS doesn't allow notifications yet.
    @ViewBuilder
    private var permissionRow: some View {
        switch permission {
        case .denied:
            ProfileButtonRow(symbol: "bell.slash", title: "Turned off in iOS", value: "Open Settings") {
                openURL(AppInfo.settingsURL)
            }
            ProfileDivider()
        case .notDetermined:
            ProfileButtonRow(symbol: "bell.badge", title: "Allow notifications", value: "Turn on") {
                Task {
                    await AppNotifications.requestAuthorization()
                    await refresh()
                }
            }
            ProfileDivider()
        default:
            EmptyView()
        }
    }

    private func refresh() async {
        permission = await AppNotifications.authorizationStatus()
        state.syncGatheringReminders()
    }
}
