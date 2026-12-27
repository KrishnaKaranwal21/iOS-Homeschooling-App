import SwiftUI

/// Starts a chat: a new group, an invitation, or one of the parents, listed from A to Z.
struct NewChatSheet: View {
    let onOpen: (ChatThread.ID) -> Void

    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""

    /// The parents that match the search, under the first letter of their name.
    private var sections: [(letter: String, parents: [Parent])] {
        let parents = state.communityParents
            .filter { searchText.isEmpty || $0.name.localizedCaseInsensitiveContains(searchText) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        return Dictionary(grouping: parents, by: \.name.firstLetter)
            .sorted { $0.key < $1.key }
            .map { ($0.key, $0.value) }
    }

    var body: some View {
        let sections = sections
        NavigationStack {
            List {
                Group {
                    if searchText.isEmpty { otherWays }
                    if sections.isEmpty {
                        Text("No parents found for “\(searchText)”").rowDetail()
                    }
                    ForEach(sections, id: \.letter) { section in
                        Section {
                            ForEach(section.parents) { parent in
                                Button { onOpen(state.chats.startChat(with: parent)) } label: { row(for: parent) }
                            }
                        } header: {
                            Text(section.letter)
                                .scaledFont(14, weight: .semibold, maxScale: 1.2)
                                .foregroundStyle(Theme.secondary)
                        }
                    }
                }
                .listRowBackground(Color.clear)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("New chat")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search parents")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }

    /// Above the parents: make a group, or invite someone who doesn't have the app yet.
    private var otherWays: some View {
        Section {
            NavigationLink { NewGroupView(onOpen: onOpen) } label: {
                actionRow("New group", symbol: "person.3.fill")
            }
            ShareLink(item: "Join me on Homeschool to meet families near you.") {
                actionRow("Invite parents", symbol: "square.and.arrow.up")
            }
        }
    }

    private func actionRow(_ title: String, symbol: String) -> some View {
        HStack(spacing: 14) {
            RoundRowIcon(symbol: symbol).scaledFont(18, weight: .semibold)
            Text(title).rowTitle()
        }
        .padding(.vertical, 2)
    }

    private func row(for parent: Parent) -> some View {
        HStack(spacing: 14) {
            ProfileInitial(letter: parent.name.prefix(2).uppercased(), size: 48, fontSize: 16)
            VStack(alignment: .leading, spacing: 2) {
                Text(parent.name).rowTitle()
                if !parent.place.isEmpty {
                    Text(parent.place)
                        .rowDetail()
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
    }
}
