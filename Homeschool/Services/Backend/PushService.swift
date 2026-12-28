import Foundation
import Supabase
import UIKit

/// Push notifications from the server (new messages, connection requests, bookings and questions), which also arrive
/// while the app is closed. The phone's push token is saved for the signed-in parent, and the server's `push` function
/// sends to it through Apple.
@MainActor enum PushService {
    private static let tokenKey = "push.deviceToken"

    /// Debug builds get tokens from Apple's sandbox; App Store and TestFlight builds from production.
    private static var environment: String {
        #if DEBUG
        "development"
        #else
        "production"
        #endif
    }

    /// Asks for permission the first time, then registers with Apple. The token arrives in `AppDelegate`.
    static func register() async {
        guard AuthService.currentUserID != nil else { return }
        if await AppNotifications.authorizationStatus() == .notDetermined {
            await AppNotifications.requestAuthorization()
        }
        guard await AppNotifications.isAllowed() else { return }
        UIApplication.shared.registerForRemoteNotifications()
    }

    static func save(_ token: Data) async {
        let token = token.hexText
        UserDefaults.standard.set(token, forKey: tokenKey)
        guard let client = Backend.client, AuthService.currentUserID != nil else { return }
        do {
            try await client.rpc("save_device_token", params: ["token": token, "environment": environment]).execute()
        } catch {
            AppLog.failed("Saving the push token", error, in: .push)
        }
    }

    /// On sign-out this phone stops getting the parent's notifications.
    static func forget() async {
        guard let client = Backend.client, let token = UserDefaults.standard.string(forKey: tokenKey) else { return }
        _ = try? await client.from("device_tokens").delete().eq("token", value: token).execute()
    }
}
