import SwiftUI

/// The main Profile page: who is signed in, what is still missing, and a button for each other page.
struct ProfileHub: View {
    @Environment(AppState.self) private var state
    @State private var showParentEdit = false
    @State private var showChildren = false

    var body: some View {
        VStack(spacing: 18) {
            ExamBanner()
            parentCard
            missingDetailsCard
            menuCard {
                menuRow(.parent, symbol: "person.crop.circle", detail: "Details and what other parents see")
                ProfileDivider()
                menuRow(.children, symbol: "person.2", detail: state.children.map(\.displayName).joined(separator: ", "))
            }
            menuCard {
                menuRow(.notifications, symbol: "bell", detail: "Chats, requests and reminders")
                ProfileDivider()
                menuRow(.privacy, symbol: "lock", detail: "Location and who can find you")
            }
            menuCard {
                menuRow(.help, symbol: "questionmark.circle", detail: "Support and sharing")
                ProfileDivider()
                menuRow(.about, symbol: "info.circle", detail: "Terms and privacy policy")
            }
            menuCard {
                menuRow(.account, symbol: "person.crop.circle.badge.checkmark", detail: "Switch, add or sign out")
            }
        }
        .buttonStyle(.plain)
        .navigationDestination(isPresented: $showChildren) { ProfileView(page: .children) }
        .sheet(isPresented: $showParentEdit) { ParentEditSheet(account: state.account) }
    }

    // MARK: - Who is signed in

    private var parentCard: some View {
        HStack(spacing: 16) {
            ProfileInitial(letter: state.account?.initial ?? "P", size: 68, fontSize: 30)
            VStack(alignment: .leading, spacing: 3) {
                Text(state.parentName)
                    .scaledFont(22, weight: .bold, maxScale: 1.2)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(state.account?.email ?? "")
                    .scaledFont(14, maxScale: 1.3)
                    .foregroundStyle(Theme.gatherText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 8)
            Button { showParentEdit = true } label: {
                Image(systemName: "pencil")
                    .scaledFont(15, weight: .semibold)
                    .foregroundStyle(Theme.ink)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Theme.chipFill))
            }
            .accessibilityLabel("Edit your name and mobile number")
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lilacCard(cornerRadius: 28)
    }

    // MARK: - What is still missing

    /// How far the profile is filled in, and what is still missing. Gone once everything is there.
    @ViewBuilder
    private var missingDetailsCard: some View {
        let missing = state.missingProfileItems
        if !missing.isEmpty {
            // The parent has two details, each child three.
            let total = 2 + 3 * max(state.children.count, 1)
            let done = max(0, total - missing.count)
            ProfileCard(symbol: "checkmark.seal", title: "Finish your profile", subtitle: "\(done) of \(total) steps done") {
                VStack(alignment: .leading, spacing: 14) {
                    ProgressView(value: Double(done), total: Double(total))
                        .tint(Theme.tabSelected)
                    FlowLayout(spacing: 8) {
                        ForEach(missing, id: \.self) { InfoChip(title: $0, tint: Theme.chipFill, isCompact: true) }
                    }
                    Button {
                        if state.missingParentDetails.isEmpty { showChildren = true } else { showParentEdit = true }
                    } label: {
                        Text("Add missing details")
                            .scaledFont(15, weight: .semibold, maxScale: 1.25)
                            .foregroundStyle(Theme.ink)
                            .frame(maxWidth: .infinity, minHeight: 46)
                            .background(Capsule().fill(Theme.lavender))
                    }
                    Text("These are needed before you can host an event.")
                        .scaledFont(13, maxScale: 1.3)
                        .foregroundStyle(Theme.gatherText)
                }
            }
        }
    }

    // MARK: - Menu

    private func menuCard(@ViewBuilder rows: () -> some View) -> some View {
        VStack(spacing: 0) { rows() }
            .padding(.horizontal, 18)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .lilacCard()
    }

    private func menuRow(_ page: ProfilePage, symbol: String, detail: String) -> some View {
        NavigationLink { ProfileView(page: page) } label: {
            HStack(spacing: 14) {
                IconTile(symbol: symbol, size: 40, fontSize: 16, cornerRadius: 12)
                VStack(alignment: .leading, spacing: 2) {
                    Text(page.title)
                        .scaledFont(17, weight: .semibold, maxScale: 1.25)
                        .foregroundStyle(Theme.ink)
                    Text(detail)
                        .scaledFont(13, maxScale: 1.3)
                        .foregroundStyle(Theme.gatherText)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                RowChevron()
            }
            .padding(.vertical, 12)
            .contentShape(.rect)
        }
    }
}
