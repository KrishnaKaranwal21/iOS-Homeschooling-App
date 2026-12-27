import SwiftUI

/// The questions this parent asked the host, with the answers.
struct EventMyQuestions: View {
    let questions: [EventQuestion]
    let host: String
    let onAskHost: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Your questions")
                .sectionTitle()
                .padding(.horizontal, 6)

            VStack(spacing: 0) {
                ForEach(questions) { question in
                    if question.id != questions.first?.id { CardDivider() }
                    row(question)
                }
            }
            .padding(.horizontal, 16)
            .lilacCard(cornerRadius: 24)

            Button(action: onAskHost) {
                Label("Ask the host", systemImage: "bubble.left.and.text.bubble.right")
                    .scaledFont(15, weight: .semibold, maxScale: 1.2)
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 18)
                    .frame(height: 44)
                    .background(Capsule().fill(Theme.lavender))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 6)
        }
    }

    private func row(_ question: EventQuestion) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "bubble.left.fill")
                    .foregroundStyle(Theme.tabSelected)
                    .padding(.top, 3)
                Text(question.text)
                    .rowTitle()
                    .multilineTextAlignment(.leading)
            }
            if let answer = question.answer {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Answer from \(host)")
                        .scaledFont(13, weight: .semibold, maxScale: 1.25)
                        .foregroundStyle(Theme.tabSelected)
                    Text(answer).rowDetail()
                }
                .answerBox()
            } else {
                Label("Waiting for \(host) to reply", systemImage: "clock")
                    .scaledFont(13, maxScale: 1.3)
                    .foregroundStyle(Theme.gatherText)
            }
        }
        .padding(.vertical, 14)
    }
}
