import SwiftUI

/// A parent in Community: who they are, what they like, and a button to connect. Tapping the card opens their profile.
struct ParentCard: View {
    let parent: Parent
    /// True for the parent who shares the most interests with the family.
    var isBestMatch = false

    @Environment(AppState.self) private var state
    @Environment(\.openTab) private var openTab
    @State private var confirmWithdraw = false

    var body: some View {
        // The button lies on top of the card, because the whole card is a button too.
        ZStack(alignment: .bottomTrailing) {
            NavigationLink { ConnectView(parent: parent) } label: { card }
                .buttonStyle(.plain)
            actionButton
                .padding([.trailing, .bottom], 16)
        }
        .confirmationDialog("Withdraw connection request?", isPresented: $confirmWithdraw, titleVisibility: .visible) {
            Button("Withdraw Request", role: .destructive) { state.withdrawRequest(to: parent) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Are you sure you want to withdraw your request to \(parent.name)?")
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 0) {
            nameAndPlace
                .padding(6)
            VStack(alignment: .leading, spacing: 12) {
                Text(parent.about)
                    .scaledFont(15, maxScale: 1.3)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                if !parent.interests.isEmpty { interests }
                if isBestMatch { bestMatchNote }
                ProfileDivider()
                    .padding(.horizontal, -10)
                    .padding(.top, 2)
                Text("View profile")
                    .scaledFont(14, weight: .semibold, maxScale: 1.25)
                    .foregroundStyle(Theme.gatherText)
                    .frame(minHeight: 44)   // as high as the button next to it
                    .padding(.top, 4)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .lilacCard(cornerRadius: 28)
        .contentShape(.rect(cornerRadius: 28))
    }

    private var nameAndPlace: some View {
        HStack(spacing: 14) {
            Text(parent.name.prefix(1))
                .font(.system(size: 28.8, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .frame(width: 72, height: 72)
                .background(Theme.surface, in: .circle)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                Text(parent.name)
                    .scaledFont(21, weight: .bold, maxScale: 1.3)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if !parent.place.isEmpty {
                    Label(parent.place, systemImage: "mappin.and.ellipse")
                        .scaledFont(13, maxScale: 1.3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .foregroundStyle(Theme.ink)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 104, alignment: .leading)
        .background(Theme.pink, in: .rect(cornerRadius: 24))
    }

    /// The first four interests. The ones the family has too come first, with a sparkle.
    private var interests: some View {
        let ours = state.familyInterests
        let shared = parent.interests.filter(ours.contains)
        let others = parent.interests.filter { !ours.contains($0) }
        let hiddenCount = parent.interests.count - 4
        return FlowLayout(spacing: 6) {
            ForEach((shared + others).prefix(4), id: \.self) { name in
                InfoChip(title: name, tint: Theme.chipFill, isCompact: true, symbol: ours.contains(name) ? "sparkles" : nil)
            }
            if hiddenCount > 0 { InfoChip(title: "+\(hiddenCount)", tint: Theme.chipFill, isCompact: true) }
        }
    }

    private var bestMatchNote: some View {
        Label {
            Text("Most in common").foregroundStyle(Theme.ink)
        } icon: {
            Image(systemName: "sparkles").foregroundStyle(Theme.gatherAccent)
        }
        .scaledFont(12, weight: .semibold, maxScale: 1.3)
        .padding(.top, 1)
    }

    // MARK: - The button

    @ViewBuilder
    private var actionButton: some View {
        switch state.connection(with: parent) {
        case .notAsked:
            capsuleButton(Text("Connect"), color: Theme.buttonText, fill: Theme.buttonFill) { state.sendRequest(to: parent) }
        case .requested:
            capsuleButton(Text("Requested"), color: Theme.gatherText, fill: Theme.chipFill) { confirmWithdraw = true }
        case .connected:
            capsuleButton(Label("Message", systemImage: "bubble.left"), inset: 20, color: Theme.ink, fill: Theme.lavender) {
                state.openChat(state.chats.startChat(with: parent), openTab: openTab)
            }
        }
    }

    private func capsuleButton(_ title: some View, inset: CGFloat = 22, color: Color, fill: Color,
                               action: @escaping () -> Void) -> some View {
        Button(action: action) {
            title
                .scaledFont(15, weight: .semibold, maxScale: 1.25)
                .foregroundStyle(color)
                .padding(.horizontal, inset)
                .frame(minWidth: 104, minHeight: 44)
                .background(Capsule().fill(fill))
        }
        .buttonStyle(.plain)
    }
}
