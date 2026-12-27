import SwiftUI

/// Makes a new list of chats, or changes the name and colour of one the parent made.
struct LabelEditorSheet: View {
    /// Nil for a new list.
    let editing: ChatLabel?

    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var colorIndex: Int

    init(editing: ChatLabel?) {
        self.editing = editing
        _name = State(initialValue: editing?.name ?? "")
        _colorIndex = State(initialValue: editing?.colorIndex ?? 0)
    }

    private var isNameTaken: Bool {
        state.chats.labels.contains {
            $0.id != editing?.id && $0.name.caseInsensitiveCompare(name.trimmed) == .orderedSame
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if editing == nil && !state.chats.removedBuiltIns.isEmpty { removedFilters }
                Section {
                    TextField("List name", text: $name)
                        .scaledFont(17, maxScale: 1.3)
                        .submitLabel(.done)
                    colors
                } header: {
                    Text(editing == nil ? "Create a list" : "Edit list")
                } footer: {
                    if isNameTaken {
                        Text("You already have a list with this name.").foregroundStyle(.red)
                    } else {
                        Text("Add chats to a list, then filter by it or send one message to everyone in it.")
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle(editing == nil ? "New list" : "Edit list")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(editing == nil ? "Create" : "Save", action: save)
                        .disabled(name.isBlank || isNameTaken)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    /// The built-in filters that were taken out of the bar. Tapping one puts it back.
    private var removedFilters: some View {
        Section("Add a filter") {
            ForEach(state.chats.removedBuiltIns) { filter in
                Button {
                    state.chats.addBuiltIn(filter)
                    dismiss()
                } label: {
                    Label(filter.name, systemImage: "plus.circle")
                        .foregroundStyle(Theme.ink)
                }
            }
        }
    }

    private var colors: some View {
        HStack(spacing: 12) {
            ForEach(ChatLabel.palette.indices, id: \.self) { index in
                Button { colorIndex = index } label: {
                    ListColorDot(color: ChatLabel.palette[index], size: 32)
                        .overlay {
                            if index == colorIndex {
                                Image(systemName: "checkmark")
                                    .scaledFont(13, weight: .bold)
                                    .foregroundStyle(Theme.ink)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Colour \(index + 1)")
                .accessibilityAddTraits(index == colorIndex ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
    }

    private func save() {
        if let editing {
            state.chats.updateLabel(editing.id, name: name, colorIndex: colorIndex)
        } else if let created = state.chats.addCustomLabel(name: name, colorIndex: colorIndex) {
            state.chats.selectedLabelID = created.id
        }
        dismiss()
    }
}
