import SwiftUI

/// Chooses how long the messages of a chat are kept.
struct DisappearingMessagesView: View {
    let threadID: ChatThread.ID
    @Environment(AppState.self) private var state

    private static let options: [(title: String, seconds: TimeInterval?)] = [
        ("Off", nil), ("24 hours", 86_400), ("7 days", 7 * 86_400), ("90 days", 90 * 86_400)
    ]

    static func title(for seconds: TimeInterval?) -> String {
        options.first { $0.seconds == seconds }?.title ?? "Off"
    }

    var body: some View {
        let current = state.chats.thread(threadID)?.disappearAfter
        List {
            Section {
                ForEach(Self.options, id: \.title) { option in
                    let isSelected = option.seconds == current
                    Button { state.chats.setDisappearing(option.seconds, for: threadID) } label: {
                        HStack {
                            Text(option.title)
                                .foregroundStyle(Theme.ink)
                            Spacer()
                            if isSelected {
                                Image(systemName: "checkmark")
                                    .fontWeight(.semibold)
                                    .foregroundStyle(Theme.tabSelected)
                            }
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            } footer: {
                Text("New messages in this chat disappear after the time you choose. Starred messages are kept, and earlier messages are not affected.")
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle("Disappearing messages")
        .navigationBarTitleDisplayMode(.inline)
    }
}
