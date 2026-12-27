import SwiftUI

/// A parent's community profile, made of the same cards as the family's own Profile. The Connect button stays at the
/// bottom while the page scrolls.
struct ConnectView: View {
    let parent: Parent
    /// True when a parent looks at their own profile from Profile. There is nothing to connect to.
    var isPreview = false
    /// True when opened from a chat with this parent. The Message button would only lead back to the chat.
    var hidesConnectBar = false

    @Environment(AppState.self) private var state
    @Environment(\.openTab) private var openTab
    @Environment(\.dismiss) private var dismiss
    @State private var showReport = false
    @State private var confirmBlock = false

    /// Only real parents, who are on the server, can be reported and blocked.
    private var canReport: Bool { AuthService.currentUserID != nil && !isPreview }

    var body: some View {
        // In the preview there is no other family to share an interest with.
        let familyInterests = isPreview ? [] : state.familyInterests
        ScrollView {
            VStack(spacing: 18) {
                if isPreview { previewNote }
                ProfileHero(name: parent.name, chips: facts(familyInterests: familyInterests))
                ProfileCard(symbol: "text.quote", title: "A little about us") {
                    Text(introduction)
                        .scaledFont(17, maxScale: 1.3)
                        .foregroundStyle(Theme.gatherText)
                        .lineSpacing(4)
                }
                if !parent.children.isEmpty { childrenCard(familyInterests: familyInterests) }
                // Interests are shown on each child. Only when no child has any, the parent's own list is shown.
                if !parent.interests.isEmpty && parent.children.allSatisfy(\.interests.isEmpty) {
                    interestsCard(familyInterests: familyInterests)
                }
                if !parent.lookingFor.isEmpty {
                    ProfileCard(symbol: "person.2.wave.2", title: "Looking to connect for") {
                        FlowLayout(spacing: 8) {
                            ForEach(parent.lookingFor, id: \.self) { InfoChip(title: $0) }
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollNavigationTitle(parent.name)
        .background(Theme.background)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !isPreview && !hidesConnectBar { connectBar }
        }
        .toolbar {
            if canReport {
                ToolbarItem(placement: .topBarTrailing) { moreMenu }
            }
        }
        .reportDialog(isPresented: $showReport, subject: parent.firstName, target: .profile, id: parent.id)
        .confirmationDialog("Block \(parent.firstName)?", isPresented: $confirmBlock, titleVisibility: .visible) {
            Button("Block", role: .destructive) {
                state.block(parent)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You won’t see each other in Community or Gather, and neither of you can message the other.")
        }
    }

    private var moreMenu: some View {
        Menu {
            Button("Report \(parent.firstName)", systemImage: "exclamationmark.bubble") { showReport = true }
            Button("Block \(parent.firstName)", systemImage: "nosign", role: .destructive) { confirmBlock = true }
        } label: {
            Image(systemName: "ellipsis.circle").accessibilityLabel("More")
        }
    }

    // MARK: - Cards

    private var previewNote: some View {
        HStack(spacing: 10) {
            Image(systemName: "eye")
                .foregroundStyle(Theme.gatherAccent)
            Text(state.preferences.showProfile ? "This is how other parents see your profile."
                                               : "Your profile is hidden. Only you can see this preview.")
                .scaledFont(14, weight: .medium, maxScale: 1.3)
                .foregroundStyle(Theme.ink)
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(Theme.lilac, in: .rect(cornerRadius: 18))
    }

    /// The small facts under the name. Of the place only the area, never a distance.
    private func facts(familyInterests: Set<String>) -> [ProfileHeroChip] {
        let sharedCount = parent.interests.count(where: familyInterests.contains)
        let childCount = parent.children.count
        var facts: [ProfileHeroChip] = []
        if !parent.place.isEmpty { facts.append(ProfileHeroChip(symbol: "mappin.and.ellipse", text: parent.place)) }
        if sharedCount > 0 {
            facts.append(ProfileHeroChip(symbol: "sparkles", text: sharedCount == 1 ? "1 shared interest" : "\(sharedCount) shared interests"))
        }
        if childCount > 0 {
            facts.append(ProfileHeroChip(symbol: "person.2.fill", text: childCount == 1 ? "1 child" : "\(childCount) children"))
        }
        return facts
    }

    private var introduction: String {
        let text = parent.bio.isEmpty ? parent.about : parent.bio
        return text.isEmpty ? "No introduction yet." : "“\(text)”"
    }

    private func childrenCard(familyInterests: Set<String>) -> some View {
        let shownInterests = parent.children.flatMap(\.interests) + parent.interests
        return ProfileCard(symbol: "face.smiling", title: "Meet \(parent.children.map(\.name).joined(separator: " & "))") {
            VStack(spacing: 10) {
                ForEach(Array(parent.children.enumerated()), id: \.offset) { _, child in
                    ParentChildTile(child: child, familyInterests: familyInterests)
                }
                if !familyInterests.isDisjoint(with: shownInterests) {
                    sparkleNote
                        .padding(.horizontal, 4)
                }
            }
        }
    }

    private func interestsCard(familyInterests: Set<String>) -> some View {
        let sharedCount = parent.interests.count(where: familyInterests.contains)
        return ProfileCard(symbol: "sparkles", title: sharedCount == 0 ? "Their interests" : "Interests we share",
                           subtitle: sharedCount == 0 ? nil : "\(sharedCount) in common") {
            VStack(alignment: .leading, spacing: 12) {
                FlowLayout(spacing: 8) {
                    ForEach(parent.interests, id: \.self) { name in
                        InfoChip(title: name, symbol: familyInterests.contains(name) ? "sparkles" : nil)
                    }
                }
                if sharedCount > 0 { sparkleNote }
            }
        }
    }

    /// Explains the sparkle in front of an interest.
    private var sparkleNote: some View {
        HStack(spacing: 6) {
            Image(systemName: "sparkles")
                .scaledFont(12, weight: .semibold)
            Text("Also one of your family’s interests")
        }
        .scaledFont(13, maxScale: 1.3)
        .foregroundStyle(Theme.gatherText)
    }

    // MARK: - Connecting

    private var connectBar: some View {
        let connection = state.connection(with: parent)
        let name = parent.firstName
        let texts: (button: String, detail: String) = switch connection {
        case .notAsked: ("Connect", "Send a connection request. Chat once \(name) accepts.")
        case .requested: ("Request sent", "Request sent. You can chat once \(name) accepts.")
        case .connected: ("Message \(name)", "You’re connected with \(name).")
        }
        return VStack(spacing: 10) {
            Button(texts.button) {
                if connection == .connected {
                    state.openChat(state.chats.startChat(with: parent), openTab: openTab)
                } else {
                    state.sendRequest(to: parent)
                }
            }
            .buttonStyle(.primaryHomeschool(isDimmed: connection == .requested))
            .disabled(connection == .requested)
            Text(texts.detail)
                .scaledFont(14, maxScale: 1.3)
                .foregroundStyle(Theme.gatherText)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 24)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(.bar)
    }
}
