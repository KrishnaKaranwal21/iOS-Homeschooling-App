import Foundation
import Supabase
import UIKit
import UserNotifications

/// Push notifications from the server (new messages, connection requests, bookings and questions), so they arrive
/// while the app is closed. The phone's push token is saved for the signed-in parent; the server's `push` function
/// sends through Apple's push service.
enum PushService {
    /// Debug builds get tokens from Apple's sandbox; App Store and TestFlight builds from production.
    static var environment: String {
        #if DEBUG
        "development"
        #else
        "production"
        #endif
    }

    static let tokenKey = "push.deviceToken"

    /// Asks once for permission (after sign-in), then registers with Apple. The token arrives in the app delegate.
    @MainActor
    static func register() async {
        guard AuthService.currentUserID != nil else { return }
        let center = UNUserNotificationCenter.current()
        var status = await center.notificationSettings().authorizationStatus
        if status == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
            status = await center.notificationSettings().authorizationStatus
        }
        guard status == .authorized || status == .provisional || status == .ephemeral else { return }
        UIApplication.shared.registerForRemoteNotifications()
    }

    static func hex(_ token: Data) -> String { token.map { String(format: "%02x", $0) }.joined() }

    static func save(_ token: Data) async {
        let value = hex(token)
        UserDefaults.standard.set(value, forKey: tokenKey)
        guard let client = Backend.client, AuthService.currentUserID != nil else { return }
        do {
            try await client.rpc("save_device_token", params: ["token": value, "environment": environment]).execute()
        } catch {
            print("Learnook push: saving the device token failed: \(error)")
        }
    }

    /// On sign-out this phone stops getting the parent's notifications.
    static func forget() async {
        guard let client = Backend.client, let token = UserDefaults.standard.string(forKey: tokenKey) else { return }
        _ = try? await client.from("device_tokens").delete().eq("token", value: token).execute()
    }
}

/// Receives the push token, shows server notifications while the app is open, and opens the right screen on a tap.
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Task { await PushService.save(deviceToken) }
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("Learnook push: registration failed: \(error)")
    }

    /// While the app is open: chats update live, so only other server notifications show as a banner.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification)
        async -> UNNotificationPresentationOptions {
        let info = notification.request.content.userInfo
        guard info["learnook"] != nil else { return [] }      // the app's own reminders keep their old behaviour
        return (info["kind"] as? String) == "message" ? [] : [.banner, .sound, .list]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard let link = response.notification.request.content.userInfo["url"] as? String,
              let url = URL(string: link) else { return }
        await MainActor.run { _ = UIApplication.shared.open(url) }
    }
}
