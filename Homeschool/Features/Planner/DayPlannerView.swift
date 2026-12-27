import SwiftUI

/// "Your plan", opened from Progress: the tasks of one day at a time, to add, edit or remove.
struct DayPlannerView: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let child: Child
    /// Tells Progress which day was picked here.
    let onSelectDate: (Date) -> Void

    /// The page changes its own copy of the week. Every change is saved at once.
    @State private var plan: WeeklyPlan
    @State private var selectedDay: String
    @State private var taskEditor: TaskEditorRequest?
    @State private var showCompleted = false
    @State private var removedTask: WeekActivity?
    @State private var removedIndex = 0

    private struct TaskEditorRequest: Identifiable {
        let id = UUID()
        let activity: WeekActivity
        let isEditing: Bool
    }

    init(child: Child, plan: WeeklyPlan, day: String, onSelectDate: @escaping (Date) -> Void) {
        self.child = child
        self.onSelectDate = onSelectDate
        _plan = State(initialValue: plan)
        _selectedDay = State(initialValue: day)
    }

    private var remaining: [WeekActivity] { plan.remainingActivities(on: selectedDay) }
    private var completed: [WeekActivity] { plan.completedActivities(on: selectedDay) }
    private var plannedMinutes: Int { plan.minutes(on: selectedDay) }
    private var motion: Animation { reduceMotion ? .easeOut(duration: 0.18) : .spring(response: 0.38, dampingFraction: 0.88) }

    // MARK: - Page

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                backButton
                intro
                dayTiles
                    .padding(.horizontal, 12).padding(.vertical, 10)
                    .background(Theme.pink, in: .rect(cornerRadius: 28))
                dayHeading

                if remaining.isEmpty { emptyDay }
                VStack(spacing: 8) {
                    ForEach(remaining) { activity in
                        row(for: activity)
                            .transition(reduceMotion ? .opacity : .asymmetric(
                                insertion: .opacity.combined(with: .move(edge: .top)),
                                removal: .opacity.combined(with: .move(edge: .trailing)).combined(with: .scale(scale: 0.96))))
                    }
                }
                if !completed.isEmpty { completedSection }

                let extraMinutes = plannedMinutes - plan.hoursPerDay * 60
                if extraMinutes > 0 {
                    Text("This day is \(extraMinutes) min over your chosen rhythm. Adjust a task to make a little more room.")
                        .caption().foregroundStyle(Theme.warmText)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
        }
        .scrollTitleBar("Your plan")
        .scrollIndicators(.hidden)
        .background(Theme.background)
        .foregroundStyle(Theme.ink)
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .bottom, spacing: 0) { footer }
        .sheet(item: $taskEditor) { request in
            WeekTaskSheet(activity: request.activity, week: plan, isEditing: request.isEditing) { activity in
                save(activity, isEditing: request.isEditing)
            }
            .largeSheet()
        }
        .onAppear { state.saveWeek(plan, for: child.id) }
        .onChange(of: plan) { _, plan in state.saveWeek(plan, for: child.id) }
        .onChange(of: selectedDay) { _, day in
            showCompleted = false
            onSelectDate(plan.date(for: day))
        }
        .sensoryFeedback(.selection, trigger: selectedDay)
    }

    // MARK: - Top of the page

    private var backButton: some View {
        Button { dismiss() } label: {
            Image(systemName: "chevron.left").accessibilityHidden(true).scaledFont(16, weight: .semibold)
                .frame(width: 44, height: 44)
                .gatherGlass(in: Circle(), tint: Theme.lilac.opacity(0.4))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Back")
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Your plan").pageTitle()
            HStack(spacing: 6) {
                Text(child.displayName)
                Text("·")
                Text(plan.date(for: selectedDay).formatted(.dateTime.day().month(.abbreviated)))
                Spacer(minLength: 0)
                Label(LearningProgress.duration(plannedMinutes), systemImage: "clock")
                    .foregroundStyle(WeekStyle.purple)
            }
            .scaledFont(13, weight: .medium, maxScale: 1.25).foregroundStyle(Theme.secondary)
        }
        .padding(.bottom, 8)
    }

    private var dayTiles: some View {
        GeometryReader { geometry in
            let tileWidth = DayTile.width(dayCount: plan.days.count, rowWidth: geometry.size.width)
            ScrollViewReader { scrollProxy in
                ScrollView(.horizontal) {
                    HStack(spacing: DayTile.spacing) {
                        ForEach(Array(plan.days.enumerated()), id: \.element) { index, day in
                            DayTile(day: day, minutes: plan.minutes(on: day), index: index, width: tileWidth,
                                    isSelected: day == selectedDay) { selectedDay = day }
                                .id(day)
                        }
                        AddLearningDayButton(days: plan.days, onSelect: addLearningDay)
                    }
                    .padding(.horizontal, 3).padding(.vertical, 7)
                }
                .scrollIndicators(.hidden)
                .onAppear { scrollProxy.scrollTo(selectedDay, anchor: .center) }
                .onChange(of: selectedDay) { _, day in
                    withAnimation(reduceMotion ? nil : motion) { scrollProxy.scrollTo(day, anchor: .center) }
                }
            }
        }
        .frame(height: DayTile.rowHeight)
    }

    // MARK: - The day's tasks

    private var dayHeading: some View {
        let time = plannedMinutes == 0 ? "0h" : LearningProgress.duration(plannedMinutes)
        return VStack(alignment: .leading, spacing: 3) {
            Text("Your activities").sectionTitle()
            Text("\(time) learning" + (completed.isEmpty ? "" : " · \(remaining.count) left"))
                .scaledFont(14, maxScale: 1.2).foregroundStyle(WeekStyle.secondary)
        }
    }

    private func row(for activity: WeekActivity) -> some View {
        let subject = LearningProgress.subjectKey(activity.subject)
        let palette = SubjectCardPalette.at(child.subjectNames.firstIndex { LearningProgress.subjectKey($0) == subject } ?? 0)
        let edit = { taskEditor = TaskEditorRequest(activity: activity, isEditing: true) }
        return HStack(spacing: 0) {
            Button(action: edit) {
                HStack(spacing: 10) {
                    Text("\(activity.minutes) min")
                        .scaledFont(14, weight: .medium, maxScale: 1.2)
                        .foregroundStyle(palette.ink)
                        .frame(width: 62, height: 32)
                        .background(palette.paper, in: Capsule())
                        .overlay(Capsule().strokeBorder(palette.ink.opacity(0.14), lineWidth: 0.8))
                    VStack(alignment: .leading, spacing: 2) {
                        Text([activity.subject, activity.taskType?.label].compactMap(\.self).joined(separator: " · ").uppercased())
                            .scaledFont(9, weight: .medium, maxScale: 1.3).foregroundStyle(WeekStyle.secondary)
                        Text(activity.title).scaledFont(15, weight: .semibold, maxScale: 1.25)
                            .multilineTextAlignment(.leading)
                        if let time = startTime(of: activity) {
                            Text(time.formatted(date: .omitted, time: .shortened))
                                .scaledFont(11, maxScale: 1.2).foregroundStyle(WeekStyle.secondary)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Edit task")

            Menu {
                Button(action: edit) { Label("Edit activity", systemImage: "pencil") }
                Button(role: .destructive) { remove(activity) } label: {
                    Label("Remove from this day", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis").scaledFont(18, weight: .semibold)
                    .foregroundStyle(palette.ink).frame(width: 44, height: 44)
            }
            .accessibilityLabel("Options for \(activity.title)")
        }
        .padding(.leading, 14).padding(.trailing, 5).padding(.vertical, 12)
        .frame(minHeight: 52)
        .borderedCard(WeekStyle.taskGrey, cornerRadius: 20, border: Theme.surface, lineWidth: 0.8)
    }

    /// The task's own time. Without one, the tasks follow each other from the time the day starts, if that is set.
    private func startTime(of activity: WeekActivity) -> Date? {
        if let time = activity.time { return time }
        guard let dayStart = plan.startTimes[selectedDay] else { return nil }
        let earlierTasks = plan.activities(on: selectedDay).prefix { $0.id != activity.id }
        return Calendar.current.date(byAdding: .minute, value: Array(earlierTasks).totalMinutes, to: dayStart)
    }

    private var emptyDay: some View {
        let hasCompleted = !completed.isEmpty
        return VStack(spacing: 10) {
            Image(systemName: hasCompleted ? "checkmark.seal.fill" : "leaf")
                .scaledFont(30, weight: .light)
                .foregroundStyle(WeekStyle.purple)
                .frame(width: 62, height: 62)
                .background(WeekStyle.lavender, in: Circle())
            Text(hasCompleted ? "Learning, wrapped up." : "A little breathing room.")
                .scaledFont(20, weight: .bold, maxScale: 1.2)
            Text(hasCompleted ? "You’ve made room for the rest of your day." : "Tap + whenever you’re ready to add something.")
                .caption().multilineTextAlignment(.center)
            if hasCompleted {
                Button("View today’s summary") {
                    withAnimation(.easeOut(duration: 0.2)) {
                        state.dailyWrapUp = plan.learningSummary(on: selectedDay, childName: child.displayName)
                    }
                }
                .scaledFont(13, weight: .semibold, maxScale: 1.2)
                .foregroundStyle(WeekStyle.purple).frame(minHeight: 44)
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .borderedCard(cornerRadius: 20, border: WeekStyle.border, lineWidth: 0.8)
        .transition(.opacity)
    }

    private var completedSection: some View {
        VStack(spacing: 8) {
            Button {
                withAnimation(motion) { showCompleted.toggle() }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "checkmark.seal")
                    Text("\(completed.count) completed · \(completed.totalMinutes) min logged")
                        .scaledFont(12, weight: .medium, maxScale: 1.2)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down").accessibilityHidden(true)
                        .scaledFont(10, weight: .semibold)
                        .rotationEffect(.degrees(showCompleted ? 180 : 0))
                }
                .foregroundStyle(WeekStyle.secondary).frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(showCompleted ? "Expanded" : "Collapsed")
            if showCompleted {
                ForEach(completed) { completedRow(for: $0) }
            }
        }
    }

    private func completedRow(for activity: WeekActivity) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(WeekStyle.secondary)
            VStack(alignment: .leading, spacing: 3) {
                Text(activity.title).scaledFont(14, weight: .medium, maxScale: 1.2)
                Text("\(activity.minutes) min · \(activity.subject)").caption()
            }
            Spacer(minLength: 0)
            Button { undoCompletion(of: activity) } label: {
                Image(systemName: "arrow.uturn.backward")
                    .foregroundStyle(WeekStyle.purple).frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Undo completion of \(activity.title)")
        }
        .padding(.leading, 12).padding(.vertical, 4)
        .background(WeekStyle.field.opacity(0.6), in: .rect(cornerRadius: 12))
        .transition(.opacity)
    }

    // MARK: - Bottom of the page

    private var footer: some View {
        VStack(spacing: 8) {
            if let removedTask { removalNotice(for: removedTask) }
            Button {
                taskEditor = TaskEditorRequest(activity: WeekActivity(date: plan.date(for: selectedDay)), isEditing: false)
            } label: {
                Text("Add a task").frame(maxWidth: .infinity)
            }
            .buttonStyle(.primaryHomeschool)
            .accessibilityIdentifier("planner.addActivity")
            Text("Changes save automatically. Adjust anytime.")
                .scaledFont(11, maxScale: 1.2).foregroundStyle(WeekStyle.secondary)
        }
        .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 10)
        .background(LinearGradient(colors: [Theme.background.opacity(0), Theme.background, Theme.background],
                                   startPoint: .top, endPoint: .bottom))
    }

    private func removalNotice(for activity: WeekActivity) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "minus.circle.fill").foregroundStyle(WeekStyle.secondary)
            Text("Removed for \(WeeklyPlan.fullName(of: plan.day(for: activity.date)))")
                .scaledFont(12, weight: .medium, maxScale: 1.2)
            Spacer(minLength: 0)
            Button("Undo", action: undoRemoval)
                .scaledFont(13, weight: .semibold, maxScale: 1.2)
                .foregroundStyle(WeekStyle.purple)
                .frame(minWidth: 44, minHeight: 44)
        }
        .padding(.horizontal, 12)
        .background(WeekStyle.field, in: .rect(cornerRadius: 14))
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    // MARK: - Changing the week

    private func save(_ activity: WeekActivity, isEditing: Bool) {
        let day = plan.day(for: activity.date)
        if isEditing, let index = plan.activities.firstIndex(where: { $0.id == activity.id }) {
            plan.activities[index] = activity
            plan.includeLearningDay(day)
        } else {
            plan.add(activity)
        }
        selectedDay = day
    }

    private func remove(_ activity: WeekActivity) {
        guard let index = plan.activities.firstIndex(where: { $0.id == activity.id }) else { return }
        withAnimation(motion) {
            removedIndex = index
            removedTask = plan.activities.remove(at: index)
        }
    }

    private func undoRemoval() {
        guard let task = removedTask else { return }
        withAnimation(motion) {
            plan.activities.insert(task, at: min(removedIndex, plan.activities.count))
            removedTask = nil
            selectedDay = plan.day(for: task.date)
        }
    }

    private func undoCompletion(of activity: WeekActivity) {
        guard let index = plan.activities.firstIndex(where: { $0.id == activity.id }) else { return }
        withAnimation(motion) { plan.activities[index].setCompleted(false) }
    }

    private func addLearningDay(_ day: String) {
        guard let date = state.addLearningDay(day, for: child.id),
              let updated = state.currentWeek(for: child.id) else { return }
        plan = updated
        selectedDay = plan.day(for: date)
    }
}
