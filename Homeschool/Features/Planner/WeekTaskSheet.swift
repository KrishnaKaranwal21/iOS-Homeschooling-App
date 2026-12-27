import SwiftUI

/// The form that adds a task to the week or edits one. A new task can take its topic from the child's syllabus.
struct WeekTaskSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var state
    let week: WeeklyPlan
    let isEditing: Bool
    let onSave: (WeekActivity) -> Void

    /// The task as it was when the form opened.
    private let original: WeekActivity
    @State private var activity: WeekActivity
    @State private var startTime: TaskStartTime

    /// Nil until the parent switches between the syllabus and their own task.
    @State private var chosenSource: TaskSource?
    /// The parent's own title, kept while they look at the syllabus.
    @State private var ownTitle = ""
    @State private var showTopicPicker = false

    @State private var openTimeField: TimeField?
    @State private var remindersAreOff = false

    /// Where a new task's topic comes from: the child's NIOS syllabus, or typed in by the parent.
    private enum TaskSource { case syllabus, own }

    /// The two times that can be set with the wheel.
    private enum TimeField: Identifiable {
        case learning, help
        var id: Self { self }
    }

    init(activity: WeekActivity, week: WeeklyPlan, isEditing: Bool, onSave: @escaping (WeekActivity) -> Void) {
        self.week = week
        self.isEditing = isEditing
        self.onSave = onSave
        original = activity
        let nineOClock = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: activity.date)!
        _activity = State(initialValue: activity)
        _startTime = State(initialValue: TaskStartTime(date: activity.time ?? nineOClock, isSet: activity.time != nil))
    }

    private var title: String { activity.title.trimmed }
    /// The child's subjects, and the task's own subject when an older task uses another one.
    private var subjectOptions: [String] {
        var subjects = state.child.subjectNames
        let current = activity.subject.trimmed
        if isEditing || activity.syllabusTopicID != nil, !current.isEmpty, !subjects.contains(current) {
            subjects.append(current)
        }
        return subjects
    }

    // MARK: - Syllabus or own task

    private var syllabusSubjects: [SyllabusSubject] {
        NIOSSyllabus.selectedSubjects(for: state.child).filter(\.hasOutline)
    }
    /// Only a new task offers the syllabus. Editing a task, or planning a topic, shows the plain form.
    private var canPickFromSyllabus: Bool {
        !isEditing && original.syllabusTopicID == nil && !syllabusSubjects.isEmpty
    }
    private var source: TaskSource { chosenSource ?? (canPickFromSyllabus ? .syllabus : .own) }
    private var syllabusSubject: SyllabusSubject? {
        let key = NIOSSyllabus.subjectKey(activity.subject)
        return syllabusSubjects.first { NIOSSyllabus.subjectKey($0.name) == key } ?? syllabusSubjects.first
    }

    private func switchSource(to newSource: TaskSource) {
        guard newSource != source else { return }
        withAnimation(.snappy(duration: 0.25)) {
            switch newSource {
            case .syllabus:
                ownTitle = activity.title
                activity.title = ""
                if let syllabusSubject { activity.subject = syllabusSubject.name }
            case .own:
                activity.syllabusTopicID = nil
                activity.title = ownTitle
            }
            chosenSource = newSource
        }
    }

    private func chooseSyllabusSubject(_ name: String) {
        guard name != activity.subject else { return }
        activity.subject = name
        activity.syllabusTopicID = nil
        activity.title = ""
    }

    private func choose(_ topic: SyllabusTopic, in subject: SyllabusSubject) {
        activity.subject = subject.name
        activity.title = topic.title
        activity.syllabusTopicID = topic.id
        showTopicPicker = false
    }

    // MARK: - Page

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if canPickFromSyllabus { sourcePicker }
                    if source == .syllabus, let subject = syllabusSubject {
                        SyllabusTopicCard(subject: subject, topicID: activity.syllabusTopicID, subjects: syllabusSubjects,
                                          onChooseSubject: chooseSyllabusSubject,
                                          onChooseTopic: { showTopicPicker = true })
                    } else {
                        OwnTaskCard(title: $activity.title, subject: $activity.subject, subjects: subjectOptions,
                                    level: state.child.level)
                    }
                    Text("When").sectionTitle().padding(.top, 2)
                    TaskScheduleCard(activity: $activity, startTime: $startTime, week: week)
                    HStack(spacing: 10) {
                        timeButton("Learning time", minutes: activity.minutes, detail: "Total activity time", opens: .learning)
                        timeButton("Your help", minutes: activity.helpMinutes, detail: "Part of the \(activity.minutes) min", opens: .help)
                    }
                    TaskDetailsCard(activity: $activity, startTime: $startTime, remindersAreOff: remindersAreOff)
                }
                .padding(.horizontal, 20).padding(.bottom, 12)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
        .foregroundStyle(Theme.ink)
        .background(Theme.background)
        .safeAreaInset(edge: .bottom, spacing: 0) { saveFooter }
        .sheet(item: $openTimeField) { field in
            timeWheel(for: field)
                .presentationDetents([.height(310)])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showTopicPicker) {
            if let subject = syllabusSubject {
                SyllabusTopicPicker(subject: subject, childID: state.child.id, selectedID: activity.syllabusTopicID) {
                    choose($0, in: subject)
                }
                .presentationDragIndicator(.visible)
            }
        }
        .onChange(of: activity.reminder) { _, isOn in
            guard isOn else { return }
            Task {
                let isAllowed = await AppNotifications.requestAuthorization()
                remindersAreOff = !isAllowed
                if !isAllowed { activity.reminder = false }
            }
        }
        .onChange(of: activity.minutes) { _, minutes in
            activity.helpMinutes = min(activity.helpMinutes, minutes)
        }
        .onAppear(perform: useChildsSubject)
    }

    private var header: some View {
        HStack {
            Text(isEditing ? "Edit task" : "Add task").detailTitle()
            Spacer()
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .scaledFont(22, weight: .regular)
                    .foregroundStyle(Theme.ink)
                    .frame(width: 38, height: 38)
                    .gatherGlass(in: Circle(), tint: Theme.lilac.opacity(0.35))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close task")
        }
        .padding(.horizontal, 22).padding(.top, 26).padding(.bottom, 12)
    }

    /// A new task starts with one of the child's own subjects.
    private func useChildsSubject() {
        let subjects = state.child.subjectNames
        guard !isEditing, activity.syllabusTopicID == nil, !subjects.isEmpty, !subjects.contains(activity.subject) else { return }
        let key = LearningProgress.subjectKey(activity.subject)
        activity.subject = subjects.first { LearningProgress.subjectKey($0) == key } ?? subjects[0]
    }

    // MARK: - From the syllabus or typed in

    private var sourcePicker: some View {
        HStack(spacing: 4) {
            sourceOption("From syllabus", symbol: "books.vertical", for: .syllabus)
            sourceOption("My own", symbol: "pencil", for: .own)
        }
        .padding(4)
        .background(WeekStyle.field, in: Capsule())
        .padding(.bottom, 2)
    }

    private func sourceOption(_ title: String, symbol: String, for option: TaskSource) -> some View {
        let isSelected = source == option
        return Button { switchSource(to: option) } label: {
            Label(title, systemImage: symbol)
                .scaledFont(14, weight: .semibold, maxScale: 1.2)
                .foregroundStyle(isSelected ? Theme.ink : WeekStyle.secondary)
                .frame(maxWidth: .infinity).frame(height: 38)
                .background(isSelected ? Theme.surface : Color.clear, in: Capsule())
                .shadow(color: .black.opacity(isSelected ? 0.06 : 0), radius: 3, y: 1)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - Learning time and help

    private func timeButton(_ title: String, minutes: Int, detail: String, opens field: TimeField) -> some View {
        Button { openTimeField = field } label: {
            DurationTile(title: title, minutes: minutes, detail: detail, showsArrow: true)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title), \(minutes) minutes")
    }

    private func timeWheel(for field: TimeField) -> some View {
        let isLearning = field == .learning
        let choices = isLearning ? stride(from: 5, through: 480, by: 5) : stride(from: 0, through: activity.minutes, by: 5)
        return VStack(alignment: .leading, spacing: 14) {
            Text(isLearning ? "Learning time" : "Your help").sectionTitle()
            Text(isLearning ? "Total time for this activity." : "Your help is included in the learning time.").caption()
            Picker("Minutes", selection: isLearning ? $activity.minutes : $activity.helpMinutes) {
                ForEach(Array(choices), id: \.self) { Text("\($0) min").tag($0) }
            }
            .pickerStyle(.wheel).frame(height: 120)
            Button("Done") { openTimeField = nil }.buttonStyle(.primaryHomeschool)
        }
        .padding(24)
        .background(Theme.background)
    }

    // MARK: - Save

    private var saveFooter: some View {
        VStack(spacing: 6) {
            Button(action: save) {
                Text(isEditing ? "Save activity" : "Add to your week")
                    .scaledFont(16, weight: .semibold, maxScale: 1.2)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity).frame(height: 46)
                    .background(Theme.buttonFill.opacity(title.isEmpty ? 0.45 : 1), in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(title.isEmpty || (activity.reminder && !startTime.isSet))
            Text("Changes save to your weekly plan.")
                .scaledFont(11, maxScale: 1.2)
                .foregroundStyle(WeekStyle.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 10)
        .background(Theme.background)
    }

    private func save() {
        activity.title = title
        activity.time = startTime.isSet ? startTime.date : nil
        // With a new title or subject, a task no longer belongs to the syllabus topic it was planned from.
        let hasPickedTopic = source == .syllabus && activity.syllabusTopicID != nil
        if !hasPickedTopic, activity.title != original.title || activity.subject != original.subject {
            activity.syllabusTopicID = nil
        }
        activity.isSyllabusGenerated = false
        onSave(activity)
        dismiss()
    }
}
