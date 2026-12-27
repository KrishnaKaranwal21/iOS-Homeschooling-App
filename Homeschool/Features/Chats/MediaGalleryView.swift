import SwiftUI

/// All photos of a chat in a grid.
struct MediaGalleryView: View {
    let threadID: ChatThread.ID
    @Environment(AppState.self) private var state

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 3), count: 3)

    var body: some View {
        let messages = state.chats.thread(threadID)?.mediaMessages ?? []
        ScrollView {
            if messages.isEmpty {
                EmptyMessage(symbol: "photo.on.rectangle", title: "No media yet",
                             text: "Photos you share in this chat will appear here.")
                    .padding(.top, 120)
                    .padding(.horizontal, 40)
                    .frame(maxWidth: .infinity)
            } else {
                LazyVGrid(columns: columns, spacing: 3) {
                    ForEach(messages) { message in
                        if let photo = message.image {
                            Color.clear
                                .aspectRatio(1, contentMode: .fit)
                                .overlay { photo.image.resizable().scaledToFill() }
                                .clipped()
                                .accessibilityLabel("Photo")
                        }
                    }
                }
            }
        }
        .background(Theme.background)
        .navigationTitle("Media")
        .navigationBarTitleDisplayMode(.inline)
    }
}
