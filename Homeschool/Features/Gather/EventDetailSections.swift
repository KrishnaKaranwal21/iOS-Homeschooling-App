import SwiftUI
import MapKit
import PhotosUI
import EventKitUI

// MARK: - HostQuestionRow

/// One family question in the host's inbox: shows the question, and lets the host answer it.
struct HostQuestionRow: View {
    let question: EventQuestion
    let onAnswer: (_ answer: String, _ addToFAQs: Bool) -> Void

    @State private var answer = ""
    @State private var addToFAQs = true

    private var canSend: Bool { !answer.isBlank }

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

            if let reply = question.answer {
                Text(reply)
                    .rowDetail()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(Theme.lilac, in: .rect(cornerRadius: 16))
            } else {
                TextField("Write your answer", text: $answer, axis: .vertical)
                    .lineLimit(2...5)
                    .scaledFont(16, maxScale: 1.3)
                    .gatherField()

                Toggle("Add to this event’s FAQs", isOn: $addToFAQs)
                    .scaledFont(15, maxScale: 1.3)
                    .tint(Theme.tabSelected)

                Button("Send answer") {
                    guard canSend else { return }
                    onAnswer(answer, addToFAQs)
                }
                .buttonStyle(.primaryHomeschool(isDimmed: !canSend))
            }
        }
        .padding(.vertical, 14)
    }
}

// MARK: - EventAttendButtonStyle

struct EventAttendButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaledFont(17, weight: .semibold, maxScale: 1.25)
            .foregroundStyle(Color(hex: 0xFFFFFF))
            .frame(minWidth: 100, minHeight: 46).padding(.horizontal, 16)
            .background(LinearGradient(colors: [Color(hex: 0x2A2A2D), Color(hex: 0x1B1D1C)], startPoint: .top, endPoint: .bottom), in: Capsule())
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}
