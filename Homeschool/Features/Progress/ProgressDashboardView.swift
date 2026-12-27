import SwiftUI

/// The Progress tab. Selecting another child starts a new page.
struct ProgressDashboardView: View {
    @Environment(AppState.self) private var state
    @State private var showAddChild = false

    var body: some View {
        ProgressPage(child: state.child, onAddChild: { showAddChild = true })
            .id(state.child.id)
            .fullScreenCover(isPresented: $showAddChild) { AddChildFlow() }
    }
}

// MARK: - ProgressPage

/// One child's progress: a chart of the week or month, its totals and a card for each subject.
private struct ProgressPage: View {
    @Environment(AppState.self) private var state
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let child: Child
    let onAddChild: () -> Void

    /// Used until the child's week has been saved for the first time.
    @State private var firstWeek: WeeklyPlan
    @State private var range = ProgressRange.week
    @State private var selectedDate = Calendar.current.startOfDay(for: .now)
    /// The bar that was tapped. Without one, the page sums up the whole week or month.
    @State private var selectedBucketID: String?
    @State private var expandedSubjectID: String?
    @State private var showPlanner = false
    @State private var completionFeedback = 0

    init(child: Child, onAddChild: @escaping () -> Void) {
        self.child = child
        self.onAddChild = onAddChild
        _firstWeek = State(initialValue: .firstWeek(for: child))
    }

    private var plan: WeeklyPlan { state.currentWeek(for: child.id) ?? firstWeek }
    private var selectedDay: String { plan.day(for: selectedDate) }
    private var timeline: ProgressTimeline {
        let savedWeeks = state.learningPlans(for: child.id)
        return ProgressTimeline(plans: savedWeeks.isEmpty ? [plan] : savedWeeks, range: range, selectedDate: selectedDate)
    }
    /// Only days of the current week can be planned.
    private var canPlanSelectedDay: Bool {
        let monday = Calendar.current.startOfDay(for: plan.weekStart)
        return selectedDate >= monday && selectedDate < Calendar.current.adding(days: 7, to: monday)
    }
    private var motion: Animation { reduceMotion ? .easeOut(duration: 0.15) : .spring(response: 0.38, dampingFraction: 0.86) }

    // MARK: - Page

    var body: some View {
        let timeline = timeline
        GeometryReader { geometry in
            ScrollViewReader { scrollProxy in
                ScrollView {
                    VStack(spacing: 0) {
                        VStack(alignment: .leading, spacing: 18) {
                            header
                            rangePicker(for: timeline)
                            LearningChart(timeline: timeline, range: range,
                                          height: min(218, max(170, geometry.size.height * 0.30)),
                                          selectedBucketID: selectedBucketID, onSelect: select)
                            Text("Tap a day. Watch its story unfold.")
                                .scaledFont(12, maxScale: 1.25)
                                .foregroundStyle(ProgressPalette.purple)
                                .frame(maxWidth: .infinity)
                                .padding(.top, -4)
                            rangeTotals(of: timeline)
                        }
                        .padding(.horizontal, TabPageLayout.horizontalInset)
                        .padding(.top, TabPageLayout.topInset)
                        .padding(.bottom, 24)

                        VStack(alignment: .leading, spacing: 28) {
                            details(of: timeline)
                            subjectSection(for: timeline)
                        }
                        .padding(.horizontal, 22).padding(.top, 24).padding(.bottom, 28)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fadingSheet()
                        .padding(.horizontal, 10)
                    }
                    .frame(maxWidth: 650)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
                .background(ProgressPalette.background.ignoresSafeArea())
                .scrollTitleBar("Progress")
                .onChange(of: expandedSubjectID) { _, subjectID in
                    guard let subjectID else { return }
                    withAnimation(reduceMotion ? nil : motion) { scrollProxy.scrollTo(subjectID, anchor: .top) }
                }
            }
        }
        .foregroundStyle(Theme.ink)
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(isPresented: $showPlanner) {
            DayPlannerView(child: child, plan: plan, day: selectedDay) { selectedDate = $0 }
        }
        .sensoryFeedback(.success, trigger: completionFeedback)
        .sensoryFeedback(.selection, trigger: selectedBucketID)
        .onAppear {
            state.prepareHomeWeek(for: child.id)
            if !canPlanSelectedDay { selectedDate = plan.date(for: selectedDay) }
            selectedBucketID = nil
        }
        .onChange(of: range) { _, _ in
            expandedSubjectID = nil
            selectedBucketID = nil
        }
    }

    private var header: some View {
        TabPageHeader(title: "Progress") {
            ChildSwitcherMenu(onAddChild: onAddChild) {
                HStack(spacing: 8) {
                    AvatarView(initials: child.displayName.firstLetter, size: 27)
                    Text(child.displayName).scaledFont(15, weight: .medium, maxScale: 1.2).lineLimit(1)
                    Image(systemName: "chevron.down").accessibilityHidden(true).scaledFont(10, weight: .semibold)
                }
                .padding(.leading, 6).padding(.trailing, 12).padding(.vertical, 7)
                .gatherGlass(in: Capsule())
            }
        }
    }

    /// Week or month, and the dates that are shown.
    private func rangePicker(for timeline: ProgressTimeline) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Picker("Progress range", selection: $range.animation(motion)) {
                ForEach(ProgressRange.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .gatherGlass(in: Capsule(), tint: Theme.lilac.opacity(0.25))
            .frame(width: 196)
            .frame(minHeight: 44)
            .accessibilityIdentifier("progress.range")
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 4) {
                Text("YOUR \(range.rawValue.uppercased())")
                    .scaledFont(9, weight: .semibold, maxScale: 1.2).tracking(1.7)
                Text(dateText(for: timeline.interval))
                    .scaledFont(12, weight: .medium, maxScale: 1.2)
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(ProgressPalette.purple)
        }
    }

    /// "December 2026" for a month; "21 to 27 Dec" or "28 Dec to 3 Jan" for a week.
    private func dateText(for interval: DateInterval) -> String {
        if range == .month { return selectedDate.formatted(.dateTime.month(.wide).year()) }
        let calendar = Calendar.current
        let lastDay = calendar.adding(days: -1, to: interval.end)
        let isOneMonth = calendar.isDate(interval.start, equalTo: lastDay, toGranularity: .month)
        let start = interval.start.formatted(isOneMonth ? .dateTime.day() : .dateTime.day().month(.abbreviated))
        return "\(start) to \(lastDay.formatted(.dateTime.day().month(.abbreviated)))"
    }

    // MARK: - Totals

    private func rangeTotals(of timeline: ProgressTimeline) -> some View {
        HStack(alignment: .top, spacing: 0) {
            total(LearningProgress.duration(timeline.loggedMinutes), caption: "Credited this \(range.name)")
            totalsDivider
            total(LearningProgress.duration(timeline.plannedMinutes), caption: "Planned this \(range.name)")
                .padding(.leading, 13)
            totalsDivider
            total("\(timeline.completionPercentage)%", caption: "Plan complete")
                .padding(.leading, 13)
        }
        .accessibilityIdentifier("progress.rangeTotals")
    }

    private var totalsDivider: some View {
        Rectangle().fill(ProgressPalette.purple.opacity(0.12)).frame(width: 1, height: 39)
    }

    private func total(_ value: String, caption: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(value).scaledFont(22, weight: .bold, maxScale: 1.15)
                .tracking(-0.7).lineLimit(1).minimumScaleFactor(0.65)
                .contentTransition(.numericText())
            Text(caption).scaledFont(9, maxScale: 1.2)
                .foregroundStyle(ProgressPalette.purple).lineLimit(1).minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: - The tapped day

    /// The numbers of the tapped day, or of the whole week or month.
    private func details(of timeline: ProgressTimeline) -> some View {
        let showsWholeRange = selectedBucketID == nil
        let dayName = WeeklyPlan.fullName(of: selectedDay)
        let bucket = timeline.buckets.first { $0.id == selectedBucketID }
        let creditedMinutes = showsWholeRange ? timeline.loggedMinutes : bucket?.loggedMinutes ?? 0
        let tasks = DayLearningProgress(activities: timeline.activities.filter {
            showsWholeRange || Calendar.current.isDate($0.date, inSameDayAs: selectedDate)
        })
        return VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 7) {
                    Text(LearningProgress.duration(creditedMinutes))
                        .scaledFont(46, weight: .bold, maxScale: 1.15)
                        .tracking(-2).lineLimit(1).minimumScaleFactor(0.6)
                        .contentTransition(.numericText())
                    Text("Credited · \(showsWholeRange ? "This \(range.name)" : dayName)")
                        .scaledFont(15, weight: .medium, maxScale: 1.25)
                    Text(showsWholeRange ? dateText(for: timeline.interval) : selectedDate.formatted(.dateTime.day().month(.wide)))
                        .scaledFont(13, maxScale: 1.25).foregroundStyle(Theme.muted)
                }
                Spacer(minLength: 0)
                if canPlanSelectedDay {
                    Button { showPlanner = true } label: { glassLabel("Plan") }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Plan \(dayName)")
                }
            }
            HStack(alignment: .top, spacing: 10) {
                detail(LearningProgress.duration(tasks.plannedMinutes), caption: "Planned")
                detail("\(tasks.completed.count) / \(tasks.activities.count)", caption: "Planned tasks done")
                detail(LearningProgress.duration(tasks.remainingMinutes), caption: "Left to explore")
            }
            Divider().overlay(Color(hex: 0xEEEEEE))
        }
    }

    private func detail(_ value: String, caption: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(value).scaledFont(19, weight: .bold, maxScale: 1.2)
                .tracking(-0.6).lineLimit(1).minimumScaleFactor(0.65)
                .contentTransition(.numericText())
            Text(caption).scaledFont(10, maxScale: 1.2).foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func glassLabel(_ title: String) -> some View {
        Text(title)
            .scaledFont(14, weight: .medium, maxScale: 1.2)
            .padding(.horizontal, 16).frame(height: 44)
            .gatherGlass(in: Capsule())
    }

    // MARK: - Subjects

    private func subjectSection(for timeline: ProgressTimeline) -> some View {
        // The cards count the tasks of the chosen week or month.
        var shownPlan = plan
        shownPlan.activities = timeline.activities
        let subjects = LearningProgress(plan: shownPlan, selectedSubjects: child.subjectNames,
                                        creditedActivities: timeline.creditedActivities).subjects
        return VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Subject progress").sectionTitle()
                    Spacer()
                    NavigationLink { SyllabusDashboardView() } label: { glassLabel("View syllabus") }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("progress.viewSyllabus")
                }
                Text("Pick a card. Explore your \(range.name).")
                    .scaledFont(13, maxScale: 1.25).foregroundStyle(Theme.muted)
            }
            ForEach(Array(subjects.enumerated()), id: \.element.id) { index, subject in
                SubjectLearningCard(
                    subject: subject, index: index, selectedDate: selectedDate, range: range,
                    canPlan: canPlanSelectedDay,
                    isExpanded: Binding(get: { expandedSubjectID == subject.id },
                                        set: { expandedSubjectID = $0 ? subject.id : nil }),
                    onToggle: toggle, onPlan: { showPlanner = true }, onFeedback: saveFeedback,
                    writtenGuide: { state.topicGuide(for: $0, child: child) })
                    .id(subject.id)
            }
            if subjects.isEmpty {
                Text("Your selected subjects will appear here when you build your weekly plan.").caption()
            }
        }
    }

    // MARK: - Actions

    private func select(_ bucket: ProgressChartBucket) {
        withAnimation(motion) {
            selectedBucketID = bucket.id
            selectedDate = bucket.date
        }
    }

    /// Ticks a task or opens it again. Ticking the last task of a day shows the day's wrap-up.
    private func toggle(_ activity: WeekActivity) {
        let isCompleting = !activity.isDone
        let savedWeek = withAnimation(motion) {
            let week = state.toggleLearningActivity(activity.id, for: child.id)
            if week != nil && isCompleting { completionFeedback += 1 }
            return week
        }
        guard isCompleting, let savedWeek else { return }
        let day = savedWeek.day(for: activity.date)
        if savedWeek.remainingActivities(on: day).isEmpty {
            withAnimation(.easeOut(duration: 0.2)) {
                state.dailyWrapUp = savedWeek.learningSummary(on: day, childName: child.displayName)
            }
        }
    }

    private func saveFeedback(for activity: WeekActivity, timeTaken: TimeTaken?, difficulty: TaskDifficulty?) {
        state.setFeedback(timeTaken: timeTaken, difficulty: difficulty, for: activity.id, childID: child.id)
    }
}

/// Purples used only on the Progress screen.
enum ProgressPalette {
    static let background = Color(hex: 0xE6DEFF)
    static let purple = Color(hex: 0x4430A5)
    static let logged = Color(hex: 0xA99BC9)
}

#Preview("Progress") {
    ProgressDashboardView()
        .environment(AppState())
}
