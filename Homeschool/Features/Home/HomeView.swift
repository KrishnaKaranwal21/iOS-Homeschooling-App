import SwiftUI

/// The Home tab: the child's week, habit alerts and the tasks of one day.
struct HomeView: View {
    @Environment(AppState.self) private var state
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var today = Calendar.current.startOfDay(for: .now)
    @State private var selectedDate = Calendar.current.startOfDay(for: .now)
    @State private var showAddChild = false
    @State private var showCompleted = false

    // Adding, opening, ticking and removing a task
    @State private var showTaskEditor = false
    @State private var addedTaskID: WeekActivity.ID?
    @State private var openTask: WeekActivity?
    /// Chosen on the task page. Home does it once the page has closed.
    @State private var taskToToggle: WeekActivity?
    @State private var taskToRemove: WeekActivity?
    /// Tasks that were just ticked. They stay in the list for a moment, so the tick can be seen.
    @State private var leavingTasks: Set<WeekActivity.ID> = []
    @State private var removedTask: WeekActivity?
    @State private var removedIndex = 0
    @State private var completionFeedback = 0
    @State private var undoFeedback = 0

    // Cards and notices that appear by themselves
    /// The task just ticked, while "How did it go?" is showing.
    @State private var feedbackPrompt: WeekActivity?
    /// The day's totals, shown once its last task has left the list.
    @State private var wrapUpRequest: DayLearningSummary?
    @State private var asksForDayOff = false
    /// The week before "Take today off" and what to say about it, while its undo notice shows.
    @State private var dayOffUndo: (before: WeeklyPlan, message: String)?

    private var child: Child { state.child }
    private var plan: WeeklyPlan { state.currentWeek(for: child.id) ?? .firstWeek(for: child) }
    private var selectedDay: String { plan.day(for: selectedDate) }
    private var isToday: Bool { Calendar.current.isDate(selectedDate, inSameDayAs: today) }
    private var isDayOff: Bool { plan.offDays.contains(selectedDay) }
    private var tasks: [HomeLearningTask] {
        LearningProgress(plan: plan, selectedSubjects: child.subjectNames).homeTasks(on: selectedDate)
    }
    private var progress: DayLearningProgress {
        DayLearningProgress(date: selectedDate, activities: tasks.map(\.activity))
    }
    /// The day learning starts, while it is still ahead.
    private var startsLater: Date? { child.isBeforeStart(today) ? child.startDate : nil }
    private var motion: Animation { reduceMotion ? .easeOut(duration: 0.15) : .snappy(duration: 0.34, extraBounce: 0.02) }

    // MARK: - Page

    var body: some View {
        ScrollViewReader { scrollProxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HomePageHeader(dateText: today.formatted(.dateTime.weekday(.wide).month(.wide).day()),
                                   onAddChild: { showAddChild = true })
                    weekSection.padding(.top, 26)
                    if isToday { alerts }
                    HomeTodoHeading(day: isToday ? "Today" : selectedDate.formatted(.dateTime.weekday(.wide)),
                                    progress: progress, isDayOff: isDayOff, onAdd: { showTaskEditor = true })
                        .padding(.top, Theme.Spacing.l)
                    if isToday, !isDayOff, !progress.remaining.isEmpty { takeDayOffButton }
                    taskList.padding(.top, Theme.Spacing.m)
                }
                .padding(.horizontal, TabPageLayout.horizontalInset)
                .padding(.top, TabPageLayout.topInset).padding(.bottom, 24)
                .frame(maxWidth: 650).frame(maxWidth: .infinity)
            }
            .scrollTitleBar("Home")
            .onChange(of: showTaskEditor) { _, isShown in
                guard !isShown, let addedTaskID else { return }
                withAnimation(motion) { scrollProxy.scrollTo(addedTaskID, anchor: .center) }
            }
        }
        .scrollIndicators(.hidden)
        .background(Theme.background.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .bottom, spacing: 0) { notices }
        .fullScreenCover(isPresented: $showAddChild) { AddChildFlow() }
        .sheet(isPresented: $showTaskEditor) {
            WeekTaskSheet(activity: WeekActivity(date: selectedDate), week: plan, isEditing: false, onSave: add)
                .largeSheet()
        }
        .sheet(item: $openTask, onDismiss: finishTaskPage) { taskPage(for: $0) }
        .dayOffDialogs(isPresented: $asksForDayOff, plan: plan, child: child, day: selectedDay, onChoose: takeDayOff)
        .onAppear(perform: refreshDay)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refreshDay() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in refreshDay() }
        .onChange(of: selectedDate) { _, _ in
            openTask = nil
            feedbackPrompt = nil
            dayOffUndo = nil
            showCompleted = false
            wrapUpRequest = nil
            leavingTasks.removeAll()
        }
        .onDisappear {
            leavingTasks.removeAll()
            wrapUpRequest = nil
        }
        .task(id: wrapUpRequest?.id) { await showWrapUp() }
        .sensoryFeedback(.success, trigger: completionFeedback)
        .sensoryFeedback(.selection, trigger: undoFeedback)
        .sensoryFeedback(.selection, trigger: selectedDate)
    }

    private var weekSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Your week")
                .scaledFont(21, weight: .heavy, maxScale: 1.2).tracking(-0.4)
                .accessibilityAddTraits(.isHeader)
            HomeWeekCard(child: child, plan: plan, today: today, startsLater: startsLater,
                         planNote: state.planNote(for: child.id, today: today), motion: motion,
                         selectedDate: $selectedDate)
        }
    }

    /// The weekly look back (weekend and Monday), then habits the parent should hear about.
    @ViewBuilder
    private var alerts: some View {
        let summary = state.weeklySummary(for: child.id, today: today)
        let insights = state.learningInsights(for: child.id, today: today).prefix(2)
        if summary != nil || !insights.isEmpty {
            VStack(spacing: 10) {
                if let summary {
                    HomeNoteCard(symbol: "calendar.badge.checkmark", title: summary.title, lines: summary.lines,
                                 dismissHint: "Hides this week’s summary") {
                        withAnimation(motion) { state.dismissWeeklySummary(summary) }
                    }
                }
                ForEach(insights) { insight in
                    HomeNoteCard(symbol: insight.kind.symbol, title: insight.title, lines: [insight.message],
                                 dismissHint: "Hides this for a week") {
                        withAnimation(motion) { state.dismissInsight(insight) }
                    }
                }
            }
            .padding(.top, Theme.Spacing.l)
        }
    }

    private var takeDayOffButton: some View {
        Button { asksForDayOff = true } label: {
            Label("Take today off", systemImage: "bed.double")
                .scaledFont(14, weight: .semibold, maxScale: 1.25)
                .foregroundStyle(Theme.gatherAccent)
                .frame(minHeight: 44)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityHint("Moves today's tasks to the coming days")
        .accessibilityIdentifier("home.takeDayOff")
    }

    // MARK: - The day's tasks

    private var taskList: some View {
        let tasks = tasks
        let completed = tasks.filter { $0.activity.isDone && !leavingTasks.contains($0.id) }
        return VStack(alignment: .leading, spacing: 16) {
            if !tasks.isEmpty {
                ForEach(tasks.filter { !$0.activity.isDone || leavingTasks.contains($0.id) }) { task in
                    row(for: task)
                        .transition(reduceMotion ? .opacity : .asymmetric(
                            insertion: .opacity.combined(with: .move(edge: .top)),
                            removal: .opacity.combined(with: .move(edge: .trailing)).combined(with: .scale(scale: 0.96))))
                        .task(id: leavingTasks.contains(task.id)) { await finishLeaving(task) }
                }
                if !completed.isEmpty { completedSection(completed) }
            } else if let startsLater, child.isBeforeStart(selectedDate) {
                emptyNote("Learning starts \(startsLater.formatted(.dateTime.weekday(.wide).day().month(.wide))). Nothing to do before then.")
            } else if !isDayOff {   // for a day off, the heading already says "Day off · rest well"
                let day = isToday ? "today" : selectedDate.formatted(.dateTime.weekday(.wide)).lowercased()
                emptyNote("Nothing planned for \(day). Add an idea whenever you’re ready.")
            }
        }
    }

    private func row(for task: HomeLearningTask) -> some View {
        HomeTaskRow(task: task, isLeaving: leavingTasks.contains(task.id),
                    onToggle: { toggle(task.activity) }, onOpen: { openTask = task.activity })
            .id(task.id)
    }

    private func emptyNote(_ text: String) -> some View {
        Text(text)
            .bodyText().foregroundStyle(Theme.secondary)
            .padding(20).frame(maxWidth: .infinity, alignment: .leading)
            .background(HomePalette.taskSurface, in: .rect(cornerRadius: 22))
    }

    @ViewBuilder
    private func completedSection(_ completed: [HomeLearningTask]) -> some View {
        Button {
            withAnimation(motion) { showCompleted.toggle() }
        } label: {
            HStack {
                Image(systemName: "checkmark.circle.fill")
                Text("Completed · \(completed.count)").cardTitle()
                Spacer()
                Image(systemName: "chevron.down").accessibilityHidden(true)
                    .rotationEffect(.degrees(showCompleted ? 180 : 0))
            }
            .foregroundStyle(Theme.secondary).frame(minHeight: 44)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.completed")
        .accessibilityValue(showCompleted ? "Expanded" : "Collapsed")
        if showCompleted {
            ForEach(completed) { task in
                row(for: task)
                    .opacity(0.75)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    // MARK: - Task page and notices

    private func taskPage(for task: WeekActivity) -> some View {
        TaskDetailSheet(content: TaskDetailContent(activity: task,
                                                   paletteIndex: tasks.first { $0.id == task.id }?.subjectIndex ?? 0,
                                                   written: state.topicGuide(for: task, child: child),
                                                   isWriting: state.isWritingGuide(for: task, child: child)),
                        onToggle: { taskToToggle = task },
                        onDelete: { taskToRemove = task },
                        onFeedback: { saveFeedback(for: task, timeTaken: $0, difficulty: $1) })
            .largeSheet()
            .task(id: task.id) { await state.prepareTopicGuide(for: task, child: child) }
    }

    private func finishTaskPage() {
        if let task = taskToRemove {
            taskToRemove = nil
            remove(task)
        } else if let task = taskToToggle {
            taskToToggle = nil
            toggle(task)
        }
    }

    /// Above the tab bar: "How did it go?" and the notices with an Undo button.
    private var notices: some View {
        VStack(spacing: 0) {
            if let task = feedbackPrompt {
                TaskFeedbackPrompt(activity: task,
                                   onAnswer: { saveFeedback(for: task, timeTaken: $0, difficulty: $1) },
                                   onClose: { withAnimation(motion) { feedbackPrompt = nil } })
                    .id(task.id)
                    .padding(.horizontal, 18).padding(.vertical, 8)
            }
            if let removedTask {
                UndoNotice(symbol: "arrow.uturn.backward.circle", symbolSize: 21,
                           title: "Removed from \(removedTask.date.formatted(.dateTime.weekday(.wide)))",
                           detail: removedTask.title, detailLineLimit: 1,
                           undoIdentifier: "home.undoRemoval", onUndo: undoRemoval)
                    .padding(.horizontal, 18).padding(.vertical, 8)
            }
            if let dayOffUndo {
                UndoNotice(symbol: "bed.double", title: "Day off", detail: dayOffUndo.message,
                           undoIdentifier: "home.undoDayOff") {
                    withAnimation(motion) {
                        state.undoDayOff(dayOffUndo.before, for: child.id)
                        self.dayOffUndo = nil
                    }
                }
                .padding(.horizontal, 18).padding(.vertical, 8)
            }
        }
    }

    // MARK: - Changing tasks

    private func add(_ activity: WeekActivity) {
        var week = plan
        let newIndex = week.activities.count
        week.add(activity)
        // Saving gives the task a new id. Copies for the days it repeats on come after it.
        addedTaskID = week.activities[newIndex].id
        state.saveWeek(week, for: child.id)
        selectedDate = Calendar.current.startOfDay(for: activity.date)
    }

    /// Completes the task, or opens it again.
    private func toggle(_ activity: WeekActivity) {
        var week = plan
        guard !leavingTasks.contains(activity.id),
              let index = week.activities.firstIndex(where: { $0.id == activity.id }) else { return }
        wrapUpRequest = nil
        if week.activities[index].isDone {
            withAnimation(motion) {
                week.activities[index].setCompleted(false)
                state.saveWeek(week, for: child.id)
                undoFeedback += 1
                if feedbackPrompt?.id == activity.id { feedbackPrompt = nil }
            }
        } else {
            // Saved without an animation, so the numbers on the page don't slide into the task's row.
            leavingTasks.insert(activity.id)
            week.activities[index].setCompleted(true)
            state.saveWeek(week, for: child.id)
            completionFeedback += 1
            let done = week.activities[index]
            withAnimation(motion) { feedbackPrompt = state.asksFeedbackAfterTicking(done) ? done : nil }
        }
    }

    /// Takes a ticked task out of the list after a moment. It stops when the task's row disappears before that.
    private func finishLeaving(_ task: HomeLearningTask) async {
        guard leavingTasks.contains(task.id) else { return }
        try? await Task.sleep(for: .milliseconds(reduceMotion ? 180 : 280))
        guard !Task.isCancelled, leavingTasks.contains(task.id) else { return }
        withAnimation(motion) { _ = leavingTasks.remove(task.id) }
        if leavingTasks.isEmpty, progress.isComplete {
            wrapUpRequest = plan.learningSummary(on: selectedDay, childName: child.displayName)
        }
    }

    /// Shows "Learning, wrapped up." once every task of the day is done.
    private func showWrapUp() async {
        guard let summary = wrapUpRequest else { return }
        try? await Task.sleep(for: .milliseconds(reduceMotion ? 180 : 450))
        guard !Task.isCancelled, selectedDay == summary.day, progress.isComplete else { return }
        withAnimation(.easeOut(duration: 0.22)) { state.dailyWrapUp = summary }
        wrapUpRequest = nil
    }

    private func saveFeedback(for task: WeekActivity, timeTaken: TimeTaken?, difficulty: TaskDifficulty?) {
        state.setFeedback(timeTaken: timeTaken, difficulty: difficulty, for: task.id, childID: child.id)
    }

    /// Removes the task from this day only. Repeats on other days stay.
    private func remove(_ activity: WeekActivity) {
        var week = plan
        guard let index = week.activities.firstIndex(where: { $0.id == activity.id }) else { return }
        withAnimation(motion) {
            removedIndex = index
            removedTask = week.activities.remove(at: index)
            state.saveWeek(week, for: child.id)
            wrapUpRequest = nil
            undoFeedback += 1
        }
    }

    private func undoRemoval() {
        var week = plan
        guard let task = removedTask, !week.activities.contains(where: { $0.id == task.id }) else { return }
        week.activities.insert(task, at: min(removedIndex, week.activities.count))
        withAnimation(motion) {
            state.saveWeek(week, for: child.id)
            selectedDate = Calendar.current.startOfDay(for: task.date)
            removedTask = nil
            wrapUpRequest = nil
            undoFeedback += 1
        }
    }

    // MARK: - Days

    /// Moves today's tasks and offers an undo.
    private func takeDayOff(_ choice: AppState.DayOffChoice) {
        guard let (result, before) = state.takeDayOff(for: child.id, today: .now, choice) else { return }
        let message = switch choice {
        case .move(let day): "Moved to \(WeeklyPlan.fullName(of: day))"
        case .shift(let freeDay?): "Shifted a day · \(WeeklyPlan.fullName(of: freeDay)) added"
        case .shift(nil) where result.dropped.isEmpty: "Shifted a day"
        case .shift(nil): "Shifted a day · \(result.dropped.count) to next week"
        }
        withAnimation(motion) {
            feedbackPrompt = nil
            dayOffUndo = (before, message)
        }
    }

    private func refreshDay() {
        let newToday = Calendar.current.startOfDay(for: .now)
        if today != newToday {
            today = newToday
            selectedDate = newToday
        }
        state.prepareHomeWeek(for: child.id, today: newToday)
        state.prepareTopicGuides(for: child.id, today: newToday)
        state.syncInsightNotifications(today: .now)
    }
}

/// Colours used only on Home.
enum HomePalette {
    static let taskSurface = Color(hex: 0xE6DEFF)
    static let ring = Color(hex: 0x4430A5)
    /// The add button is a soft lavender disc with a deep navy plus.
    static let plusFill = Color(hex: 0xE6E0FF)
    static let plusInk = Color(hex: 0x2B2559)
}

#Preview("Home") {
    HomeView()
        .environment(AppState())
}
