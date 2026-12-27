import SwiftUI

/// A searchable list of one subject's chapters and topics, used when adding a task from the syllabus.
struct SyllabusTopicPicker: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    let subject: SyllabusSubject
    let childID: Child.ID
    let selectedID: String?
    let onSelect: (SyllabusTopic) -> Void
    @State private var query = ""

    var body: some View {
        let progress = SyllabusProgress(plans: state.learningPlans(for: childID))
        let chapters = subject.chapters.filter { !matchingTopics(in: $0).isEmpty }
        NavigationStack {
            List {
                ForEach(chapters) { chapter in
                    Section {
                        ForEach(matchingTopics(in: chapter)) { topic in
                            Button { onSelect(topic) } label: {
                                row(for: topic, status: progress.status(of: topic, subject: subject))
                            }
                        }
                    } header: {
                        Text(chapter.numberedTitle + (chapter.isOptional == true ? " (optional)" : ""))
                            .textCase(nil)
                    }
                }
            }
            .searchable(text: $query, prompt: "Search topics")
            .overlay {
                if !query.isEmpty && chapters.isEmpty { ContentUnavailableView.search(text: query) }
            }
            .navigationTitle(subject.name).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }

    private func matchingTopics(in chapter: SyllabusChapter) -> [SyllabusTopic] {
        let text = query.trimmed
        return text.isEmpty ? chapter.topics : chapter.topics.filter { $0.title.localizedCaseInsensitiveContains(text) }
    }

    private func row(for topic: SyllabusTopic, status: SyllabusTopicStatus) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(topic.title).foregroundStyle(Theme.ink).multilineTextAlignment(.leading)
                if status != .notStarted {
                    Text(status.rawValue).font(.caption)
                        .foregroundStyle(status == .completed ? Theme.doneText : Theme.accent)
                }
            }
            Spacer(minLength: 0)
            if topic.id == selectedID {
                Image(systemName: "checkmark").font(.body.weight(.semibold)).foregroundStyle(Theme.accent)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(topic.id == selectedID ? .isSelected : [])
    }
}
