import SwiftUI

/// Ask the host a question. The question and its answer stay on the event's page, not in Chats.
struct ContactHostSheet: View {
    let event: Event

    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @State private var message = ""

    private let suggestions = [
        "What should we bring?",
        "Can my younger child join?",
        "Is there parking nearby?",
        "Is there a waiting list?"
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    hostRow
                    Text("Quick questions").sectionTitle()
                    suggestionChips
                    Text("Your message").sectionTitle().padding(.top, 4)
                    TextField("Write your question", text: $message, axis: .vertical)
                        .lineLimit(3...6)
                        .scaledFont(17, maxScale: 1.3)
                        .gatherField()
                    Text("Your question and the host’s answer show on this event’s page. We’ll let you know when they reply.")
                        .caption()
                    Button("Send question", action: send)
                        .buttonStyle(.primaryHomeschool(isDimmed: message.isBlank))
                }
                .padding(24)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.background)
            .navigationTitle("Ask the host")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .presentationDetents([.large])
    }

    private var hostRow: some View {
        HStack(spacing: 12) {
            Text(event.host.firstLetter)
                .scaledFont(18, weight: .bold, maxScale: 1.15)
                .foregroundStyle(Theme.ink)
                .frame(width: 48, height: 48)
                .background(Circle().fill(Theme.lavender))
            VStack(alignment: .leading, spacing: 2) {
                Text(event.host).rowTitle()
                Text("About “\(event.title)”").rowDetail().lineLimit(1)
            }
        }
    }

    private var suggestionChips: some View {
        FlowLayout(spacing: 8) {
            ForEach(suggestions, id: \.self) { suggestion in
                Button { message = suggestion } label: {
                    Text(suggestion)
                        .scaledFont(14, weight: .medium, maxScale: 1.2)
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 14)
                        .frame(height: 34)
                        .background(Capsule().fill(Theme.field))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func send() {
        guard !message.isBlank else { return }
        state.askHost(of: event.id, text: message)
        dismiss()
    }
}
