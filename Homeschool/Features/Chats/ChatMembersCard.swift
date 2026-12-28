import SwiftUI

/// The people in a group and a button to add more. Hold a person to take them out of the group.
struct ChatMembersCard: View {
    let thread: ChatThread
    let onAdd: () -> Void
    @Environment(AppState.self) private var state

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(thread.members.count + 1) members")
                .scaledFont(14, weight: .medium, maxScale: 1.2)
                .foregroundStyle(Theme.secondary)
                .padding(.horizontal, 6)
            ChatInfoCard {
                Button(action: onAdd) {
                    ChatInfoRow(symbol: "person.badge.plus", title: "Add members", showsChevron: false)
                }
                .buttonStyle(.plain)
                ChatInfoDivider()
                row(for: "You", isAdmin: true)
                ForEach(thread.members, id: \.self) { name in
                    ChatInfoDivider()
                    row(for: name, isAdmin: false)
                        .contextMenu {
                            Button("Remove from group", systemImage: "person.badge.minus", role: .destructive) {
                                state.chats.removeMember(name, from: thread.id)
                            }
                        }
                }
            }
        }
    }

    private func row(for name: String, isAdmin: Bool) -> some View {
        HStack(spacing: 12) {
            ProfileInitial(letter: name.firstLetter, size: 38, fontSize: 15)
            Text(name)
                .scaledFont(16, maxScale: 1.25)
                .foregroundStyle(Theme.ink)
            Spacer()
            if isAdmin {
                Text("Group admin")
                    .scaledFont(12, weight: .medium, maxScale: 1.2)
                    .foregroundStyle(Theme.tabSelected)
                    .padding(.horizontal, 10)
                    .frame(height: 24)
                    .background(Capsule().fill(Color(hex: 0xEFEDFB)))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}
