import SwiftUI

/// Chooses parents to add to a group.
struct AddMembersSheet: View {
    let threadID: ChatThread.ID
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @State private var selectedNames: Set<String> = []

    var body: some View {
        let members = state.chats.thread(threadID)?.members ?? []
        let candidates = state.communityParents.filter { !members.contains($0.name) }
        NavigationStack {
            List {
                if candidates.isEmpty {
                    Text("Everyone nearby is already in this group.")
                        .foregroundStyle(Theme.secondary)
                }
                ForEach(candidates) { parent in
                    Button { selectedNames.toggle(parent.name) } label: { row(for: parent) }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("Add members")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add", action: add).disabled(selectedNames.isEmpty)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func row(for parent: Parent) -> some View {
        HStack(spacing: 14) {
            ProfileInitial(letter: parent.name.prefix(2).uppercased(), size: 42, fontSize: 15)
            Text(parent.name).foregroundStyle(Theme.ink)
            Spacer()
            SelectionCircle(isOn: selectedNames.contains(parent.name)).scaledFont(22)
        }
    }

    private func add() {
        state.chats.addMembers(state.communityParents.map(\.name).filter(selectedNames.contains), to: threadID)
        dismiss()
    }
}
