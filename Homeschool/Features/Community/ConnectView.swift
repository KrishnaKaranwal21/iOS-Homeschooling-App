import SwiftUI

/// A parent's community profile. It uses the same hero and cards as the family's own Profile.
/// The Connect button stays at the bottom while the page scrolls.
struct ConnectView: View {
    @Environment(AppState.self) private var state
    let parent: Parent
    /// True when a parent looks at their own profile from Profile. There is nothing to connect to.
    var isPreview = false
    /// True when opened from a chat with this parent. The Message button would only lead back to the chat.
    var hidesConnectBar = false

    @Environment(\.openTab) private var openTab
    @Environment(\.dismiss) private var dismiss
    @State private var showReport = false
    @State private var confirmBlock = false
    /// Real parents (on the server) can be reported and blocked; sample parents can't.
    private var isReal: Bool { AuthService.currentUserID != nil && !isPreview }
    private var requested: Bool { state.requestedParents.contains(parent.id) }
    private var connected: Bool { state.connectedParents.contains(parent.id) }

    private var myInterests: Set<String> {
        state.children.reduce(into: Set<String>()) { $0.formUnion($1.interests) }
    }

    private var sharedInterests: [String] { parent.interests.filter { myInterests.contains($0) } }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                if isPreview { previewBanner }

                ProfileHero(initial: String(parent.name.prefix(1)).uppercased(),
                            photoName: parent.photoName,
                            title: parent.name,
                            chips: heroChips)

                ProfileCard(symbol: "text.quote", title: "A little about us") {
                    Text(introText)
                        .scaledFont(17, maxScale: 1.3)
                        .foregroundStyle(Theme.gatherText)
                        .lineSpacing(4)
                }

                if !parent.children.isEmpty { meetCard }

                // Interests belong to each child (shown on their tile). Only when none are given per child is one
                // combined list shown.
                if !parent.interests.isEmpty && parent.children.allSatisfy({ $0.interests.isEmpty }) {
                    interestsCard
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
            if isReal {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Report \(parent.firstName)", systemImage: "exclamationmark.bubble") { showReport = true }
                        Button("Block \(parent.firstName)", systemImage: "nosign", role: .destructive) { confirmBlock = true }
                    } label: {
                        Image(systemName: "ellipsis.circle").accessibilityLabel("More")
                    }
                }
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

    // MARK: Pieces

    private var previewBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "eye")
                .foregroundStyle(Theme.gatherAccent)
            Text(state.preferences.showProfile ? "This is how other parents see your profile." : "Your profile is hidden. Only you can see this preview.")
                .scaledFont(14, weight: .medium, maxScale: 1.3)
                .foregroundStyle(Theme.ink)
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(Theme.lilac, in: .rect(cornerRadius: 18))
    }

    private var heroChips: [ProfileHeroChip] {
        var chips: [ProfileHeroChip] = []
        // Only the area, never a distance.
        if !parent.place.isEmpty {
            chips.append(ProfileHeroChip(symbol: "mappin.and.ellipse", text: parent.place))
        }
        if !isPreview, !sharedInterests.isEmpty {
            chips.append(ProfileHeroChip(symbol: "sparkles",
                                         text: sharedInterests.count == 1 ? "1 shared interest" : "\(sharedInterests.count) shared interests"))
        }
        if parent.children.count > 0 {
            chips.append(ProfileHeroChip(symbol: "person.2.fill",
                                         text: parent.children.count == 1 ? "1 child" : "\(parent.children.count) children"))
        }
        return chips
    }

    private var introText: String {
        let text = parent.bio.isEmpty ? parent.about : parent.bio
        return text.isEmpty ? "No introduction yet." : "“\(text)”"
    }

    private var meetCard: some View {
        let names = parent.children.map(\.name).joined(separator: " & ")
        return ProfileCard(symbol: "face.smiling", title: "Meet \(names)") {
            VStack(spacing: 10) {
                ForEach(Array(parent.children.enumerated()), id: \.offset) { _, child in
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 14) {
                            Text(String(child.name.prefix(1)).uppercased())
                                .scaledFont(20, weight: .bold)
                                .foregroundStyle(Theme.ink)
                                .frame(width: 48, height: 48)
                                .background(Circle().fill(Theme.surface))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(child.name)
                                    .scaledFont(17, weight: .semibold, maxScale: 1.25)
                                    .foregroundStyle(Theme.ink)
                                Text(detail(for: child))
                                    .scaledFont(14, maxScale: 1.3)
                                    .foregroundStyle(Theme.gatherText)
                            }
                            Spacer(minLength: 0)
                        }

                        if !child.interests.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("\(child.name)’s interests")
                                    .scaledFont(13, weight: .semibold, maxScale: 1.25)
                                    .foregroundStyle(Theme.gatherText)
                                FlowLayout(spacing: 6) {
                                    ForEach(child.interests, id: \.self) { name in
                                        InfoChip(title: name,tint: Theme.chipFill, isCompact: true,
                                                 symbol: !isPreview && myInterests.contains(name) ? "sparkles" : nil)
                                    }
                                }
                            }
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.pink, in: .rect(cornerRadius: 18))
                    .accessibilityElement(children: .combine)
                }

                if hasSharedInterest {
                    sharedLegend
                        .padding(.horizontal, 4)
                }
            }
        }
    }

    /// Explains the sparkle on a chip.
    private var sharedLegend: some View {
        HStack(spacing: 6) {
            Image(systemName: "sparkles")
                .scaledFont(12, weight: .semibold)
            Text("Also one of your family’s interests")
        }
        .scaledFont(13, maxScale: 1.3)
        .foregroundStyle(Theme.gatherText)
    }

    /// True when at least one interest shown on this page is also one of yours.
    private var hasSharedInterest: Bool {
        guard !isPreview else { return false }
        let shown = parent.children.flatMap(\.interests) + parent.interests
        return shown.contains { myInterests.contains($0) }
    }

    private func detail(for child: ParentChild) -> String {
        [child.age > 0 ? "\(child.age) years old" : "", child.level]
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }

    private var interestsCard: some View {
        let shared = isPreview ? [] : sharedInterests
        return ProfileCard(symbol: "sparkles",
                           title: isPreview ? "Interests" : (shared.isEmpty ? "Their interests" : "Interests we share"),
                           subtitle: shared.isEmpty ? nil : "\(shared.count) in common") {
            VStack(alignment: .leading, spacing: 12) {
                FlowLayout(spacing: 8) {
                    ForEach(parent.interests, id: \.self) { name in
                        InfoChip(title: name, symbol: shared.contains(name) ? "sparkles" : nil)
                    }
                }
                if !shared.isEmpty { sharedLegend }
            }
        }
    }

    private var connectBar: some View {
        VStack(spacing: 10) {
            Button(connected ? "Message \(parent.firstName)" : (requested ? "Request sent" : "Connect")) {
                if connected {
                    state.chats.pendingOpenID = state.chats.startChat(with: parent)
                    openTab(.chats)
                } else {
                    state.sendRequest(to: parent)
                }
            }
            .buttonStyle(.primaryHomeschool(isDimmed: requested && !connected))
            .disabled(requested && !connected)

            Text(connected
                 ? "You’re connected with \(parent.firstName)."
                 : (requested
                    ? "Request sent. You can chat once \(parent.firstName) accepts."
                    : "Send a connection request. Chat once \(parent.firstName) accepts."))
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

/// The optional introduction uses the original Community request flow.
struct CommunityRequestSheet: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    let parent: Parent
    @State private var note = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    HStack(spacing: 14) {
                        ParentAvatar(parent: parent, size: 64)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Say hello to \(parent.firstName)").sectionTitle()
                            Text("A small introduction can start a lovely connection.").rowDetail()
                        }
                    }
                    ProfileCard(symbol: "text.bubble", title: "Your introduction", subtitle: "Optional · up to 300 characters") {
                        TextField("What would your family like to connect for?", text: $note, axis: .vertical)
                            .lineLimit(3...5)
                            .onChange(of: note) { _, value in note = String(value.prefix(300)) }
                        Text("\(note.count)/300").font(.caption).foregroundStyle(Theme.secondary)
                    }
                    Text("You can start chatting once \(parent.firstName) accepts your request.")
                        .font(.footnote).foregroundStyle(Theme.secondary)
                }.padding(24)
            }
            .safeAreaInset(edge: .bottom) {
                Button("Send request") {
                    if state.sendRequest(to: parent, note: note) { dismiss() }
                }
                .buttonStyle(.primaryHomeschool)
                .padding(.horizontal, 24).padding(.vertical, 12).background(.bar)
            }
            .background(Theme.background)
            .navigationTitle("Connect").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
