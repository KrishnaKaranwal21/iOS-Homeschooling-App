import SwiftUI

// MARK: - ChildSetupPage

/// The three pages of child setup, in order.
enum ChildSetupPage: Int, CaseIterable, Identifiable {
    case basics = 1, subjects, rhythm
    var id: Int { rawValue }

    /// The label of a page that is opened by itself.
    var title: String {
        switch self {
        case .basics: "Details"
        case .subjects: "Subjects"
        case .rhythm: "Learning rhythm"
        }
    }
}

// MARK: - ChildSetupSteps

/// Child setup with its header and its button at the bottom. A new child goes through all pages, `edit` shows only one.
struct ChildSetupSteps: View {
    enum Mode { case onboarding, addChild, edit }

    @Binding var child: Child
    private let mode: Mode
    private let onCancel: (() -> Void)?
    private let onFinish: () -> Void

    @State private var page: ChildSetupPage
    /// True after the parent tapped Continue too early. What is missing then turns red.
    @State private var hasTriedToContinue = false
    @State private var problem: String?

    init(child: Binding<Child>, mode: Mode, startPage: ChildSetupPage = .basics, onCancel: (() -> Void)? = nil,
         onFinish: @escaping () -> Void) {
        _child = child
        self.mode = mode
        self.onCancel = onCancel
        self.onFinish = onFinish
        _page = State(initialValue: startPage)
    }

    private var curriculum: LevelCurriculum { Curriculum.data(for: child.level) }
    private var isLastPage: Bool { mode == .edit || page == .rhythm }

    var body: some View {
        VStack(spacing: 14) {
            header
            ScrollView(showsIndicators: false) {
                pageContent
                    .padding(.horizontal, 20)
                    .padding(.top, 6)
                    .padding(.bottom, 12)
            }
            // A new identity for each page, so it opens at the top instead of keeping the last scroll position.
            .id(page)
            // The list scrolls under the bar, and still leaves room for it at the end.
            .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
        }
        .foregroundStyle(Theme.obsidian)
        .background(Theme.background.ignoresSafeArea())
        .onChange(of: page) { hasTriedToContinue = false }
        .messageAlert("Can't continue yet", message: $problem)
        .adaptiveColumn()
    }

    @ViewBuilder
    private var pageContent: some View {
        switch page {
        case .basics: ChildBasicsStep(child: $child)
        case .subjects: SubjectsStep(child: $child, showErrors: hasTriedToContinue)
        case .rhythm: RhythmStep(child: $child, asksStartDate: mode != .edit)
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 14) {
            HStack {
                Group {
                    if mode != .edit && page != .basics {
                        Button { move(by: -1) } label: { Label("Back", systemImage: "chevron.left") }
                    } else if let onCancel {
                        Button("Cancel", action: onCancel)
                    }
                }
                .foregroundStyle(Theme.obsidian)
                Spacer()
                Text(mode == .edit ? page.title : "0\(page.rawValue) / 03")
                    .scaledFont(12, weight: .semibold)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Theme.pillFill))
            }
            if mode != .edit { progressBar }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    private var progressBar: some View {
        HStack(spacing: 6) {
            ForEach(ChildSetupPage.allCases) {
                Capsule()
                    .fill($0.rawValue <= page.rawValue ? Theme.obsidian : Theme.checkBorder.opacity(0.5))
                    .frame(height: 3)
            }
        }
    }

    // MARK: - Bottom bar

    private var bottomBar: some View {
        VStack(spacing: 0) {
            // The list fades out as it slides under the bar.
            ZStack {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .mask { LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom) }
                LinearGradient(colors: [Theme.background.opacity(0), Theme.background], startPoint: .top, endPoint: .bottom)
            }
            .frame(height: 32)

            // Solid behind the hint and the button, so nothing shows through the text.
            VStack(spacing: 10) {
                if page == .rhythm {
                    Text("Review the plan before you save. Change it any time.")
                        .font(.caption)
                        .foregroundStyle(Theme.systemGray)
                } else {
                    hintLabel
                }
                Button(buttonTitle, action: goOn)
                    .buttonStyle(.primaryHomeschool(isDimmed: !isPageComplete))
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity)
            .background(Theme.background.ignoresSafeArea(edges: .bottom))
        }
    }

    private var buttonTitle: String {
        guard isLastPage else { return "Continue" }
        switch mode {
        case .onboarding: return "Go to Home"
        case .addChild: return child.name.isBlank ? "Add child" : "Add \(child.displayName)"
        case .edit: return "Save changes"
        }
    }

    /// What is still missing, a note about extra subjects, or that all is set.
    private var hintLabel: some View {
        let text: String, symbol: String
        var color = Theme.obsidian
        if let missing {
            (text, symbol) = (missing, "info.circle")
            color = hasTriedToContinue ? .red : Theme.systemGray
        } else if page == .subjects, let note = curriculum.extraSubjectsNote(selected: child.selectedSubjects) {
            (text, symbol) = (note, "plus.circle")
        } else {
            (text, symbol) = ("All set. Tap \(buttonTitle).", "checkmark.circle.fill")
        }
        return Label(text, systemImage: symbol)
            .font(.footnote.weight(.medium))
            .foregroundStyle(color)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Going on

    private var isPageComplete: Bool {
        switch page {
        case .basics: child.isBasicsComplete
        case .subjects: curriculum.isComplete(selected: child.selectedSubjects)
        case .rhythm: true
        }
    }

    /// What the parent still has to do on this page, in one line.
    private var missing: String? {
        switch page {
        case .basics:
            child.isBasicsComplete ? nil : "Enter a name, pick a date of birth and choose a level to continue."
        case .subjects:
            curriculum.hint(selected: child.selectedSubjects)
        case .rhythm:
            nil
        }
    }

    /// Everything that is wrong on this page, for the alert.
    private var problemText: String? {
        guard page == .subjects else { return missing }
        let issues = curriculum.issues(selected: child.selectedSubjects)
        return issues.isEmpty ? "Please review your selection." : issues.joined(separator: "\n")
    }

    private func goOn() {
        guard isPageComplete else {
            hasTriedToContinue = true
            problem = problemText
            return
        }
        if isLastPage { onFinish() } else { withAnimation { move(by: 1) } }
    }

    private func move(by pages: Int) {
        page = ChildSetupPage(rawValue: page.rawValue + pages) ?? page
    }
}
