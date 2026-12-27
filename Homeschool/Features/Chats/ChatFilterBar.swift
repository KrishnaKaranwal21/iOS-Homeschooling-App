import SwiftUI

/// The lists above the chats. Tap one to see only its chats, hold it to mute, edit or write to everyone in it.
struct ChatFilterBar: View {
    @Binding var sheet: ChatsSheet?
    @Binding var openListID: String?
    @Environment(AppState.self) private var state

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(state.chats.labels) { chip(for: $0) }
                addButton
            }
            .padding(.horizontal, 18)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -18)
    }

    private func chip(for list: ChatLabel) -> some View {
        let isSelected = state.chats.selectedLabelID == list.id
        return Button { state.chats.selectedLabelID = list.id } label: {
            HStack(spacing: 6) {
                if !list.isBuiltIn { ListColorDot(color: list.color, size: 10) }
                if list.id == ChatLabel.favourites.id { Image(systemName: "star.fill").scaledFont(11) }
                Text(list.name)
                    .scaledFont(15, weight: isSelected ? .semibold : .regular, maxScale: 1.2)
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? Theme.ink : Theme.secondary)
            .padding(.horizontal, 16)
            .frame(height: 36)
            .background(Capsule().fill(isSelected ? Theme.lavender : Theme.field))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .contextMenu { menu(for: list) }
    }

    @ViewBuilder
    private func menu(for list: ChatLabel) -> some View {
        if list.id != ChatLabel.allID {
            let isMuted = state.chats.isMuted(list)
            Button(isMuted ? "Unmute" : "Mute", systemImage: isMuted ? "bell" : "bell.slash") {
                state.chats.setMuted(!isMuted, for: list)
            }
        }
        if list.canBeManaged {
            Button("Edit", systemImage: "pencil") { openListID = list.id }
            Button("Send to everyone here", systemImage: "paperplane") { sheet = .sendToAll(in: list) }
        }
        Divider()
        Button("Reorder lists", systemImage: "line.3.horizontal") { sheet = .reorderLists }
    }

    private var addButton: some View {
        Button { sheet = .newList } label: {
            Image(systemName: "plus")
                .scaledFont(16, weight: .medium)
                .foregroundStyle(Theme.secondary)
                .frame(width: 46, height: 36)
                .background(Capsule().fill(Theme.field))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add a list")
    }
}
