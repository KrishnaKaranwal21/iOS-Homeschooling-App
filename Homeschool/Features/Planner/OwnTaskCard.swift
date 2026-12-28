import SwiftUI

/// The title and subject of a task the parent thinks up.
struct OwnTaskCard: View {
    @Binding var title: String
    @Binding var subject: String
    let subjects: [String]
    let level: String

    var body: some View {
        TaskHeadingCard(heading: "ACTIVITY", spacing: 10) {
            // While the title is empty, the subject's first topic shows as an example. The field starts with one line
            // and grows with the title, so the cursor sits on the same line as the example.
            TextField(TaskIdeas.titles(for: subject, level: level).first ?? "", text: $title, axis: .vertical)
                .scaledFont(28, weight: .bold, maxScale: 1.2)
                .lineLimit(1...4)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel("Activity name")
            TaskSubjectMenu(subjects: subjects, selection: $subject, symbol: symbol)
        }
    }

    private var symbol: String {
        switch subject.lowercased() {
        case "coding", "computer skills": "chevron.left.forwardslash.chevron.right"
        case "maths": "function"
        case "science": "flask"
        case "art & craft": "paintpalette"
        default: "book"
        }
    }
}
