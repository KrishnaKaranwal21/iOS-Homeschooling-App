import SwiftUI

/// One subject's syllabus: how much is done, the question papers, and every chapter with its topics.
struct SyllabusSubjectView: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let subject: SyllabusSubject
    let childID: Child.ID
    /// Picks the subject's colours, the same as on the page before.
    let paletteIndex: Int

    /// Nil shows every topic.
    @State private var filter: SyllabusTopicStatus?
    @State private var openChapterIDs: Set<String> = []
    @State private var openTopic: SyllabusTopic?
    @State private var tickFeedback = 0

    private var palette: SubjectCardPalette { .at(paletteIndex) }
    private var progress: SyllabusProgress { SyllabusProgress(plans: state.learningPlans(for: childID)) }
    private var motion: Animation { reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.4, dampingFraction: 0.83) }

    // MARK: - Page

    var body: some View {
        let progress = progress
        ScrollView {
            VStack(spacing: 0) {
                hero(progress: progress)
                    .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 26)
                VStack(alignment: .leading, spacing: 16) {
                    if let papers = subject.papers, !papers.isEmpty {
                        SyllabusPapersCard(papers: papers, ink: palette.ink, motion: motion)
                    }
                    if subject.hasOutline {
                        filterBar
                        chapterList(progress: progress)
                    } else {
                        noOutlineNote
                    }
                }
                .padding(.horizontal, 18).padding(.top, 24).padding(.bottom, 28)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fadingSheet()
                .padding(.horizontal, 10)
            }
            .frame(maxWidth: 650)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .scrollNavigationTitle(subject.name)
        .background(palette.paper.ignoresSafeArea())
        .navigationTitle("").navigationBarTitleDisplayMode(.inline)
        .toolbarVisibility(.visible, for: .navigationBar)
        .onAppear(perform: openMatchingChapters)
        .onChange(of: filter) { _, _ in openMatchingChapters() }
        .sheet(item: $openTopic) { topic in
            SyllabusTopicSheet(topic: topic, subject: subject, childID: childID, paletteIndex: paletteIndex)
        }
        .sensoryFeedback(.success, trigger: tickFeedback)
        .onChange(of: state.child.id) { _, id in if id != childID { dismiss() } }
    }

    // MARK: - Top of the page

    private func hero(progress: SyllabusProgress) -> some View {
        let doneCount = progress.count(.completed, in: subject)
        let plannedCount = progress.count(.planned, in: subject)
        return VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 12) {
                    Image(systemName: SubjectCardPalette.symbol(for: subject.name))
                        .scaledFont(20, weight: .semibold).foregroundStyle(palette.ink)
                        .frame(width: 46, height: 46)
                        .background(Theme.surface.opacity(0.85), in: .rect(cornerRadius: 14))
                        .rotationEffect(.degrees(reduceMotion ? 0 : -6))
                    Text(subject.name).pageTitle()
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text([Curriculum.displayName(for: subject.level), subject.code].compactMap(\.self).joined(separator: " · "))
                        .scaledFont(15, weight: .medium, maxScale: 1.25)
                        .foregroundStyle(palette.ink)
                }
                Spacer(minLength: 0)
                if subject.hasOutline { ring(doneCount: doneCount) }
            }
            FlowLayout(spacing: 8) {
                if subject.hasOutline {
                    pill("\(doneCount) of \(subject.topics.count) explored", symbol: "checkmark.seal.fill")
                    if plannedCount > 0 { pill("\(plannedCount) this week", symbol: "calendar") }
                } else {
                    pill("Official materials", symbol: "book.closed.fill")
                }
                if let url = URL(string: subject.sourceURL) {
                    Link(destination: url) {
                        pillText("NIOS source", symbol: "arrow.up.right")
                            .gatherGlass(in: Capsule(), tint: palette.ink.opacity(0.12))
                    }
                }
            }
        }
    }

    private func pill(_ text: String, symbol: String) -> some View {
        pillText(text, symbol: symbol)
            .background(Theme.surface.opacity(0.7), in: .capsule)
    }

    private func pillText(_ text: String, symbol: String) -> some View {
        Label(text, systemImage: symbol)
            .scaledFont(12, weight: .semibold, maxScale: 1.25)
            .foregroundStyle(palette.ink)
            .padding(.horizontal, 12).padding(.vertical, 8)
    }

    /// A round sticker that fills as topics get done.
    private func ring(doneCount: Int) -> some View {
        let fraction = LearningProgress.fraction(doneCount, of: subject.topics.count)
        return ZStack {
            Circle().fill(Theme.surface.opacity(0.7))
            Circle().stroke(palette.ink.opacity(0.1), lineWidth: 6).padding(8)
            Circle().trim(from: 0, to: fraction)
                .stroke(palette.ink, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90)).padding(8)
            VStack(spacing: 0) {
                Text("\(Int((fraction * 100).rounded()))%")
                    .scaledFont(24, weight: .heavy, maxScale: 1.15)
                    .contentTransition(.numericText())
                Text("DONE").scaledFont(10, weight: .bold, maxScale: 1.15).tracking(0.8)
            }
            .foregroundStyle(palette.ink)
        }
        .frame(width: 100, height: 100)
        .rotationEffect(.degrees(reduceMotion ? 0 : 7))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(doneCount) of \(subject.topics.count) topics completed")
    }

    // MARK: - Chapters

    private var filterBar: some View {
        HStack(spacing: 6) {
            filterChip("All", status: nil)
            ForEach(SyllabusTopicStatus.allCases, id: \.self) { filterChip($0.rawValue, status: $0) }
            Spacer(minLength: 0)
        }
    }

    private func filterChip(_ title: String, status: SyllabusTopicStatus?) -> some View {
        let isSelected = filter == status
        return Button {
            withAnimation(motion) { filter = status }
        } label: {
            Text(title)
                .scaledFont(13, weight: .semibold, maxScale: 1.15)
                .lineLimit(1).minimumScaleFactor(0.75)
                .foregroundStyle(isSelected ? Theme.buttonText : palette.ink)
                .padding(.horizontal, 13).frame(height: 38)
                .background(isSelected ? palette.ink : palette.paper, in: .capsule)
        }
        .buttonStyle(CardPressStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: isSelected)
    }

    @ViewBuilder
    private func chapterList(progress: SyllabusProgress) -> some View {
        let chapters = subject.chapters.filter { !matchingTopics(in: $0, progress: progress).isEmpty }
        if chapters.isEmpty {
            ContentUnavailableView("Nothing here yet", systemImage: "line.3.horizontal.decrease",
                                   description: Text("Try a different filter."))
        } else {
            ForEach(chapters) { chapter in
                SyllabusChapterCard(chapter: chapter, subject: subject, progress: progress, palette: palette,
                                    topics: matchingTopics(in: chapter, progress: progress),
                                    isOpen: openChapterIDs.contains(chapter.id),
                                    onTap: { openOrClose(chapter) }, onToggleTopic: toggle, onOpenTopic: { openTopic = $0 })
            }
        }
    }

    private var noOutlineNote: some View {
        VStack(spacing: 10) {
            Image(systemName: "book.closed").scaledFont(28, weight: .semibold).foregroundStyle(palette.ink)
            Text("No chapter outline yet").cardTitle()
            Text("Open the official NIOS material to follow along.").rowDetail().multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity).padding(28)
        .borderedCard(palette.paper, cornerRadius: 25, border: Theme.surface.opacity(0.85), lineWidth: 1.5)
    }

    /// The chapter's topics that the chosen filter lets through.
    private func matchingTopics(in chapter: SyllabusChapter, progress: SyllabusProgress) -> [SyllabusTopic] {
        guard let filter else { return chapter.topics }
        return chapter.topics.filter { progress.status(of: $0, subject: subject) == filter }
    }

    // MARK: - Actions

    /// With a filter, every chapter that has a matching topic opens.
    private func openMatchingChapters() {
        guard filter != nil else { return }
        let progress = progress
        openChapterIDs = Set(subject.chapters.filter { !matchingTopics(in: $0, progress: progress).isEmpty }.map(\.id))
    }

    private func openOrClose(_ chapter: SyllabusChapter) {
        withAnimation(motion) {
            if openChapterIDs.remove(chapter.id) == nil { openChapterIDs.insert(chapter.id) }
        }
    }

    private func toggle(_ topic: SyllabusTopic) {
        let isDone = progress.status(of: topic, subject: subject) == .completed
        withAnimation(motion) {
            _ = state.setSyllabusTopicCompleted(topic, subject: subject, completed: !isDone, for: childID)
        }
        tickFeedback += 1
    }
}
