import SwiftUI

/// Drags the lists into a new order, removes some, or adds a preset back. Nothing changes until the tick is tapped.
struct ReorderListsSheet: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    /// The lists in their new order, without "All", which always stays first.
    @State private var lists: [ChatLabel] = []

    /// Built-in lists that are not in the bar.
    private var otherPresets: [ChatLabel] {
        ChatLabel.builtIns.filter { preset in
            preset.id != ChatLabel.allID && !lists.contains { $0.id == preset.id }
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Your lists") {
                    ForEach(lists) { list in
                        let isFavourites = list.id == ChatLabel.favourites.id
                        row(for: list, isPreset: list.isBuiltIn && !isFavourites) {
                            if !isFavourites { removeButton(for: list) }
                        }
                    }
                    .onMove { lists.move(fromOffsets: $0, toOffset: $1) }
                }
                if !otherPresets.isEmpty {
                    Section("Available presets") {
                        ForEach(otherPresets) { preset in
                            row(for: preset, isPreset: true) { addButton(for: preset) }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Reorder lists")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel("Cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        state.chats.applyBar(lists)
                        dismiss()
                    } label: { Image(systemName: "checkmark") }
                        .accessibilityLabel("Save")
                }
            }
            .onAppear { lists = state.chats.labels.filter { $0.id != ChatLabel.allID } }
        }
        .presentationDetents([.large])
    }

    private func row(for list: ChatLabel, isPreset: Bool, @ViewBuilder button: () -> some View) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(list.name)
                    .scaledFont(18, maxScale: 1.3)
                    .foregroundStyle(Theme.ink)
                if isPreset {
                    Text("Preset")
                        .scaledFont(14, maxScale: 1.3)
                        .foregroundStyle(Theme.secondary)
                }
            }
            Spacer()
            button()
        }
        .padding(.vertical, 4)
    }

    private func removeButton(for list: ChatLabel) -> some View {
        Button { lists.removeAll { $0.id == list.id } } label: {
            Image(systemName: "trash")
                .foregroundStyle(Theme.secondary)
                .padding(8)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("Remove \(list.name)")
    }

    private func addButton(for preset: ChatLabel) -> some View {
        Button { lists.append(preset) } label: {
            Text("Add")
                .scaledFont(16, weight: .semibold, maxScale: 1.3)
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 20)
                .frame(height: 38)
                .background(Capsule().fill(Theme.lavender))
        }
        .buttonStyle(.borderless)
    }
}
