import SwiftUI

/// The Home tab: the daily overview and subject cards, sharing the saved plan with First Week and Progress.
struct HomeView: View {
    @Environment(AppState.self) private var state
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedDate = Calendar.current.startOfDay(for: .now)
    @State private var today = Calendar.current.startOfDay(for: .now)
    @State private var showAddChild = false
    @State private var showTaskEditor = false
    @State private var activeSubject: HomeSubjectSelection?
    @State private var completionFeedback = 0
    @State private var completingActivities: Set<WeekActivity.ID> = []
    @State private var undoFeedback = 0
    @State private var addedActivityID: WeekActivity.ID?
    @State private var showCompleted = false
    @State private var pendingCompletion: WeekActivity?
    @State private var pendingDeletion: WeekActivity?
    @State private var wrapUpRequest: DayLearningSummary?
    @State private var removedActivity: WeekActivity?
    @State private var removedIndex = 0
    /// The task just ticked, while "How did it go?" is showing.
    @State private var feedbackPrompt: WeekActivity?
    @State private var confirmDayOff = false
    /// Second step of "Take today off": which day the whole day moves to.
    @State private var chooseMoveDay = false
    /// Second step of "Shift everything by a day": a free day to catch up on, or (all days are learning days) a confirm.
    @State private var chooseFreeDay = false
    @State private var confirmShift = false
    /// The week before "Take today off" and what to say about it, while its undo notice shows.
    @State private var dayOffUndo: (before: WeeklyPlan, message: String)?

    private var child: Child { state.child }
    private var plan: WeeklyPlan { state.currentWeek(for: child.id) ?? .firstWeek(for: child) }
    private var selectedDay: String { plan.day(for: selectedDate) }
    private var isToday: Bool { Calendar.current.isDate(selectedDate, inSameDayAs: today) }
    private var activities: [WeekActivity] {
        plan.activities(on: selectedDay).filter { Calendar.current.isDate($0.date, inSameDayAs: selectedDate) }
    }
    private var day: DayLearningProgress {
        DayLearningProgress(date: selectedDate, activities: activities)
    }
    private var homeTasks: [HomeLearningTask] {
        LearningProgress(plan: plan, selectedSubjects: child.subjectNames).homeTasks(on: selectedDate)
    }
    private var completedTasks: [HomeLearningTask] {
        homeTasks.filter { $0.activity.isDone && !completingActivities.contains($0.id) }
    }
    private var motion: Animation? { reduceMotion ? .easeOut(duration: 0.15) : .snappy(duration: 0.34, extraBounce: 0.02) }
    private var fullDay: String { selectedDate.formatted(.dateTime.weekday(.wide)) }
    private var completedFraction: Double {
        guard !activities.isEmpty else { return 0 }
        return Double(day.completed.count) / Double(activities.count)
    }
    private var todoSubtitle: String {
        if activities.isEmpty, plan.offDays.contains(selectedDay) { return "Day off · rest well" }
        if activities.isEmpty { return "A little space to follow their curiosity." }
        if day.isComplete { return "All done · a lovely little day of learning" }
        let encouragement = completedFraction >= 0.5 ? "you’re nearly there" : "one little step at a time"
        return "\(LearningProgress.duration(day.remainingMinutes)) left · \(encouragement)"
    }

    var body: some View {
        ScrollViewReader { scrollProxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HomePageHeader(dateText: today.formatted(.dateTime.weekday(.wide).month(.wide).day()),
                                   onAddChild: { showAddChild = true })
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Your week")
                            .scaledFont(21, weight: .heavy, maxScale: 1.2).tracking(-0.4)
                            .accessibilityAddTraits(.isHeader)
                        weekCard
                    }
                    .padding(.top, 26)
                    if isToday, weeklySummary != nil || !insights.isEmpty {
                        VStack(spacing: 10) {
                            if let summary = weeklySummary {
                                HomeNoteCard(symbol: "calendar.badge.checkmark", title: summary.title, lines: summary.lines,
                                             dismissHint: "Hides this week’s summary") {
                                    withAnimation(motion) { state.dismissWeeklySummary(summary) }
                                }
                            }
                            ForEach(insights.prefix(2)) { insight in
                                HomeNoteCard(symbol: insight.kind.symbol, title: insight.title, lines: [insight.message],
                                             dismissHint: "Hides this for a week") {
                                    withAnimation(motion) { state.dismissInsight(insight) }
                                }
                            }
                        }
                        .padding(.top, Theme.Spacing.l)
                    }
                    todoHeading.padding(.top, Theme.Spacing.l)
                    if isToday, !plan.offDays.contains(selectedDay), !day.remaining.isEmpty {
                        Button { confirmDayOff = true } label: {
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
                    checklist.padding(.top, Theme.Spacing.m)
                }
                .padding(.horizontal, TabPageLayout.horizontalInset)
                .padding(.top, TabPageLayout.topInset).padding(.bottom, 24)
                .frame(maxWidth: 650).frame(maxWidth: .infinity)
            }
            .scrollTitleBar("Home")
            .onChange(of: showTaskEditor) { _, showing in
                guard !showing, let addedActivityID else { return }
                withAnimation(motion) { scrollProxy.scrollTo(addedActivityID, anchor: .center) }
            }
        }
        .scrollIndicators(.hidden)
        .background(Theme.background.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .toolbar(.hidden, for: .navigationBar)
        .fullScreenCover(isPresented: $showAddChild) { AddChildFlow() }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                if let prompt = feedbackPrompt {
                    TaskFeedbackPrompt(activity: prompt, onAnswer: { timeTaken, difficulty in
                        state.setFeedback(timeTaken: timeTaken, difficulty: difficulty, for: prompt.id, childID: child.id)
                    }, onClose: {
                        withAnimation(motion) { feedbackPrompt = nil }
                    })
                    .id(prompt.id)
                    .padding(.horizontal, 18).padding(.vertical, 8)
                }
                if let removedActivity {
                    UndoNotice(symbol: "arrow.uturn.backward.circle", symbolSize: 21,
                               title: "Removed from \(removedActivity.date.formatted(.dateTime.weekday(.wide)))",
                               detail: removedActivity.title, detailLineLimit: 1,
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
        .sheet(isPresented: $showTaskEditor) {
            WeekTaskSheet(activity: WeekActivity(date: selectedDate), week: plan,
                          isEditing: false) { activity in
                var updated = plan
                let previousIDs = Set(updated.activities.map(\.id))
                updated.add(activity)
                // WeeklyPlan.add creates new occurrence IDs, including a distinct ID for every repeated day.
                addedActivityID = updated.activities.first {
                    !previousIDs.contains($0.id) && Calendar.current.isDate($0.date, inSameDayAs: activity.date)
                }?.id
                state.saveWeek(updated, for: child.id)
                selectedDate = Calendar.current.startOfDay(for: activity.date)
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(28)
        }
        .sheet(item: $activeSubject, onDismiss: {
            if let activity = pendingDeletion {
                pendingDeletion = nil
                delete(activity)
                return
            }
            guard let activity = pendingCompletion else { return }
            pendingCompletion = nil
            toggle(activity)
        }) { selection in
            TaskDetailSheet(content: TaskDetailContent(activity: selection.activity,
                                                       paletteIndex: homeTasks.first(where: { $0.id == selection.activity.id })?.subjectIndex ?? 0,
                                                       written: state.topicGuide(for: selection.activity, child: child),
                                                       isWriting: state.isWritingGuide(for: selection.activity, child: child)),
                            onToggle: { pendingCompletion = selection.activity },
                            onDelete: { pendingDeletion = selection.activity },
                            onFeedback: { timeTaken, difficulty in
                                state.setFeedback(timeTaken: timeTaken, difficulty: difficulty,
                                                  for: selection.activity.id, childID: child.id)
                            })
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(28)
                .task(id: selection.activity.id) { await state.prepareTopicGuide(for: selection.activity, child: child) }
        }
        .onAppear(perform: refreshDay)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refreshDay() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in refreshDay() }
        .confirmationDialog("Take today off?", isPresented: $confirmDayOff, titleVisibility: .visible) {
            Button("Shift everything by a day") {
                if plan.freeDays(after: selectedDay, child: child).isEmpty { confirmShift = true } else { chooseFreeDay = true }
            }
            if !plan.daysAfter(selectedDay).isEmpty {
                Button("Move to another day") { chooseMoveDay = true }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("It won’t count as skipped.")
        }
        .confirmationDialog("Move today to", isPresented: $chooseMoveDay, titleVisibility: .visible) {
            ForEach(plan.daysAfter(selectedDay), id: \.self) { day in
                Button(plan.date(for: day).formatted(.dateTime.weekday(.wide).day().month(.abbreviated))) {
                    takeDayOff(.move(to: day))
                }
            }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Add a learning day?", isPresented: $chooseFreeDay, titleVisibility: .visible) {
            ForEach(plan.freeDays(after: selectedDay, child: child), id: \.self) { day in
                Button(plan.date(for: day).formatted(.dateTime.weekday(.wide).day().month(.abbreviated))) {
                    takeDayOff(.shift(freeDay: day))
                }
            }
            Button("No, use next week") { takeDayOff(.shift(freeDay: nil)) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(lastShiftDayName == nil ? "Pick a free day for today’s tasks, or they go to next week."
                 : "Every day moves one day later. Pick a free day to catch up, or \(lastShiftDayName!)’s tasks go to next week.")
        }
        .confirmationDialog("Shift everything by a day?", isPresented: $confirmShift, titleVisibility: .visible) {
            Button("Shift") { takeDayOff(.shift(freeDay: nil)) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(lastShiftDayName == nil ? "Today’s tasks go to next week."
                 : "Every day moves one day later. \(lastShiftDayName!)’s tasks go to next week.")
        }
        .onChange(of: selectedDate) { _, _ in
            activeSubject = nil
            feedbackPrompt = nil
            dayOffUndo = nil
            showCompleted = false
            wrapUpRequest = nil
            completingActivities.removeAll()
        }
        .onDisappear {
            completingActivities.removeAll()
            wrapUpRequest = nil
        }
        // Once every task for the day is ticked off, show the same "Learning, wrapped up." pop-up as the week
        // page.
        .task(id: wrapUpRequest?.id) {
            guard let summary = wrapUpRequest else { return }
            do { try await Task.sleep(for: .milliseconds(reduceMotion ? 180 : 450)) }
            catch { return }
            guard !Task.isCancelled, selectedDay == summary.day, day.isComplete else { return }
            withAnimation(.easeOut(duration: 0.22)) { state.dailyWrapUp = summary }
            wrapUpRequest = nil
        }
        .sensoryFeedback(.success, trigger: completionFeedback)
        .sensoryFeedback(.selection, trigger: undoFeedback)
        .sensoryFeedback(.selection, trigger: selectedDate)
    }

    private var weekCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(child.programmeText).scaledFont(14, weight: .medium, maxScale: 1.2)
                .lineLimit(1).minimumScaleFactor(0.75)
                .padding(.horizontal, 12).padding(.vertical, 5)
                .background(Theme.surface, in: Capsule())
            if plan.days.isEmpty, let start = startsLater {
                Text("Learning starts \(start.formatted(.dateTime.weekday(.wide).day().month(.wide))).")
                    .bodyText().padding(.vertical, 12)
            } else if plan.days.isEmpty {
                Text("A little room to find your rhythm.").bodyText().padding(.vertical, 12)
            } else {
                rhythm
            }
            Text("\(plan.days.count) learning days")
                .scaledFont(11, maxScale: 1.25)
                .foregroundStyle(Theme.warmText)
                .frame(maxWidth: .infinity, alignment: .leading).frame(minHeight: 32)
            if let planNote {
                Label(planNote, systemImage: "sparkles")
                    .scaledFont(13, maxScale: 1.25)
                    .foregroundStyle(Theme.ink.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.surface.opacity(0.7), in: .rect(cornerRadius: 16))
                    .accessibilityLabel("Why this plan: \(planNote)")
            }
            if !isToday {
                Button("Back to today") { withAnimation(motion) { selectedDate = today } }
                    .scaledFont(12, weight: .medium, maxScale: 1.2)
                    .foregroundStyle(Theme.warmText).buttonStyle(.plain)
                    .frame(maxWidth: .infinity, minHeight: 32)
                    .accessibilityIdentifier("home.backToToday")
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.pink, in: .rect(cornerRadius: 28))
        .overlay(alignment: .topTrailing) {
            HomeMascotIllustration()
                .frame(width: 128)
                .alignmentGuide(.top) { $0.height * HomeMascotIllustration.cardEdge }
                .offset(x: -6)
                .accessibilityHidden(true).allowsHitTesting(false)
        }
    }

    
    private var rhythm: some View {
        GeometryReader { geometry in
            let count = CGFloat(max(1, plan.days.count))
            let width = plan.days.count <= 4
                ? min(82, max(48, (geometry.size.width - (count - 1) * 6 - 6) / count))
                : 74

            ScrollViewReader { scrollProxy in
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(Array(plan.days.enumerated()), id: \.element) { index, name in
                            let date = plan.date(for: name)
                            let selected = Calendar.current.isDate(date, inSameDayAs: selectedDate)

                            Button {
                                withAnimation(motion) {
                                    selectedDate = date
                                }
                            } label: {
                                VStack(spacing: 6) {
                                    Text(name.uppercased())
                                        .scaledFont(17, weight: .heavy, maxScale: 1.15)

                                    Capsule()
                                        .fill(Color(hex: 0xF0959F))
                                        .frame(width: 22, height: 5)

                                    Text(LearningProgress.duration(plan.minutes(on: name)))
                                        .scaledFont(14, weight: .medium, maxScale: 1.2)
                                        .foregroundStyle(Theme.secondary)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.65)
                                }
                                .frame(width: width, height: 76)
                                .background(Theme.surface, in: .rect(cornerRadius: 14))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 14)
                                        .strokeBorder(
                                            selected ? HomePalette.coral.opacity(0.85) : .clear,
                                            lineWidth: 1.25
                                        )
                                }
                                .shadow(
                                    color: HomePalette.coral.opacity(selected ? 0.08 : 0),
                                    radius: 4,
                                    y: 2
                                )
                                .rotationEffect(.degrees([-3, 2, -2, 3][index % 4]))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(
                                "\(date.formatted(.dateTime.weekday(.wide))), \(LearningProgress.duration(plan.minutes(on: name))) planned"
                            )
                            .accessibilityAddTraits(selected ? .isSelected : [])
                            .accessibilityIdentifier("home.day.\(name)")
                            .id(name)
                        }
                    }
                    .padding(.horizontal, 3)
                    .padding(.vertical, 7)
                    // Center the cards when there are 3 or fewer days.
                    .frame(
                        minWidth: plan.days.count <= 3 ? geometry.size.width : 0,
                        alignment: .center
                    )
                }
                .scrollIndicators(.hidden)
                .onAppear {
                    scrollProxy.scrollTo(selectedDay, anchor: .center)
                }
                .onChange(of: selectedDate) { _, _ in
                    withAnimation(motion) {
                        scrollProxy.scrollTo(selectedDay, anchor: .center)
                    }
                }
            }
        }
        .frame(height: 90)
    }


    private var todoHeading: some View {
        HStack(alignment: .center, spacing: 11) {
            completionRing
            VStack(alignment: .leading, spacing: 3) {
                Text(isToday ? "Today’s to-dos" : "\(fullDay)’s to-dos")
                    .scaledFont(22, weight: .heavy, maxScale: 1.2).tracking(-0.6)
                    .accessibilityAddTraits(.isHeader)
                Text(todoSubtitle)
                    .scaledFont(12, maxScale: 1.3).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true).contentTransition(.numericText())
            }
            Spacer(minLength: 0)
            Button { showTaskEditor = true } label: {
                Image(systemName: "plus").scaledFont(24, weight: .medium)
                    .foregroundStyle(HomePalette.plusInk)
                    .frame(width: 52, height: 52)
                    .background(HomePalette.plusFill, in: Circle())
                    .overlay(Circle().strokeBorder(HomePalette.plusRing, lineWidth: 2))
                    .shadow(color: HomePalette.plusInk.opacity(0.10), radius: 6, y: 2)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add a learning activity")
            .accessibilityIdentifier("home.addActivity")
        }
    }

    private var completionRing: some View {
        ZStack {
            Circle().strokeBorder(HomePalette.taskAccent.opacity(0.15), lineWidth: 5)
            Circle().trim(from: 0, to: completedFraction)
                .stroke(HomePalette.taskAccent, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90)).padding(2.5)
            Text("\(day.completed.count)/\(activities.count)")
                .scaledFont(13, weight: .bold, maxScale: 1.2).monospacedDigit()
                .minimumScaleFactor(0.6).lineLimit(1).padding(7)
                .contentTransition(.numericText())
        }
        .frame(width: 48, height: 48)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(day.completed.count) of \(activities.count) activities complete")
    }

    private var checklist: some View {
        VStack(alignment: .leading, spacing: 16) {
            if homeTasks.isEmpty, let start = startsLater, child.isBeforeStart(selectedDate) {
                Text("Learning starts \(start.formatted(.dateTime.weekday(.wide).day().month(.wide))). Nothing to do before then.")
                    .bodyText().foregroundStyle(Theme.secondary)
                    .padding(20).frame(maxWidth: .infinity, alignment: .leading)
                    .background(HomePalette.taskSurface, in: .rect(cornerRadius: 22))
            } else if homeTasks.isEmpty, plan.offDays.contains(selectedDay) {
                // The heading already says "Day off · rest well".
                EmptyView()
            } else if homeTasks.isEmpty {
                Text("Nothing planned for \(isToday ? "today" : fullDay.lowercased()). Add an idea whenever you’re ready.")
                    .bodyText().foregroundStyle(Theme.secondary)
                    .padding(20).frame(maxWidth: .infinity, alignment: .leading)
                    .background(HomePalette.taskSurface, in: .rect(cornerRadius: 22))
            } else {
                ForEach(homeTasks.filter { !$0.activity.isDone || completingActivities.contains($0.id) }) { task in
                    let completing = completingActivities.contains(task.id)
                    subjectCard(task).id(task.id)
                        .transition(reduceMotion ? .opacity : .asymmetric(
                            insertion: .opacity.combined(with: .move(edge: .top)),
                            removal: .opacity.combined(with: .move(edge: .trailing)).combined(with: .scale(scale: 0.96))))
                        .task(id: completing) {
                            guard completing else { return }
                            // Let the tick draw before removal; this task is cancelled when its row leaves Home.
                            do { try await Task.sleep(for: .milliseconds(reduceMotion ? 180 : 280)) }
                            catch { return }
                            guard !Task.isCancelled, completingActivities.contains(task.id) else { return }
                            withAnimation(motion) { _ = completingActivities.remove(task.id) }
                            if completingActivities.isEmpty { requestWrapUpIfFinished(in: plan) }
                        }
                }
                if !completedTasks.isEmpty {
                    Button {
                        withAnimation(motion) { showCompleted.toggle() }
                    } label: {
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                            Text("Completed · \(completedTasks.count)").cardTitle()
                            Spacer()
                            Image(systemName: "chevron.down").accessibilityHidden(true).rotationEffect(.degrees(showCompleted ? 180 : 0))
                        }
                        .foregroundStyle(Theme.secondary).frame(minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("home.completed")
                    .accessibilityValue(showCompleted ? "Expanded" : "Collapsed")
                    if showCompleted {
                        ForEach(completedTasks) { task in
                            subjectCard(task).id(task.id).opacity(0.75)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                }
            }
        }
    }

    /// A plain to-do row inside the subject's coloured box: tick on the left, topic name beside it.
    /// Tapping the tick completes the task; tapping the box opens its description.
    private func subjectCard(_ task: HomeLearningTask) -> some View {
        let index = task.subjectIndex
        let palette = SubjectCardPalette.all[index % SubjectCardPalette.all.count]
        let finished = task.activity.isDone
        let completing = completingActivities.contains(task.id)
        let tickMotion: Animation = reduceMotion ? .easeOut(duration: 0.15) : .smooth(duration: 0.2)
        return HStack(spacing: 8) {
            Button { toggle(task.activity) } label: {
                // Both symbols share a fixed box, so the check never changes the button's layout or position.
                ZStack {
                    Image(systemName: "circle").opacity(finished ? 0 : 1)
                    Image(systemName: "checkmark.circle.fill")
                        .opacity(finished ? 1 : 0)
                        .scaleEffect(finished || reduceMotion ? 1 : 0.65)
                }
                .scaledFont(26, weight: .regular)
                .foregroundStyle(palette.ink)
                .frame(width: 28, height: 28)
                .animation(tickMotion, value: finished)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(completing)
            .accessibilityLabel(finished ? "Mark \(task.activity.title) not complete" : "Mark \(task.activity.title) complete")
            .accessibilityIdentifier("home.tick.\(task.id)")

            Button {
                activeSubject = HomeSubjectSelection(activity: task.activity)
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    if let label = task.activity.taskType?.label {
                        Label(label, systemImage: "arrow.counterclockwise")
                            .scaledFont(12, weight: .semibold, maxScale: 1.2)
                            .foregroundStyle(palette.ink.opacity(0.8))
                    }
                    Text(task.activity.title)
                        .scaledFont(18, weight: .semibold, maxScale: 1.25)
                        .foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 18)
                    .frame(minHeight: 72)
                    .contentShape(Rectangle())
            }
            .buttonStyle(HomeSubjectPressStyle(reduceMotion: reduceMotion))
            .disabled(completing)
            .accessibilityLabel([task.activity.title, task.subjectName, task.activity.taskType?.label]
                .compactMap { $0 }.joined(separator: ", "))
            .accessibilityValue(finished ? "Completed" : "Not complete")
            .accessibilityHint("Open the task description")
            .accessibilityIdentifier("home.activity.\(task.id)")
        }
        .padding(.leading, 12).padding(.trailing, 18)
        .background {
            ZStack(alignment: .trailing) {
                palette.paper
                Image(systemName: SubjectCardPalette.symbol(for: task.subjectName))
                    .scaledFont(62, weight: .ultraLight)
                    .foregroundStyle(palette.ink.opacity(0.08))
                    .rotationEffect(.degrees(-15))
                    .padding(.trailing, 16)
                    .accessibilityHidden(true)
            }
            .clipShape(RoundedRectangle(cornerRadius: 27))
        }
        .overlay(RoundedRectangle(cornerRadius: 27).strokeBorder(Theme.surface.opacity(0.9), lineWidth: 1.5))
        .shadow(color: palette.ink.opacity(0.06), radius: 6, y: 3)
        .rotationEffect(.degrees(reduceMotion ? 0 : (index.isMultiple(of: 2) ? -0.6 : 0.6)))
        .padding(.horizontal, 3)
    }

    private func toggle(_ activity: WeekActivity) {
        guard !completingActivities.contains(activity.id) else { return }
        var updated = plan
        guard let index = updated.activities.firstIndex(where: { $0.id == activity.id }) else { return }
        let completing = !updated.activities[index].isDone
        wrapUpRequest = nil
        if completing {
            // Keep saving outside the tick's animation transaction so page labels do not morph into the task row.
            completingActivities.insert(activity.id)
            updated.activities[index].setCompleted(true)
            state.saveWeek(updated, for: child.id)
            completionFeedback += 1
            let done = updated.activities[index]
            withAnimation(motion) { feedbackPrompt = state.asksFeedbackAfterTicking(done) ? done : nil }
        } else {
            withAnimation(motion) {
                updated.activities[index].setCompleted(false)
                state.saveWeek(updated, for: child.id)
                undoFeedback += 1
                if feedbackPrompt?.id == activity.id { feedbackPrompt = nil }
            }
        }
    }

    /// The last learning day after today: its tasks have no later day when everything shifts. Nil when today is
    /// the last one.
    private var lastShiftDayName: String? {
        let later = plan.daysAfter(selectedDay).filter { child.learningDays.contains($0) }
        guard let last = later.last else { return nil }
        return WeeklyPlan.fullDayNames[WeeklyPlan.dayNames.firstIndex(of: last) ?? 0]
    }

    /// "Take today off": shifts the week by a day or moves the whole day, and offers an undo.
    private func takeDayOff(_ choice: AppState.DayOffChoice) {
        guard let (result, before) = state.takeDayOff(for: child.id, today: .now, choice) else { return }
        let message: String
        switch choice {
        case .move(let target):
            message = "Moved to \(WeeklyPlan.fullDayNames[WeeklyPlan.dayNames.firstIndex(of: target) ?? 0])"
        case .shift(let freeDay?):
            message = "Shifted a day · \(WeeklyPlan.fullDayNames[WeeklyPlan.dayNames.firstIndex(of: freeDay) ?? 0]) added"
        case .shift(nil):
            message = result.dropped.isEmpty ? "Shifted a day" : "Shifted a day · \(result.dropped.count) to next week"
        }
        withAnimation(motion) {
            feedbackPrompt = nil
            dayOffUndo = (before, message)
        }
    }

    /// Removes just this day's occurrence of the task. Repeats on other days stay.
    private func delete(_ activity: WeekActivity) {
        var updated = plan
        guard let index = updated.activities.firstIndex(where: { $0.id == activity.id }),
              let removed = updated.removeForDay(activity.id) else { return }
        withAnimation(motion) {
            removedIndex = index
            removedActivity = removed
            state.saveWeek(updated, for: child.id)
            wrapUpRequest = nil
            undoFeedback += 1
        }
    }

    private func undoRemoval() {
        guard let removedActivity, !plan.activities.contains(where: { $0.id == removedActivity.id }) else { return }
        var updated = plan
        updated.activities.insert(removedActivity, at: min(removedIndex, updated.activities.count))
        withAnimation(motion) {
            state.saveWeek(updated, for: child.id)
            selectedDate = Calendar.current.startOfDay(for: removedActivity.date)
            self.removedActivity = nil
            wrapUpRequest = nil
            undoFeedback += 1
        }
    }

    /// Same rule as the week page: show the wrap-up once nothing is left to do and something was completed.
    private func requestWrapUpIfFinished(in updated: WeeklyPlan) {
        let dayTasks = updated.activities(on: selectedDay).filter { Calendar.current.isDate($0.date, inSameDayAs: selectedDate) }
        guard !dayTasks.isEmpty, dayTasks.allSatisfy(\.isDone) else { return }
        wrapUpRequest = updated.learningSummary(on: selectedDay, childName: child.displayName)
    }

    private func refreshDay() {
        let newToday = Calendar.current.startOfDay(for: .now)
        if today != newToday { today = newToday; selectedDate = newToday }
        state.prepareHomeWeek(for: child.id, today: newToday)
        state.prepareTopicGuides(for: child.id, today: newToday)
        state.syncInsightNotifications(today: .now)
    }

    /// The child's chosen start, while it is still ahead.
    private var startsLater: Date? {
        guard let start = child.startDate, Calendar.current.startOfDay(for: start) > today else { return nil }
        return start
    }

    /// The weekly look back (weekend and Monday).
    private var weeklySummary: WeeklySummary? { state.weeklySummary(for: child.id, today: today) }

    /// Habits the parent should hear about, such as a subject skipped day after day.
    private var insights: [LearningInsight] { state.learningInsights(for: child.id, today: today) }

    /// "Why this plan", shown once Smart planning has learned enough about the child.
    private var planNote: String? { state.planNote(for: child.id, today: today) }
}

#Preview("Home") {
    HomeView()
        .environment(AppState())
}
