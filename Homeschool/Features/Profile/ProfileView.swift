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

/// The family's profile. The main page is a small menu. Details live one tap away.
/// What other parents see on the community profile is edited here too.
struct ProfileView: View {
    @Environment(AppState.self) var state
    @Environment(\.dismiss) var dismiss

    struct EditTarget: Identifiable {
        let id = UUID()
        let child: Child
        let step: Int
        let singleStep: Bool
    }

    let page: ProfilePage

    init(page: ProfilePage = .hub) {
        self.page = page
    }

    @State var editTarget: EditTarget?
    @State var showAdd = false
    @State var showLocationPicker = false
    @State var showRename = false
    @State var renameID: Child.ID?
    @State var renameText = ""
    @State var showRemove = false
    @State var showCannotRemove = false
    @State var removeID: Child.ID?
    @State var removeName = ""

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
                switch page {
                case .hub:           ProfileHub()
                case .parent:        ParentPage()
                case .children:      childrenTab
                case .notifications: NotificationsPage()
                case .privacy:       PrivacyPage(showLocationPicker: $showLocationPicker)
                case .help:          HelpPage()
                case .about:         AboutPage()
                case .account:       AccountPage()
                }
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
        .fullScreenCover(item: $editTarget) { target in
            EditChildFlow(child: target.child, startStep: target.step, singleStep: target.singleStep)
        }
        .fullScreenCover(isPresented: $showAdd) { AddChildFlow() }
        .sheet(isPresented: $showLocationPicker) {
            LocationPickerSheet(allowsWorld: false, selection: state.homeLocation,
                                home: state.homeLocation) { state.homeLocation = $0 }
        }
        .alert("Edit name", isPresented: $showRename) {
            TextField("Name", text: $renameText)
                .textInputAutocapitalization(.words)
            Button("Cancel", role: .cancel) {}
            Button("Save") { saveName() }
        } message: {
            Text("A nickname is absolutely fine.")
        }
        .alert("Can't remove this child", isPresented: $showCannotRemove) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Add another child first. At least one child is needed.")
        }
        .alert("Remove \(removeName)?", isPresented: $showRemove) {
            Button("Remove", role: .destructive) {
                if let id = removeID { state.removeChild(id) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Their plan, subjects and progress will be deleted from this device. This can't be undone.")
        }
        .onChange(of: state.locationService.status) { _, status in
            // If location access was refused, the switch goes back off and a city is needed.
            if status == .denied, state.usesLiveLocation {
                state.usesLiveLocation = false
                showLocationPicker = true
            }
        }
    }

    /// Just a round back button floating over the page. It has no bar behind it.
    var backButton: some View {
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
