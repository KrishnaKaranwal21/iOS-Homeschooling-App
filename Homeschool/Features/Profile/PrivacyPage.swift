import SwiftUI

/// Location, who can find the family, planning from the child's own learning, cloud backup and blocked chats.
struct PrivacyPage: View {
    @Environment(AppState.self) private var state
    @Binding var showLocationPicker: Bool

    private var isLocating: Bool { state.locationService.status == .locating }

    var body: some View {
        @Bindable var preferences = state.preferences
        ProfileCard(symbol: "lock", title: "Privacy") {
            VStack(spacing: 12) {
                SettingsToggle(title: "Use my live location", detail: "Keeps your area up to date automatically.",
                               symbol: "location.fill", isOn: usesLiveLocation)
                ProfileDivider()
                locationRow
                ProfileDivider()
                SettingsToggle(title: "Show my profile to other parents", detail: "Turn off to hide your profile and stop new connection requests.",
                               symbol: "person.crop.circle", isOn: $preferences.showProfile)
                ProfileDivider()
                SettingsToggle(title: "Smart planning", detail: "Plans the coming days from how each child really learns. This stays on this phone.",
                               symbol: "wand.and.stars", isOn: $preferences.smartPlanning)
                if preferences.smartPlanning {
                    ProfileDivider()
                    SettingsToggle(title: "Ask how it went", detail: "After a task is ticked, two quick questions about time and difficulty help plan the coming days.",
                                   symbol: "hand.thumbsup", isOn: $preferences.askAfterTicking)
                }
                ProfileDivider()
                moreRows
                Label("Other parents only see your area, never where you are.", systemImage: "checkmark.shield")
                    .scaledFont(13, maxScale: 1.3)
                    .foregroundStyle(Theme.gatherText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 4)
            }
        }
    }

    // MARK: - Location

    /// Turning this off asks for a city, because the app no longer knows where the family is.
    private var usesLiveLocation: Binding<Bool> {
        Binding(get: { state.usesLiveLocation }, set: { isOn in
            state.setLiveLocation(isOn)
            if !isOn { showLocationPicker = true }
        })
    }

    @ViewBuilder
    private var locationRow: some View {
        if state.usesLiveLocation {
            HStack {
                ProfileInfoRow(symbol: "mappin.and.ellipse", title: "Location",
                               value: isLocating ? "" : state.homeLocation.name, showsChevron: false)
                if isLocating { ProgressView() }
            }
        } else {
            ProfileButtonRow(symbol: "mappin.and.ellipse", title: "Select location", value: state.homeLocation.name) {
                showLocationPicker = true
            }
        }
    }

    // MARK: - Rows that open another page

    @ViewBuilder
    private var moreRows: some View {
        let blocked = state.chats.blockedThreads.count
        Group {
            NavigationLink { CloudBackupView() } label: {
                ProfileInfoRow(symbol: "icloud", title: "Cloud backup", value: state.cloudBackup.isSubscribed ? "On" : "Off")
            }
            ProfileDivider()
            NavigationLink { PilotView() } label: {
                ProfileInfoRow(symbol: "flask", title: "Learning pilot", value: state.pilot.enrollment == nil ? "Not joined" : "Joined")
            }
            ProfileDivider()
            NavigationLink { BlockedChatsView() } label: {
                ProfileInfoRow(symbol: "nosign", title: "Blocked chats", value: blocked == 0 ? "None" : "\(blocked)")
            }
        }
        .buttonStyle(.plain)
    }
}
