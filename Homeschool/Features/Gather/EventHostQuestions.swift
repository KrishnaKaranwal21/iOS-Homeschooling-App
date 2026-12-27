import SwiftUI

// MARK: - EventHostQuestions

/// The questions families asked. The host answers them here and can add an answer to the public FAQs.
struct EventHostQuestions: View {
    let event: Event
    let onReport: (EventQuestion.ID) -> Void
    @Environment(AppState.self) private var state

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            heading.padding(.horizontal, 6)
            if event.questions.isEmpty {
                Text("No questions yet. When a family asks something, it shows up here and on your Gather page.")
                    .rowDetail()
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .lilacCard(cornerRadius: 24)
            } else {
                questions
                    .padding(.horizontal, 16)
                    .lilacCard(cornerRadius: 24)
            }
        }
    }

    private var heading: some View {
        HStack {
            Text("Questions from families").sectionTitle()
            if event.unansweredCount > 0 {
                Text("\(event.unansweredCount) waiting")
                    .scaledFont(13, weight: .semibold, maxScale: 1.2)
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Theme.pink))
            }
        }
    }

    private var questions: some View {
        let questions = event.sortedQuestions
        return VStack(spacing: 0) {
            ForEach(questions) { question in
                if question.id != questions.first?.id { CardDivider() }
                HostQuestionRow(question: question) { answer, addToFAQs in
                    state.answerQuestion(question.id, on: event.id, answer: answer, publish: addToFAQs)
                }
                .contextMenu {
                    // Reports go to the server, so the parent has to be signed in there.
                    if AuthService.currentUserID != nil {
                        Button("Report question", systemImage: "exclamationmark.bubble") { onReport(question.id) }
                    }
                }
            }
        }
    }
}

// MARK: - HostQuestionRow

/// One question, with the host's answer or a field to write it.
private struct HostQuestionRow: View {
    let question: EventQuestion
    let onAnswer: (_ answer: String, _ addToFAQs: Bool) -> Void

    @State private var answer = ""
    @State private var addToFAQs = true

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: question.isAnswered ? "checkmark.circle.fill" : "questionmark.bubble.fill")
                    .foregroundStyle(question.isAnswered ? Theme.tabSelected : Color(hex: 0xE5737A))
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 2) {
                    Text(question.text)
                        .rowTitle()
                        .multilineTextAlignment(.leading)
                    Text("\(question.asker) · \(question.date.formatted(.relative(presentation: .named)))")
                        .rowDetail()
                }
            }
            if let answer = question.answer {
                Text(answer)
                    .rowDetail()
                    .answerBox()
            } else {
                answerForm
            }
        }
        .padding(.vertical, 14)
    }

    @ViewBuilder private var answerForm: some View {
        TextField("Write your answer", text: $answer, axis: .vertical)
            .lineLimit(2...5)
            .formField()
        Toggle("Add to this event’s FAQs", isOn: $addToFAQs)
            .scaledFont(15, maxScale: 1.3)
            .tint(Theme.tabSelected)
        Button("Send answer") {
            if !answer.isBlank { onAnswer(answer, addToFAQs) }
        }
        .buttonStyle(.primaryHomeschool(isDimmed: answer.isBlank))
    }
}

extension View {
    /// The lilac box around the host's answer to a question.
    func answerBox() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(Theme.lilac, in: .rect(cornerRadius: 16))
    }
}
