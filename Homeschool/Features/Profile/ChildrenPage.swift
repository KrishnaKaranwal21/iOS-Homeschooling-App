import SwiftUI

/// A card for each child, and a button to add another one.
struct ChildrenPage: View {
    @Environment(AppState.self) private var state
    @State private var showAddChild = false

    var body: some View {
        VStack(spacing: 18) {
            ForEach(state.children) { ChildProfileCard(child: $0) }
            addButton
        }
        .fullScreenCover(isPresented: $showAddChild) { AddChildFlow() }
    }

    private var addButton: some View {
        Button { showAddChild = true } label: {
            HStack(spacing: 10) {
                Image(systemName: "plus")
                    .scaledFont(16, weight: .semibold)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(Theme.lavender))
                Text("Add a child")
                    .scaledFont(17, weight: .semibold, maxScale: 1.25)
            }
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 68)
            .background {
                RoundedRectangle(cornerRadius: 26)
                    .strokeBorder(Theme.lilacBorder, style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
            }
            .contentShape(.rect(cornerRadius: 26))
        }
        .buttonStyle(.plain)
    }
}
