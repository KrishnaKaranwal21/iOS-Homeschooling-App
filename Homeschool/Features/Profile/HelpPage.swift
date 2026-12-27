import SwiftUI

/// Support, sharing the app and changing its language.
struct HelpPage: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        ProfileCard(symbol: "questionmark.circle", title: "Help") {
            VStack(spacing: 12) {
                ProfileButtonRow(symbol: "book", title: "Help centre") { openURL(AppInfo.helpURL) }
                ProfileDivider()
                ProfileButtonRow(symbol: "envelope", title: "Contact support") { openURL(AppInfo.supportURL) }
                ProfileDivider()
                ShareLink(item: AppInfo.shareURL,
                          message: Text("Homeschool helps families plan learning and meet other homeschoolers.")) {
                    ProfileInfoRow(symbol: "square.and.arrow.up", title: "Share the app")
                }
                .buttonStyle(.plain)
                ProfileDivider()
                ProfileButtonRow(symbol: "globe", title: "Language", value: "iOS Settings") { openURL(AppInfo.settingsURL) }
            }
        }
    }
}
