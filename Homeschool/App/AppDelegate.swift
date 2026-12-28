import UIKit
import UserNotifications

/// Receives the push token, decides which notifications show while the app is open, and opens the right screen on a tap.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    // MARK: - Push token

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Task { await PushService.save(deviceToken) }
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        AppLog.failed("Registering for push notifications", error, in: .push)
    }

    // MARK: - Showing and opening notifications

    /// While the app is open only the server's notifications show, and not the ones for messages: chats update live.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification)
        async -> UNNotificationPresentationOptions {
        let info = notification.request.content.userInfo
        let isFromServer = info["learnook"] != nil
        let isMessage = info["kind"] as? String == "message"
        return isFromServer && !isMessage ? [.banner, .sound, .list] : []
    }

    /// The server puts a link into each notification, such as `learnook://chat/<id>`.
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard let link = response.notification.request.content.userInfo["url"] as? String,
              let url = URL(string: link) else { return }
        await MainActor.run { UIApplication.shared.open(url) }
    }
}
