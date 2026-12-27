import SwiftUI

/// One chapter of a subject: its name and how much is done. Tapping it unfolds its topics.
struct SyllabusChapterCard: View {
    let chapter: SyllabusChapter
    let subject: SyllabusSubject
    let progress: SyllabusProgress
    let palette: SubjectCardPalette
    /// The topics to list, which is fewer than the chapter has while a filter is on.
    let topics: [SyllabusTopic]
    let isOpen: Bool
    let onTap: () -> Void
    let onToggleTopic: (SyllabusTopic) -> Void
    let onOpenTopic: (SyllabusTopic) -> Void

    private var doneCount: Int {
        chapter.topics.filter { progress.status(of: $0, subject: subject) == .completed }.count
    }

    /// "Done", "Ch 3" or "Area 2".
    private var numberText: String {
        if !chapter.topics.isEmpty && doneCount == chapter.topics.count { return "Done" }
        return "\(chapter.isArea ? "Area" : "Ch") \(chapter.number)"
    }

    /// The name of the module, or "Chapter" when there is none. Optional ones say so in front.
    private var kindText: String {
        var kind = chapter.isArea ? "Learning area" : "Chapter"
        if let module = chapter.module, !module.isEmpty { kind = module }
        return chapter.isOptional == true ? "Optional · \(kind)" : kind
    }

    var body: some View {
        VStack(spacing: 0) {
            Button(action: onTap) { heading }
                .buttonStyle(CardPressStyle())
                .accessibilityValue(isOpen ? "Expanded" : "Collapsed")
                .accessibilityHint(isOpen ? "Close chapter" : "Show topics")
            if isOpen {
                VStack(spacing: 8) {
                    ForEach(topics) { topic in
                        SyllabusTopicRow(topic: topic, ink: palette.ink, status: progress.status(of: topic, subject: subject),
                                         onToggle: { onToggleTopic(topic) }, onOpen: { onOpenTopic(topic) })
                    }
                }
                .padding(.horizontal, 10).padding(.bottom, 10)
            }
        }
        .foregroundStyle(Theme.ink)
        .background(Theme.field)
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .sensoryFeedback(.selection, trigger: isOpen)
    }

    private var heading: some View {
        HStack(spacing: 10) {
            Text(numberText)
                .scaledFont(14, weight: .medium, maxScale: 1.2)
                .lineLimit(1).minimumScaleFactor(0.6)
                .foregroundStyle(palette.ink)
                .padding(.horizontal, 10)
                .frame(minWidth: 62, minHeight: 32)
                .background(palette.paper, in: Capsule())
                .overlay(Capsule().strokeBorder(palette.ink.opacity(0.14), lineWidth: 0.8))
            VStack(alignment: .leading, spacing: 2) {
                Text(kindText.uppercased())
                    .scaledFont(9, weight: .medium, maxScale: 1.3)
                    .foregroundStyle(Theme.secondary)
                Text(chapter.title)
                    .scaledFont(15, weight: .semibold, maxScale: 1.25)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(doneCount) of \(chapter.topics.count) topics")
                    .scaledFont(11, maxScale: 1.2)
                    .foregroundStyle(Theme.secondary)
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.down")
                .scaledFont(14, weight: .semibold)
                .foregroundStyle(palette.ink)
                .rotationEffect(.degrees(isOpen ? 180 : 0))
                .frame(width: 32, height: 44)
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}
