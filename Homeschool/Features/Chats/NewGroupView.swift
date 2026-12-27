import SwiftUI

/// Makes a group chat: its name and the parents in it.
struct NewGroupView: View {
    let onOpen: (ChatThread.ID) -> Void

    @Environment(AppState.self) private var state
    @State private var name = ""
    @State private var selectedNames: Set<String> = []

    var body: some View {
        List {
            Section {
                TextField("Group name", text: $name)
                    .scaledFont(17, maxScale: 1.3)
            }
            Section("Add members") {
                ForEach(state.communityParents) { parent in
                    row(for: parent, isSelected: selectedNames.contains(parent.name))
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle("New group")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Create", action: create)
                    .disabled(name.isBlank || selectedNames.isEmpty)
            }
        }
    }

    private func row(for parent: Parent, isSelected: Bool) -> some View {
        Button { selectedNames.toggle(parent.name) } label: {
            HStack(spacing: 14) {
                ProfileInitial(letter: parent.name.prefix(2).uppercased(), size: 42, fontSize: 15)
                Text(parent.name).rowTitle()
                Spacer()
                SelectionCircle(isOn: isSelected).scaledFont(22)
            }
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func create() {
        let members = state.communityParents.map(\.name).filter(selectedNames.contains)
        onOpen(state.chats.createGroup(title: name.trimmed, members: members))
    }
}
