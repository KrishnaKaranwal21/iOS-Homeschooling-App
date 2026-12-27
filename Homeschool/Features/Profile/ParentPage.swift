import SwiftUI

/// "Your profile": the parent's details, and what other parents see.
struct ParentPage: View {
    @Environment(AppState.self) private var state
    @State private var showParentEdit = false

    private let bioLimit = 240
    private var bio: String { state.account?.bio ?? "" }
    private var lookingFor: [String] { state.account?.lookingFor ?? [] }

    var body: some View {
        VStack(spacing: 18) {
            detailsCard
            bioCard
            lookingForCard
            previewCard
        }
        .sheet(isPresented: $showParentEdit) { ParentEditSheet(account: state.account) }
    }

    private var detailsCard: some View {
        let mobile = state.account?.mobile ?? ""
        return ProfileCard(symbol: "person.crop.circle", title: "Your details") {
            VStack(spacing: 6) {
                ProfileButtonRow(symbol: "phone", title: "Mobile", value: mobile.isEmpty ? "Add a number" : mobile) {
                    showParentEdit = true
                }
                ProfileDivider()
                ProfileInfoRow(symbol: "envelope", title: "Email", value: state.account?.email ?? "Not set", showsChevron: false)
            }
        }
    }

    private var bioCard: some View {
        let text = Binding(get: { bio }, set: { state.updateCommunityProfile(bio: String($0.prefix(bioLimit))) })
        return ProfileCard(symbol: "text.quote", title: "A little about us", subtitle: "Shown on your community profile") {
            VStack(alignment: .trailing, spacing: 6) {
                TextField("Tell other families a little about you", text: text, axis: .vertical)
                    .lineLimit(3...8)
                    .scaledFont(16, maxScale: 1.3)
                    .foregroundStyle(Theme.ink)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.lilac, in: .rect(cornerRadius: 18))
                Text("\(bio.count)/\(bioLimit)")
                    .scaledFont(12, maxScale: 1.3)
                    .foregroundStyle(Theme.gatherText)
                    .padding(.trailing, 4)
            }
        }
    }

    private var lookingForCard: some View {
        ProfileCard(symbol: "person.2.wave.2", title: "Looking to connect for", subtitle: "Pick as many as you like") {
            FlowLayout(spacing: 8) {
                ForEach(CommunityOptions.lookingFor, id: \.self) { option in
                    SelectableChip(title: option, isOn: lookingFor.contains(option)) { toggle(option) }
                }
            }
        }
    }

    private func toggle(_ option: String) {
        var options = lookingFor
        if let index = options.firstIndex(of: option) { options.remove(at: index) } else { options.append(option) }
        state.updateCommunityProfile(lookingFor: options)
    }

    /// Opens the profile as another parent sees it.
    private var previewCard: some View {
        NavigationLink { ConnectView(parent: state.ownCommunityProfile, isPreview: true) } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("See how other parents see you")
                        .scaledFont(18, weight: .bold, maxScale: 1.2)
                        .foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.leading)
                    Text("Check what other families see.")
                        .scaledFont(14, maxScale: 1.3)
                        .foregroundStyle(Theme.ink.opacity(0.65))
                        .multilineTextAlignment(.leading)
                    Label("Preview", systemImage: "eye")
                        .scaledFont(14, weight: .semibold, maxScale: 1.2)
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 16)
                        .frame(height: 38)
                        .background(Capsule().fill(Theme.buttonFill))
                        .padding(.top, 4)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").accessibilityHidden(true)
                    .scaledFont(13, weight: .semibold)
                    .foregroundStyle(Theme.gatherText)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .lilacCard(Theme.lilac)
        }
        .buttonStyle(.plain)
    }
}
