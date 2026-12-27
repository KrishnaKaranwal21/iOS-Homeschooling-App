import SwiftUI

/// The parents this family is connected with.
struct MyConnectionsView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let parents = state.communityParents.filter { state.connection(with: $0) == .connected }
        ScrollView {
            LazyVStack(spacing: 16) {
                if parents.isEmpty {
                    ContentUnavailableView("No Connections Yet", systemImage: "person.2",
                                           description: Text("Your connected families will appear here."))
                } else {
                    ForEach(parents) { ParentCard(parent: $0) }
                }
            }
            .padding(.horizontal, TabPageLayout.horizontalInset)
            .padding(.vertical, 16)
        }
        .background(Theme.background)
        .navigationTitle("My connections")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview("My connections") {
    MyConnectionsView()
        .environment(AppState())
}
