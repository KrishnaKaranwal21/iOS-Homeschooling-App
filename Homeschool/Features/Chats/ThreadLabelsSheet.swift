import SwiftUI

/// Ticks the lists that one chat is in. A new list can be made here too.
struct ThreadLabelsSheet: View {
    let threadID: ChatThread.ID

    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @State private var newName = ""

    private var thread: ChatThread? { state.chats.thread(threadID) }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle(isOn: Binding(get: { thread?.isFavourite ?? false },
                                         set: { _ in state.chats.toggleFavourite(threadID) })) {
                        Label("Favourite", systemImage: "star")
                    }
                    .tint(Theme.tabSelected)
                }
                Section("Your lists") {
                    ForEach(state.chats.customLabels) { list in
                        row(for: list, isSelected: thread?.labelIDs.contains(list.id) ?? false)
                    }
                    HStack {
                        TextField("New list", text: $newName)
                            .submitLabel(.done)
                            .onSubmit(addList)
                        Button("Add", action: addList)
                            .disabled(newName.isBlank)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle(thread?.title ?? "Lists")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }

    private func row(for list: ChatLabel, isSelected: Bool) -> some View {
        Button { state.chats.toggleLabel(list.id, on: threadID) } label: {
            HStack(spacing: 12) {
                ListColorDot(color: list.color, size: 14)
                Text(list.name).foregroundStyle(Theme.ink)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .scaledFont(15, weight: .bold)
                        .foregroundStyle(Theme.tabSelected)
                }
            }
            .contentShape(Rectangle())
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// Makes the list, with the next colour, and puts this chat in it.
    private func addList() {
        let colorIndex = state.chats.customLabels.count % ChatLabel.palette.count
        guard let list = state.chats.addCustomLabel(name: newName, colorIndex: colorIndex) else { return }
        state.chats.toggleLabel(list.id, on: threadID)
        newName = ""
    }
}
