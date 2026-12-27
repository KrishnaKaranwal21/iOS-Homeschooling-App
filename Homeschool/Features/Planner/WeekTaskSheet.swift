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
    @State private var hasTime: Bool
    @State private var startTime: Date

    /// Nil until the parent switches between the syllabus and their own task.
    @State private var chosenSource: TaskSource?
    /// The parent's own title, kept while they look at the syllabus.
    @State private var ownTitle = ""
    @State private var showTopicPicker = false

    @State private var showDate = false
    @State private var showTime = false
    @State private var showSteps: Bool
    @State private var showNotes: Bool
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
        _hasTime = State(initialValue: activity.time != nil)
        _startTime = State(initialValue: activity.time ?? nineOClock)
        _showSteps = State(initialValue: !activity.smallSteps.isEmpty)
        _showNotes = State(initialValue: !activity.notes.isEmpty)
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
                    switch source {
                    case .syllabus: syllabusCard
                    case .own: ownTaskCard
                    }
                    Text("When").sectionTitle().padding(.top, 2)
                    scheduleCard
                    HStack(spacing: 10) {
                        timeButton("Learning time", minutes: activity.minutes, detail: "Total activity time", opens: .learning)
                        timeButton("Your help", minutes: activity.helpMinutes, detail: "Part of the \(activity.minutes) min", opens: .help)
                    }
                    detailsCard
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

    // MARK: - What: from the syllabus or typed in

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

    private var ownTaskCard: some View {
        greyCard("ACTIVITY", spacing: 10) {
            // While the title is empty, the subject's first topic shows as an example. The field starts with one line
            // and grows with the title, so the cursor sits on the same line as the example.
            TextField(TaskIdeas.titles(for: activity.subject, level: state.child.level).first ?? "",
                      text: $activity.title, axis: .vertical)
                .scaledFont(28, weight: .bold, maxScale: 1.2)
                .lineLimit(1...4)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel("Activity name")
            subjectMenu(subjectOptions, selection: $activity.subject, symbol: ownTaskSymbol)
        }
    }

    private var ownTaskSymbol: String {
        switch activity.subject.lowercased() {
        case "coding", "computer skills": "chevron.left.forwardslash.chevron.right"
        case "maths": "function"
        case "science": "flask"
        case "art & craft": "paintpalette"
        default: "book"
        }
    }

    private var syllabusCard: some View {
        let subject = syllabusSubject
        let topic = subject?.topics.first { $0.id == activity.syllabusTopicID }
        let subjectName = Binding(get: { subject?.name ?? activity.subject }, set: chooseSyllabusSubject)
        return greyCard("SYLLABUS TOPIC", spacing: 12) {
            subjectMenu(syllabusSubjects.map(\.name), selection: subjectName,
                        symbol: SubjectCardPalette.symbol(for: subjectName.wrappedValue))
            Button { showTopicPicker = true } label: {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        if let topic {
                            if let chapter = subject?.chapters.first(where: { $0.topics.contains(topic) }) {
                                Text(chapter.title)
                                    .scaledFont(12, weight: .medium, maxScale: 1.25)
                                    .foregroundStyle(WeekStyle.secondary).lineLimit(1)
                            }
                            Text(topic.title)
                                .scaledFont(24, weight: .bold, maxScale: 1.2)
                                .multilineTextAlignment(.leading)
                        } else {
                            Text("Choose a topic")
                                .scaledFont(24, weight: .bold, maxScale: 1.2)
                                .foregroundStyle(WeekStyle.secondary.opacity(0.7))
                        }
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.up.chevron.down").accessibilityHidden(true)
                        .scaledFont(14, weight: .semibold)
                        .foregroundStyle(WeekStyle.secondary)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.surface, in: .rect(cornerRadius: 12))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(topic.map { "Topic, \($0.title)" } ?? "Choose a topic")
        }
    }

    private func greyCard<Content: View>(_ heading: String, spacing: CGFloat, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: spacing) {
            Text(heading)
                .scaledFont(11, weight: .semibold, maxScale: 1.2)
                .foregroundStyle(WeekStyle.secondary).tracking(0.5)
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(hex: 0xEEEEEE), in: .rect(cornerRadius: 16))
    }

    private func subjectMenu(_ subjects: [String], selection: Binding<String>, symbol: String) -> some View {
        Menu {
            Picker("Subject", selection: selection) {
                ForEach(subjects, id: \.self) { Text($0).tag($0) }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                Text(selection.wrappedValue)
                Image(systemName: "chevron.down").accessibilityHidden(true).scaledFont(11)
            }
            .scaledFont(14, weight: .medium, maxScale: 1.2)
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(Color(hex: 0xECEAF6), in: Capsule())
            .overlay(Capsule().strokeBorder(.white, lineWidth: 1))
        }
        .accessibilityLabel("Subject, \(selection.wrappedValue)")
    }

    // MARK: - When

    private var scheduleCard: some View {
        VStack(spacing: 0) {
            Button { withAnimation { showDate.toggle() } } label: {
                fieldRow("Date", value: activity.date.formatted(.dateTime.day().month(.abbreviated).year()))
            }
            .buttonStyle(.plain)
            if showDate {
                DatePicker("Activity date", selection: $activity.date, in: week.weekStart...week.weekEnd,
                           displayedComponents: .date)
                    .datePickerStyle(.graphical).labelsHidden()
            }
            line
            Menu {
                Button("Anytime") {
                    hasTime = false
                    showTime = false
                }
                Button("Choose a time", action: chooseTime)
            } label: {
                fieldRow("Time", value: hasTime ? startTime.formatted(date: .omitted, time: .shortened) : "Anytime")
            }
            if showTime && hasTime {
                DatePicker("Start time", selection: $startTime, displayedComponents: .hourAndMinute)
                    .padding(.vertical, 8)
            }
            line
            Menu {
                Picker("Repeat", selection: $activity.repeatRule) {
                    ForEach(ActivityRepeat.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
            } label: {
                fieldRow("Repeat", value: activity.repeatRule.rawValue)
            }
        }
        .padding(.horizontal, 14)
        .borderedCard(cornerRadius: 16, border: WeekStyle.border, lineWidth: 0.8)
    }

    private func chooseTime() {
        hasTime = true
        showTime = true
    }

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

    // MARK: - Reminder, steps and notes

    private var detailsCard: some View {
        VStack(spacing: 0) {
            Toggle("Reminder", isOn: $activity.reminder)
                .scaledFont(15, weight: .medium, maxScale: 1.2)
                .tint(WeekStyle.purple).padding(.vertical, 8)
            if remindersAreOff { reminderNote("Enable notifications in Settings to use reminders.") }
            if activity.reminder {
                reminderNote("Remind me at the task’s start time.")
                if !hasTime {
                    Button("Choose a time for the reminder", action: chooseTime)
                        .scaledFont(13, weight: .medium, maxScale: 1.2)
                        .padding(.bottom, 8)
                }
            }
            line
            textRow("Small steps", subtitle: "Break this activity into smaller steps", prompt: "One small step per line",
                    text: $activity.smallSteps, isOpen: $showSteps)
            line
            textRow("Notes", subtitle: "Materials or links", prompt: "Add materials, links or a note",
                    text: $activity.notes, isOpen: $showNotes)
        }
        .padding(.horizontal, 14)
        .borderedCard(cornerRadius: 16, border: WeekStyle.border, lineWidth: 0.8)
    }

    private func reminderNote(_ text: String) -> some View {
        Text(text).caption().frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 8)
    }

    /// A row that unfolds a text field.
    @ViewBuilder
    private func textRow(_ title: String, subtitle: String, prompt: String, text: Binding<String>, isOpen: Binding<Bool>) -> some View {
        let closedValue = text.wrappedValue.isEmpty ? "Add" : "Edit"
        Button { withAnimation { isOpen.wrappedValue.toggle() } } label: {
            fieldRow(title, subtitle: subtitle, value: isOpen.wrappedValue ? "Hide" : closedValue)
        }
        .buttonStyle(.plain)
        if isOpen.wrappedValue {
            TextField(prompt, text: text, axis: .vertical)
                .lineLimit(3...6).bodyText().padding(.bottom, 12)
                .accessibilityLabel(title)
        }
    }

    // MARK: - Parts of the two white cards

    private var line: some View { Divider().overlay(WeekStyle.border) }

    /// A title on the left and the current value in a pill on the right.
    private func fieldRow(_ title: String, subtitle: String? = nil, value: String) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).scaledFont(15, weight: .medium, maxScale: 1.2)
                if let subtitle {
                    Text(subtitle).scaledFont(11, maxScale: 1.2).foregroundStyle(WeekStyle.secondary)
                }
            }
            Spacer(minLength: 0)
            HStack(spacing: 7) {
                Text(value).scaledFont(14, maxScale: 1.2)
                Image(systemName: "chevron.down").accessibilityHidden(true).scaledFont(10)
            }
            .padding(.horizontal, 11).padding(.vertical, 5)
            .background(WeekStyle.field, in: Capsule())
        }
        .foregroundStyle(Theme.ink)
        .frame(minHeight: subtitle == nil ? 42 : 52)
        .contentShape(Rectangle())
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
            .disabled(title.isEmpty || (activity.reminder && !hasTime))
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
        activity.time = hasTime ? startTime : nil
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
