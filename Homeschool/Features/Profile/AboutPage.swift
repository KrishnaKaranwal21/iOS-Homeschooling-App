import SwiftUI

/// The terms and the privacy policy.
struct AboutPage: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        ProfileCard(symbol: "info.circle", title: "About") {
            VStack(spacing: 12) {
                ProfileButtonRow(symbol: "doc.text", title: "Terms of Service") { openURL(AppInfo.termsURL) }
                ProfileDivider()
                ProfileButtonRow(symbol: "hand.raised", title: "Privacy Policy") { openURL(AppInfo.privacyURL) }
            }
        }
    }
}
