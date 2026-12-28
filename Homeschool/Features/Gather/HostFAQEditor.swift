import SwiftUI

/// The last part of the form for hosting an event: up to five questions with the host's own answers.
struct HostFAQEditor: View {
    @Binding var faqs: [EventFAQ]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Questions and answers").cardTitle()
            Text("Optional. Answer what families usually ask, such as what to bring.").caption()

            ForEach($faqs) { $faq in
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        TextField("Question", text: $faq.question)
                            .scaledFont(16, weight: .medium, maxScale: 1.3)
                        Button(role: .destructive) {
                            faqs.removeAll { $0.id == faq.id }
                        } label: {
                            Image(systemName: "trash").foregroundStyle(Color.red)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Remove this question")
                    }
                    TextField("Answer", text: $faq.answer, axis: .vertical)
                        .lineLimit(2...5)
                        .scaledFont(15, maxScale: 1.3)
                }
                .gatherField()
            }

            if faqs.count < 5 {
                Button { faqs.append(EventFAQ(question: "", answer: "")) } label: {
                    Label("Add a question", systemImage: "plus.circle.fill")
                        .scaledFont(16, weight: .semibold, maxScale: 1.2)
                        .foregroundStyle(Theme.tabSelected)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
