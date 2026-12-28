import SwiftUI

/// Ticks the chats that belong in a list.
struct AddChatsToListSheet: View {
    let labelID: String

    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if let list = state.chats.label(labelID) {
                    ForEach(state.chats.threads(for: .all)) { row(for: $0, in: list) }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("Add people or groups")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.large])
    }

    private func row(for chat: ChatThread, in list: ChatLabel) -> some View {
        let isIncluded = state.chats.matches(chat, label: list)
        return Button { state.chats.setMember(!isIncluded, threadID: chat.id, label: list) } label: {
            HStack(spacing: 14) {
                ChatAvatar(thread: chat, size: 44)
                Text(chat.title)
                    .scaledFont(17, maxScale: 1.3)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Spacer()
                SelectionCircle(isOn: isIncluded).font(.title3)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isIncluded ? .isSelected : [])
    }
}
