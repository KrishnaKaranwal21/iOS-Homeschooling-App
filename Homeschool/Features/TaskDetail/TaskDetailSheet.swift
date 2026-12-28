import SwiftUI

/// The task page. Home, Progress and the syllabus all open it. The steps are only read here, not ticked.
struct TaskDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let content: TaskDetailContent
    /// A quieter button under the main one, such as "Plan this topic".
    var secondary: TaskDetailAction?
    /// The main button: completes the task, or opens it again.
    let onToggle: () -> Void
    /// Nil hides the "more" menu.
    var onDelete: (() -> Void)?
    /// Called for every answer to "How did it go?". Nil hides the questions.
    var onFeedback: ((TimeTaken?, TaskDifficulty?) -> Void)?

    @State private var confirmsDelete = false
    /// Turns true when the page opens, and lets its sections fade in one after the other.
    @State private var hasAppeared = false
    @State private var timeTaken: TimeTaken?
    @State private var difficulty: TaskDifficulty?

    private var palette: SubjectCardPalette { .at(content.paletteIndex) }
    private var symbol: String { SubjectCardPalette.symbol(for: content.subject) }

    // MARK: - Page

    var body: some View {
        VStack(spacing: 0) {
            topBar
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    reveal(hero, order: 0)
                    if let minutes = content.minutes { reveal(timeTiles(minutes: minutes), order: 1) }
                    if content.isDone, onFeedback != nil { reveal(feedbackSection, order: 1) }
                    reveal(aboutSection, order: 2)
                    reveal(stepsSection, order: 3)
                    reveal(materialsSection, order: 4)
                    if let link = content.link { reveal(linkButton(link), order: 5) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20).padding(.top, 4).padding(.bottom, 36)
            }
            .scrollIndicators(.hidden)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { actionBar }
        .confirmationDialog("Remove this activity?", isPresented: $confirmsDelete, titleVisibility: .visible) {
            Button("Remove from this day", role: .destructive) {
                onDelete?()
                dismiss()
            }
            Button("Keep task", role: .cancel) {}
        } message: {
            Text("“\(content.title)” will be removed from this day. Repeats on other days stay. You can undo this removal on Home.")
        }
        .onAppear {
            timeTaken = content.timeTaken
            difficulty = content.difficulty
            hasAppeared = true
        }
        .foregroundStyle(Theme.ink).background(Theme.background).buttonStyle(.plain)
    }

    /// Fades a section in and lifts it a little, each one a beat after the one before.
    private func reveal(_ section: some View, order: Int) -> some View {
        let isShown = hasAppeared || reduceMotion
        return section
            .opacity(isShown ? 1 : 0)
            .offset(y: isShown ? 0 : 14)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.4).delay(0.06 * Double(order)), value: hasAppeared)
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            Spacer(minLength: 12)
            if onDelete != nil {
                Menu {
                    Button(role: .destructive) { confirmsDelete = true } label: {
                        Label("Remove from this day", systemImage: "trash")
                    }
                    .accessibilityIdentifier("home.activity.delete")
                } label: {
                    roundIcon("ellipsis")
                }
                .accessibilityLabel("More options")
            }
            Button { dismiss() } label: { roundIcon("xmark") }
                .accessibilityLabel("Close")
        }
        .padding(.horizontal, 20).padding(.top, 20).padding(.bottom, 12)
    }

    private func roundIcon(_ symbol: String) -> some View {
        Image(systemName: symbol).scaledFont(17, weight: .medium)
            .frame(width: 44, height: 44)
            .gatherGlass(in: Circle(), tint: Theme.lilac.opacity(0.35))
    }

    // MARK: - Hero

    /// Looks like the task's card on Home, just bigger.
    private var hero: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label([content.subject, content.typeLabel].compactMap(\.self).joined(separator: " · "), systemImage: symbol)
                .scaledFont(13, weight: .semibold, maxScale: 1.25)
                .foregroundStyle(palette.ink)
                .lineLimit(1).minimumScaleFactor(0.8)
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(Color.white.opacity(0.7), in: Capsule())
                .overlay(Capsule().strokeBorder(.white, lineWidth: 1))
            VStack(alignment: .leading, spacing: 8) {
                Text(content.title).detailTitle()
                    .fixedSize(horizontal: false, vertical: true)
                if let detail = content.detail {
                    Label(detail, systemImage: content.detailSymbol)
                        .scaledFont(14, maxScale: 1.25)
                        .foregroundStyle(palette.ink.opacity(0.8))
                }
            }
            Label(content.statusText, systemImage: content.statusSymbol)
                .scaledFont(14, weight: .medium, maxScale: 1.25)
                .foregroundStyle(content.isDone ? Theme.doneText : palette.ink.opacity(0.8))
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack(alignment: .trailing) {
                palette.paper
                Image(systemName: symbol)
                    .scaledFont(120, weight: .ultraLight)
                    .foregroundStyle(palette.ink.opacity(0.08))
                    .rotationEffect(.degrees(-15))
                    .padding(.trailing, 14).padding(.top, 36)
            }
            .clipShape(RoundedRectangle(cornerRadius: 30))
            .accessibilityHidden(true)
        }
        .overlay(RoundedRectangle(cornerRadius: 30).strokeBorder(Theme.surface.opacity(0.9), lineWidth: 1.5))
        .shadow(color: palette.ink.opacity(0.10), radius: 12, y: 6)
    }

    // MARK: - Time

    private func timeTiles(minutes: Int) -> some View {
        HStack(spacing: 10) {
            timeTile(title: "Learning time", minutes: minutes, detail: "Total activity time")
            if let help = content.helpMinutes, help > 0 {
                timeTile(title: "Your help", minutes: help, detail: "Part of the \(minutes) min")
            }
        }
    }

    private func timeTile(title: String, minutes: Int, detail: String) -> some View {
        DurationTile(title: title, minutes: minutes, detail: detail)
            .overlay(RoundedRectangle(cornerRadius: 15).strokeBorder(Theme.surface, lineWidth: 1))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(title), \(minutes) minutes. \(detail)")
    }

    // MARK: - How did it go?

    private var feedbackSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("How did it go?").sectionTitle()
            FeedbackChoiceRow(title: "Time it took", options: TimeTaken.allCases, selected: timeTaken) { choice in
                timeTaken = choice
                onFeedback?(timeTaken, difficulty)
            }
            FeedbackChoiceRow(title: "How hard was it?", options: TaskDifficulty.allCases, selected: difficulty) { choice in
                difficulty = choice
                onFeedback?(timeTaken, difficulty)
            }
            Text("Optional. It helps plan the coming days.")
                .scaledFont(12, maxScale: 1.25)
                .foregroundStyle(WeekStyle.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .borderedCard()
    }

    // MARK: - Description

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("About this task").sectionTitle()
            Text(content.overview)
                .scaledFont(16, maxScale: 1.3)
                .foregroundStyle(Theme.ink.opacity(0.85))
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
            if let source = content.guideSource {
                Label(source, systemImage: "sparkles")
                    .scaledFont(12, maxScale: 1.25)
                    .foregroundStyle(WeekStyle.secondary)
            }
        }
    }

    private var stepsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(content.stepsTitle).sectionTitle()
                Spacer(minLength: 8)
                Text("\(content.steps.count) steps")
                    .scaledFont(12, weight: .semibold, maxScale: 1.25)
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Theme.lilac, in: Capsule())
            }
            VStack(spacing: 0) {
                ForEach(Array(content.steps.enumerated()), id: \.offset) { index, step in
                    stepRow(number: index + 1, text: step, isLast: index == content.steps.count - 1)
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .borderedCard()
            .shadow(color: Theme.ink.opacity(0.04), radius: 6, y: 3)
        }
    }

    /// A numbered step. A line leads down to the next one.
    private func stepRow(number: Int, text: String, isLast: Bool) -> some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 4) {
                Text("\(number)")
                    .scaledFont(13, weight: .bold, maxScale: 1.3)
                    .foregroundStyle(Theme.accent)
                    .frame(width: 30, height: 30)
                    .background(Theme.lilac, in: Circle())
                if !isLast {
                    Capsule().fill(Theme.lilacBorder)
                        .frame(width: 2).frame(maxHeight: .infinity)
                }
            }
            Text(text).bodyText()
                .lineSpacing(3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 4).padding(.bottom, isLast ? 0 : 18)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(number): \(text)")
    }

    private var materialsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(content.materialsTitle).sectionTitle()
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: content.materialsSymbol)
                    .scaledFont(18, weight: .semibold, maxScale: 1.3)
                    .foregroundStyle(palette.ink)
                    .frame(width: 42, height: 42)
                    .background(Color.white.opacity(0.75), in: Circle())
                    .accessibilityHidden(true)
                Text(content.materials).bodyText()
                    .lineSpacing(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .borderedCard(palette.paper.opacity(0.6), border: Theme.surface.opacity(0.9), lineWidth: 1.5)
        }
    }

    private func linkButton(_ url: URL) -> some View {
        Link(destination: url) {
            Label("Read the NIOS material", systemImage: "arrow.up.right.square")
                .scaledFont(15, weight: .semibold, maxScale: 1.25)
                .foregroundStyle(Theme.accent)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(Theme.lilac, in: Capsule())
        }
    }

    // MARK: - Buttons at the bottom

    private var actionBar: some View {
        VStack(spacing: 6) {
            Button {
                onToggle()
                dismiss()
            } label: {
                Label(content.isDone ? "Mark incomplete" : "Mark complete",
                      systemImage: content.isDone ? "arrow.uturn.backward" : "checkmark")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.primaryHomeschool)
            .shadow(color: Theme.ink.opacity(0.18), radius: 14, y: 6)
            .accessibilityIdentifier("home.activity.complete")

            if let secondary {
                Button(action: secondary.action) {
                    Label(secondary.title, systemImage: secondary.systemImage)
                        .scaledFont(16, weight: .semibold, maxScale: 1.25)
                        .foregroundStyle(secondary.isDisabled ? Theme.secondary : Theme.accent)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .disabled(secondary.isDisabled)
            }
        }
        .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 10)
        .background {
            LinearGradient(colors: [Theme.background.opacity(0), Theme.background, Theme.background],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .bottom)
        }
    }
}

// MARK: - TaskDetailAction

struct TaskDetailAction {
    let title: String
    let systemImage: String
    var isDisabled = false
    let action: () -> Void
}
