import SwiftUI

// MARK: - ProfilePage

/// The pages of the profile. `hub` is the main one, with a button for each of the others.
enum ProfilePage {
    case hub, parent, children, notifications, privacy, help, about, account

    var title: String {
        switch self {
        case .hub: "Profile"
        case .parent: "Your profile"
        case .children: "Children"
        case .notifications: "Notifications"
        case .privacy: "Privacy"
        case .help: "Help"
        case .about: "About"
        case .account: "Account"
        }
    }
}

// MARK: - ProfileView

/// One page of the family's profile, with its heading and the floating back button.
struct ProfileView: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    var page = ProfilePage.hub
    @State private var showLocationPicker = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Room for the floating back button. There is no bar across the top.
                Color.clear.frame(height: 46)
                if page != .hub {
                    Text(page.title)
                        .scaledFont(32, weight: .bold, maxScale: 1.2)
                        .tracking(-0.8)
                        .foregroundStyle(Theme.ink)
                        .accessibilityAddTraits(.isHeader)
                }
                pageContent
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .scrollTitleBar(page.title)
        .background(Theme.background)
        .overlay(alignment: .topLeading) { backButton }
        // No navigation bar at all: the page has its own heading and a floating back button.
        .navigationBarBackButtonHidden(true)
        .toolbarVisibility(.hidden, for: .navigationBar)
        // The tab bar (Home, Progress, Gather ...) is hidden here too, so Profile has the whole screen.
        .toolbarVisibility(.hidden, for: .tabBar)
        .sheet(isPresented: $showLocationPicker) {
            LocationPickerSheet(allowsWorld: false, selection: state.homeLocation,
                                home: state.homeLocation) { state.homeLocation = $0 }
        }
        .onChange(of: state.locationService.status) { _, status in
            // Without access to the location, the switch goes back off and the family chooses a city.
            guard status == .denied, state.usesLiveLocation else { return }
            state.usesLiveLocation = false
            showLocationPicker = true
        }
    }

    @ViewBuilder
    private var pageContent: some View {
        switch page {
        case .hub: ProfileHub()
        case .parent: ParentPage()
        case .children: ChildrenPage()
        case .notifications: NotificationsPage()
        case .privacy: PrivacyPage(showLocationPicker: $showLocationPicker)
        case .help: HelpPage()
        case .about: AboutPage()
        case .account: AccountPage()
        }
    }

    /// Just a round back button floating over the page. It has no bar behind it.
    private var backButton: some View {
        Button { dismiss() } label: {
            Image(systemName: "chevron.left").accessibilityHidden(true)
                .scaledFont(17, weight: .semibold)
                .foregroundStyle(Theme.ink)
                .frame(width: 44, height: 44)
                .gatherGlass(in: Circle(), tint: Theme.lilac.opacity(0.25))
        }
        .buttonStyle(.plain)
        .padding(.leading, 20)
        .padding(.top, 4)
        .accessibilityLabel("Back")
    }
}

#Preview("Profile") {
    ProfileView()
        .environment(AppState())
}
