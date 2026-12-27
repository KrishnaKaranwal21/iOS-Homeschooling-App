import SwiftUI

/// The topic of a new task, taken from the child's syllabus.
struct SyllabusTopicCard: View {
    let subject: SyllabusSubject
    let topicID: SyllabusTopic.ID?
    /// Every subject that has topics to choose from.
    let subjects: [SyllabusSubject]
    let onChooseSubject: (String) -> Void
    let onChooseTopic: () -> Void

    private var topic: SyllabusTopic? { subject.topics.first { $0.id == topicID } }

    var body: some View {
        TaskHeadingCard(heading: "SYLLABUS TOPIC", spacing: 12) {
            TaskSubjectMenu(subjects: subjects.map(\.name),
                            selection: Binding(get: { subject.name }, set: onChooseSubject),
                            symbol: SubjectCardPalette.symbol(for: subject.name))
            Button(action: onChooseTopic) {
                HStack(spacing: 10) {
                    topicText
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.up.chevron.down").accessibilityHidden(true)
                        .scaledFont(14, weight: .semibold)
                        .foregroundStyle(WeekStyle.secondary)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.surface, in: .rect(cornerRadius: 12))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(topic.map { "Topic, \($0.title)" } ?? "Choose a topic")
        }
    }

    private var topicText: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let topic {
                if let chapter = subject.chapters.first(where: { $0.topics.contains(topic) }) {
                    Text(chapter.title)
                        .scaledFont(12, weight: .medium, maxScale: 1.25)
                        .foregroundStyle(WeekStyle.secondary).lineLimit(1)
                }
                Text(topic.title)
                    .scaledFont(24, weight: .bold, maxScale: 1.2)
                    .multilineTextAlignment(.leading)
            } else {
                Text("Choose a topic")
                    .scaledFont(24, weight: .bold, maxScale: 1.2)
                    .foregroundStyle(WeekStyle.secondary.opacity(0.7))
            }
        }
    }
}
