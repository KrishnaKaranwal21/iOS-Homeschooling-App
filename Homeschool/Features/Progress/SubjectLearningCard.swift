import SwiftUI

/// A subject on Progress: a paper card with the subject's numbers. Tapping it unfolds the list of its tasks.
struct SubjectLearningCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let subject: SubjectLearningProgress
    /// The card's place in the list, which picks its colours and the way it tilts.
    let index: Int
    let selectedDate: Date
    let range: ProgressRange
    /// False for days outside the current week.
    let canPlan: Bool
    @Binding var isExpanded: Bool
    let onToggle: (WeekActivity) -> Void
    let onPlan: () -> Void
    /// The answers to "How did it go?" on a task's page.
    let onFeedback: (WeekActivity, TimeTaken?, TaskDifficulty?) -> Void
    /// The guide written on this device for a task, if there is one.
    let writtenGuide: (WeekActivity) -> TopicGuide?

    /// Whether the list shows the whole week or month, or only the selected day.
    @State private var showsWholeRange: Bool
    /// The task whose "Activity details" are unfolded.
    @State private var expandedTaskID: WeekActivity.ID?
    /// The task whose page is open.
    @State private var openTask: WeekActivity?

    init(subject: SubjectLearningProgress, index: Int, selectedDate: Date, range: ProgressRange, canPlan: Bool,
         isExpanded: Binding<Bool>, onToggle: @escaping (WeekActivity) -> Void, onPlan: @escaping () -> Void,
         onFeedback: @escaping (WeekActivity, TimeTaken?, TaskDifficulty?) -> Void,
         writtenGuide: @escaping (WeekActivity) -> TopicGuide?) {
        self.subject = subject
        self.index = index
        self.selectedDate = selectedDate
        self.range = range
        self.canPlan = canPlan
        _isExpanded = isExpanded
        self.onToggle = onToggle
        self.onPlan = onPlan
        self.onFeedback = onFeedback
        self.writtenGuide = writtenGuide
        // A day without tasks starts with the whole week or month.
        let hasTasksToday = subject.activities.contains { Calendar.current.isDate($0.date, inSameDayAs: selectedDate) }
        _showsWholeRange = State(initialValue: !hasTasksToday)
    }

    private var palette: SubjectCardPalette { .at(index) }
    private var tasksOfDay: [WeekActivity] {
        subject.activities.filter { Calendar.current.isDate($0.date, inSameDayAs: selectedDate) }
    }
    private var tasksByDate: [WeekActivity] { subject.activities.sorted { $0.date < $1.date } }
    private var nextTask: WeekActivity? {
        tasksOfDay.first { !$0.isDone } ?? tasksByDate.first { !$0.isDone }
    }
    private var motion: Animation { reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.4, dampingFraction: 0.83) }

    var body: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(motion) { isExpanded.toggle() }
            } label: {
                SubjectCardSummary(subject: subject, palette: palette, range: range, nextTask: nextTask, isExpanded: isExpanded)
                    .padding(18)
                    .contentShape(RoundedRectangle(cornerRadius: 25))
            }
            .buttonStyle(CardPressStyle())
            .accessibilityLabel("\(subject.name), \(subject.completionPercentage) percent of \(range.name)ly learning completed, \(subject.completedCount) of \(subject.activities.count) activities")
            .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
            .accessibilityHint(isExpanded ? "Close subject card" : "Open activities and learning details")
            .accessibilityIdentifier("progress.subject.\(subject.id)")

            if isExpanded {
                details
                    .padding(.horizontal, 18).padding(.bottom, 18)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }
        }
        .foregroundStyle(Theme.ink)
        .clipShape(RoundedRectangle(cornerRadius: 25))
        .background(palette.paper, in: .rect(cornerRadius: 25))
        .overlay(RoundedRectangle(cornerRadius: 25).strokeBorder(Theme.surface.opacity(0.85), lineWidth: 1.5))
        .shadow(color: palette.ink.opacity(isExpanded ? 0.13 : 0.07), radius: isExpanded ? 14 : 5, y: isExpanded ? 8 : 3)
        .rotationEffect(.degrees(tilt))
        .padding(.vertical, 3)
        .sensoryFeedback(.selection, trigger: isExpanded)
        .sheet(item: $openTask) { task in
            TaskDetailSheet(content: TaskDetailContent(activity: task, paletteIndex: index, written: writtenGuide(task)),
                            onToggle: { onToggle(task) },
                            onFeedback: { onFeedback(task, $0, $1) })
                .largeSheet()
        }
        .onChange(of: selectedDate) { _, _ in
            showsWholeRange = tasksOfDay.isEmpty
            expandedTaskID = nil
        }
    }

    /// Neighbouring cards tilt in opposite directions. An open card is straight.
    private var tilt: Double {
        if isExpanded || reduceMotion { return 0 }
        return index.isMultiple(of: 2) ? -0.8 : 0.8
    }

    // MARK: - Unfolded card

    private var details: some View {
        VStack(alignment: .leading, spacing: 16) {
            line.frame(height: 1)
            HStack(spacing: 12) {
                time(subject.plannedMinutes, caption: "Planned")
                line.frame(width: 1, height: 30)
                time(max(0, subject.plannedMinutes - subject.loggedMinutes), caption: "Left to explore")
            }
            Picker("Activity range", selection: $showsWholeRange) {
                Text(selectedDate.formatted(.dateTime.weekday(.wide))).tag(false)
                Text("Whole \(range.name)").tag(true)
            }
            .pickerStyle(.segmented)
            .tint(.white)
            .frame(height: 44)
            .onChange(of: showsWholeRange) { _, _ in expandedTaskID = nil }

            taskList
            if canPlan {
                Button(action: onPlan) {
                    Label(subject.activities.isEmpty ? "Plan a little learning" : "Adjust the plan", systemImage: "plus")
                        .scaledFont(12, weight: .semibold, maxScale: 1.25)
                        .foregroundStyle(palette.ink)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Theme.surface.opacity(0.7), in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var line: some View { Rectangle().fill(palette.ink.opacity(0.12)) }

    private func time(_ minutes: Int, caption: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(LearningProgress.duration(minutes))
                .scaledFont(20, weight: .bold, maxScale: 1.2)
                .contentTransition(.numericText())
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(caption)
                .scaledFont(10, maxScale: 1.25)
                .foregroundStyle(palette.ink.opacity(0.75))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var taskList: some View {
        let tasks = showsWholeRange ? tasksByDate : tasksOfDay
        if tasks.isEmpty {
            Text(showsWholeRange
                 ? "No activities in this subject yet. There’s room for a little curiosity."
                 : "A little pause for this subject today. Take a look at the full plan or add something new.")
                .scaledFont(13, maxScale: 1.25)
                .foregroundStyle(palette.ink.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
        }
        ForEach(Array(tasks.enumerated()), id: \.element.id) { position, task in
            let isFirstOfDay = position == 0
                || !Calendar.current.isDate(tasks[position - 1].date, inSameDayAs: task.date)
            VStack(alignment: .leading, spacing: 9) {
                if showsWholeRange && isFirstOfDay {
                    Text(task.date.formatted(.dateTime.weekday(.wide).day().month(.abbreviated)))
                        .scaledFont(10, weight: .semibold, maxScale: 1.25)
                        .foregroundStyle(palette.ink.opacity(0.8))
                        .padding(.top, position == 0 ? 0 : 5)
                }
                SubjectTaskRow(task: task, ink: palette.ink, isExpanded: expandedTaskID == task.id,
                               onToggle: { onToggle(task) }, onOpen: { openTask = task },
                               onExpand: { withAnimation(motion) { expandedTaskID = expandedTaskID == task.id ? nil : task.id } })
            }
        }
    }
}
