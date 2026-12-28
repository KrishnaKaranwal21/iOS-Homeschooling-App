import SwiftUI

/// Requests from other parents to accept or decline, requests this family sent, and other news.
struct NotificationsView: View {
    @Environment(AppState.self) private var state
    @Environment(\.openTab) private var openTab

    var body: some View {
        let sentRequests = state.communityParents.filter { state.connection(with: $0) == .requested }
        let items = state.visibleNotifications
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Notifications").pageTitle()
                    Text("Tap one to see what it is about.").pageSubtitle()
                }
                if !sentRequests.isEmpty {
                    heading("Requests you sent")
                    ForEach(sentRequests) { parent in
                        framed(NotificationCard(item: AppNotification(
                            symbol: "paperplane", title: "Request sent to \(parent.name)",
                            detail: "You can chat once \(parent.firstName) accepts.", time: "Just now")))
                    }
                }
                heading("Recent")
                if items.isEmpty { Text("You’re all caught up.").rowDetail() }
                ForEach(items) { row(for: $0) }
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollNavigationTitle("Notifications")
        .background(Theme.background)
        .navigationBarTitleDisplayMode(.inline)
        .animation(.snappy, value: items.count)
    }

    private func heading(_ title: String) -> some View {
        Text(title)
            .sectionTitle()
            .padding(.top, 4)
    }

    private func framed(_ content: some View) -> some View {
        content
            .padding(14)
            .lilacCard(cornerRadius: 28)
    }

    @ViewBuilder
    private func row(for item: AppNotification) -> some View {
        if case .connectionRequest(let parentID) = item.action,
           let parent = state.communityParents.first(where: { $0.id == parentID }) {
            framed(request(item, from: parent))
        } else {
            Button {
                state.markRead(item.id)
                state.open(item.action, openTab: openTab)
            } label: {
                framed(NotificationCard(item: item))
            }
            .buttonStyle(.plain)
            .disabled(item.action == .none)
        }
    }

    /// Someone wants to connect: their card opens their profile, with Accept and Decline under it.
    private func request(_ item: AppNotification, from parent: Parent) -> some View {
        VStack(spacing: 12) {
            NavigationLink(value: parent) { NotificationCard(item: item) }
                .simultaneousGesture(TapGesture().onEnded { state.markRead(item.id) })
            HStack(spacing: 10) {
                Button {
                    if let chatID = state.acceptRequest(from: parent.id) { state.openChat(chatID, openTab: openTab) }
                } label: {
                    answer("Accept", color: .white, fill: Theme.buttonFill)
                }
                Button { state.declineRequest(from: parent.id) } label: {
                    answer("Decline", color: Theme.ink, fill: Theme.chipFill)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func answer(_ title: String, color: Color, fill: Color) -> some View {
        Text(title)
            .scaledFont(15, weight: .semibold, maxScale: 1.25)
            .foregroundStyle(color)
            .frame(maxWidth: .infinity, minHeight: 42)
            .background(Capsule().fill(fill))
    }
}

#Preview("Notifications") {
    NotificationsView()
        .environment(AppState())
}
