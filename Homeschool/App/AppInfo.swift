import UIKit

/// The app's help and legal pages. They are placeholders: replace them before release.
enum AppInfo {
    static let helpURL = URL(string: "https://example.com/help")!
    static let supportURL = URL(string: "mailto:support@example.com?subject=Homeschool%20support")!
    static let termsURL = URL(string: "https://example.com/terms")!
    static let privacyURL = URL(string: "https://example.com/privacy")!
    static let shareURL = URL(string: "https://example.com/homeschool")!

    /// This app's page in the iOS Settings.
    static let settingsURL = URL(string: UIApplication.openSettingsURLString)!
}
