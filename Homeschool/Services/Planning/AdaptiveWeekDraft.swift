import Foundation

/// A week while `AdaptivePlanEngine` is planning it.
///
/// Planning happens in slots first: which subject, on which day, for how long. Each step below is one rule that adds
/// or changes slots, and `AdaptivePlanEngine.draft` runs them in order. The last step puts a topic into every slot.
struct AdaptiveWeekDraft {
    /// Tasks on days that have passed. They stay where they are.
    private(set) var pastTasks: [WeekActivity]
    /// The coming days, in week order.
    private(set) var days: [Day]
    /// Sorted by name. When two subjects are equal in a rule, the first one wins.
    private var subjects: [Subject]
    private var slots: [Slot] = []

    private let child: Child
    private let profile: LearnerProfile
    private let predictor: LearnerPredictor?
    private let bandit: TaskBandit
    private let weekNumber: Int
    private let today: Date
    /// The length of a task before it is fitted to the child.
    private let usualMinutes: Int
    /// Tasks this week that planning can't change: the family's own, finished ones and those on past days.
    private let fixedTasks: [WeekActivity]
    /// What was planned earlier for the coming days. New tasks take over these ids, so an unchanged plan stays equal.
    private var earlierTasks: [WeekActivity]

    init(request: PlanRequest, subjects subjectNames: [String], profile: LearnerProfile, predictor: LearnerPredictor?,
         today: Date) {
        let earlier = EarlierTasks(request: request, today: today)
        child = request.child
        self.profile = profile
        self.predictor = predictor
        self.today = today
        bandit = TaskBandit(profile: profile, seed: LearningEvent.day(request.week.weekStart))
        weekNumber = Calendar.current.component(.weekOfYear, from: request.week.weekStart)
        usualMinutes = child.usualTaskMinutes(subjectCount: subjectNames.count)
        pastTasks = earlier.past
        earlierTasks = earlier.coming
        let fixedTasks = request.kept + earlier.past
        self.fixedTasks = fixedTasks
        days = earlier.comingDays.map { Day(name: $0, request: request, profile: profile) }
        subjects = subjectNames.map {
            Subject(name: $0, request: request, missedTasks: earlier.missed, fixedTasks: fixedTasks, profile: profile)
        }
    }

    // MARK: - New learning

    /// Every subject gets at least one task this week, on the day with the most time left.
    mutating func giveEverySubjectATask() {
        for subject in subjects.indices where subjects[subject].taskCount == 0 && subjects[subject].hasMoreNewWork {
            let key = subjects[subject].key
            guard let day = dayWithMostTime(where: {
                $0.slotsLeft > 0 && $0.hoursLeft >= 5 && !$0.subjectKeys.contains(key)
            }) else { continue }
            let wanted = min(length(of: subject, on: day, type: .new), max(days[day].targetLeft, PlanningConfig.minTaskMinutes))
            addSlot(subject: subject, day: day, minutes: max(5, min(wanted, days[day].hoursLeft)))
        }
    }

    /// Fills each day up to its target, the subject with the fewest tasks this week first.
    mutating func fillDays() {
        for day in days.indices {
            while days[day].slotsLeft > 0 {
                let options = subjects.indices.filter {
                    subjects[$0].hasMoreNewWork && !days[day].subjectKeys.contains(subjects[$0].key)
                }
                guard let subject = options.min(by: { subjects[$0].taskCount < subjects[$1].taskCount }) else { break }
                let minutes = min(length(of: subject, on: day, type: .new), days[day].targetLeft, days[day].hoursLeft)
                guard minutes >= PlanningConfig.minTaskMinutes else { break }
                addSlot(subject: subject, day: day, minutes: minutes)
            }
        }
    }

    /// A day that still has room lengthens new tasks the child usually finishes, 5 minutes at a time and never past
    /// `usualMinutes`. Without it, quick children's shorter tasks left their days short and they learned less than
    /// with the usual plan (18 Dec 2026 audit).
    mutating func lengthenShortTasks() {
        for day in days.indices where days[day].targetLeft >= 5 && days[day].hoursLeft >= 5 {
            let usuallyFinished = slots.indices.filter { slot in
                slots[slot].day == day && slots[slot].revision == nil
                    && expectation(for: slots[slot].subject, on: day, type: .new).completion
                        >= PlanningConfig.shortTaskBelowCompletion
            }
            while days[day].targetLeft >= 5, days[day].hoursLeft >= 5 {
                let canGrow = usuallyFinished.filter { slots[$0].minutes + 5 <= usualMinutes }
                guard let shortest = canGrow.min(by: { slots[$0].minutes < slots[$1].minutes }) else { break }
                slots[shortest].minutes += 5
                days[day].use(minutes: 5)
            }
        }
    }

    // MARK: - Revision

    /// A subject whose topics are all planned or finished still appears every week, as revision of the finished topic
    /// due soonest. This comes before the exam share and spare time, which could otherwise fill the days.
    mutating func reviseSubjectsWithoutTasks() {
        for subject in subjects.indices where subjects[subject].taskCount == 0 && subjects[subject].hasTopics {
            let revisions = subjects[subject].revisions
            guard let soonest = revisions.indices.min(by: { revisions[$0].dueDate < revisions[$1].dueDate }),
                  revisionFits(addingTask: true),
                  let day = dayWithMostTime(where: { $0.slotsLeft > 0 && $0.hoursLeft >= PlanningConfig.minTaskMinutes })
            else { continue }
            let topic = subjects[subject].revisions.remove(at: soonest).topic
            let minutes = min(length(of: subject, on: day, type: .revision), days[day].hoursLeft)
            addSlot(subject: subject, day: day, minutes: minutes, revision: topic)
        }
    }

    /// Near the exam, a growing share of each day's slots becomes revision. Each day is counted on its own, so
    /// re-planning every morning does not pile revision onto the next day.
    mutating func addExamRevision() {
        let share = RevisionSchedule.share(daysUntilExam: child.daysUntilExam(from: today))
        guard share > 0 else { return }
        for day in days.indices {
            for _ in 0..<revisionsWanted(on: day, share: share) {
                let options = slots.indices.compactMap { slot -> (slot: Int, revision: DueRevision)? in
                    guard slots[slot].day == day, slots[slot].revision == nil else { return nil }
                    return nextRevision(of: slots[slot].subject, by: day).map { (slot, $0) }
                }
                guard revisionFits(addingTask: false),
                      let choice = options.min(by: { $0.revision.urgency < $1.revision.urgency }) else { break }
                turnIntoRevision(slot: choice.slot)
            }
        }
    }

    private func revisionsWanted(on day: Int, share: Double) -> Int {
        let slotCount = Double(slots.filter { $0.day == day }.count)
        let exact = share * slotCount
        var wanted = Int(exact)
        // The bandit settles the part of a slot that is left over.
        if exact > Double(wanted), bandit.prefersRevision(share: exact - Double(wanted), key: "type|\(days[day].name)") {
            wanted += 1
        }
        return min(wanted, Int(PlanningConfig.maxRevisionShare * slotCount))
    }

    private mutating func turnIntoRevision(slot: Int) {
        let subject = slots[slot].subject
        let day = slots[slot].day
        let minutes = min(slots[slot].minutes, length(of: subject, on: day, type: .revision))
        days[day].use(minutes: minutes - slots[slot].minutes)
        slots[slot].minutes = minutes
        slots[slot].revision = takeNextRevision(of: subject, by: day)
    }

    /// A child who finishes their days gets short revision where a day still has room, one subject at a time and at
    /// most one task over the usual daily limit.
    mutating func addSpareTimeRevision() {
        guard profile.overallCompletion >= PlanningConfig.spareRevisionMinCompletion else { return }
        for day in days.indices {
            for _ in 0...max(0, days[day].slotsLeft) {
                let spareMinutes = min(PlanningConfig.spareRevisionMinutes, days[day].targetLeft, days[day].hoursLeft)
                let revisedToday = Set(slots.filter { $0.day == day && $0.revision != nil }.map(\.subject))
                let options = subjects.indices.filter { !revisedToday.contains($0) }.compactMap { subject in
                    nextRevision(of: subject, by: day).map { (subject: subject, revision: $0) }
                }
                guard spareMinutes >= PlanningConfig.minTaskMinutes, revisionFits(addingTask: true),
                      let choice = options.min(by: { $0.revision.urgency < $1.revision.urgency }) else { break }
                let minutes = min(spareMinutes / 5 * 5, length(of: choice.subject, on: day, type: .revision))
                let topic = takeNextRevision(of: choice.subject, by: day)
                addSlot(subject: choice.subject, day: day, minutes: minutes, revision: topic)
            }
        }
    }

    /// The subject's most pressing topic that is due by this day.
    private func nextRevision(of subject: Int, by day: Int) -> DueRevision? {
        subjects[subject].revisions.first { $0.dueDate <= days[day].date }
    }

    private mutating func takeNextRevision(of subject: Int, by day: Int) -> SyllabusTopic? {
        let date = days[day].date
        guard let index = subjects[subject].revisions.firstIndex(where: { $0.dueDate <= date }) else { return nil }
        return subjects[subject].revisions.remove(at: index).topic
    }

    /// Whether one more revision keeps within its share of the whole week, as `PlanValidator` counts it.
    /// `addingTask` is false when an existing task turns into revision.
    private func revisionFits(addingTask: Bool) -> Bool {
        let revisions = fixedTasks.filter(\.isRevision).count + slots.filter { $0.revision != nil }.count
        let tasks = fixedTasks.count + slots.count + (addingTask ? 1 : 0)
        return Double(revisions + 1) <= PlanningConfig.maxRevisionShare * Double(tasks)
    }

    // MARK: - Slots

    /// The day with the most time left among those that pass the test, the earliest one when equal.
    private func dayWithMostTime(where isAllowed: (Day) -> Bool) -> Int? {
        days.indices.filter { isAllowed(days[$0]) }.max { days[$0].targetLeft < days[$1].targetLeft }
    }

    private mutating func addSlot(subject: Int, day: Int, minutes: Int, revision: SyllabusTopic? = nil) {
        slots.append(Slot(subject: subject, day: day, minutes: minutes, revision: revision))
        days[day].use(minutes: minutes)
        days[day].slotsLeft -= 1
        days[day].subjectKeys.insert(subjects[subject].key)
        subjects[subject].taskCount += 1
        if revision == nil { subjects[subject].newSlotCount += 1 }
    }

    /// How long a task should be: as long as the child really takes, short when they would likely leave it undone,
    /// in steps of 5 minutes.
    private func length(of subject: Int, on day: Int, type: TaskType) -> Int {
        let expected = expectation(for: subject, on: day, type: type)
        var minutes = Double(usualMinutes) * expected.pace
        if expected.completion < PlanningConfig.shortTaskBelowCompletion {
            minutes = min(minutes, Double(PlanningConfig.shortTaskMinutes))
        }
        if type == .revision { minutes = min(minutes, Double(PlanningConfig.revisionMaxMinutes)) }
        let toNearestFive = Int((minutes / 5).rounded()) * 5
        let allowed = min(PlanningConfig.maxTaskMinutes, max(PlanningConfig.minTaskMinutes, toNearestFive))
        return bandit.shorter(than: allowed, type: type, key: "\(days[day].name)|\(subjects[subject].name)") ?? allowed
    }

    /// What to expect from a task of the usual length in this subject on this day.
    private func expectation(for subject: Int, on day: Int, type: TaskType) -> LearnerPredictor.Outcome {
        let name = subjects[subject].name
        guard let predictor else { return LearnerPredictor.stageA(profile: profile, subject: name) }
        let features = LearnerFeatures.usualTask(
            in: name, for: child, subjectCount: subjects.count, profile: profile, on: days[day].date,
            dayMinutes: days[day].targetMinutes, isRevision: type == .revision)
        return predictor.outcome(for: features, profile: profile, subject: name)
    }

    // MARK: - Tasks

    /// Turns every slot into a task. A subject's topics go into its slots in day order, so syllabus order holds
    /// through the week.
    mutating func putTopicsIntoSlots() {
        for subject in subjects.indices {
            for day in days.indices {
                for slot in slots where slot.subject == subject && slot.day == day {
                    let task = makeTask(for: slot)
                    days[day].tasks.append(task)
                }
            }
            // Missed tasks that found no slot stay on the day they were missed.
            for case .missed(let task) in subjects[subject].newWork { pastTasks.append(task) }
        }
    }

    private mutating func makeTask(for slot: Slot) -> WeekActivity {
        let subject = subjects[slot.subject]
        let day = days[slot.day]
        let type: TaskType = slot.revision == nil ? .new : .revision
        let work = takeWork(for: slot)
        var task: WeekActivity
        if case .missed(let missedTask) = work {
            task = missedTask
            task.date = day.date
        } else {
            task = WeekActivity(subject: subject.name, date: day.date)
            if let id = takeEarlierID(subject: subject, day: day, type: type) { task.id = id }
            if case .topic(let topic) = work {
                task.setTopic(topic)
            } else {
                let weekday = Calendar.current.mondayBasedWeekday(of: day.date)
                task.title = TaskIdeas.genericTitle(for: subject.name, turn: weekNumber + weekday)
            }
        }
        task.minutes = slot.minutes
        task.helpMinutes = max(0, min(PlanningConfig.helpMinutesPerTask, slot.minutes, day.helpLeft))
        task.isPlannedByModel = true
        task.taskType = type
        days[slot.day].helpLeft -= task.helpMinutes
        return task
    }

    /// What a slot is filled with: its revision topic, or the subject's next new work. Nil when there are no topics.
    private mutating func takeWork(for slot: Slot) -> NewWork? {
        if let topic = slot.revision { return .topic(topic) }
        return subjects[slot.subject].newWork.isEmpty ? nil : subjects[slot.subject].newWork.removeFirst()
    }

    /// The id of the task planned earlier for the same day, subject and type.
    private mutating func takeEarlierID(subject: Subject, day: Day, type: TaskType) -> WeekActivity.ID? {
        guard let index = earlierTasks.firstIndex(where: {
            Calendar.current.isDate($0.date, inSameDayAs: day.date)
                && LearningProgress.subjectKey($0.subject) == subject.key && ($0.taskType ?? .new) == type
        }) else { return nil }
        return earlierTasks.remove(at: index).id
    }
}

// MARK: - Parts of a draft

extension AdaptiveWeekDraft {
    /// Room for one task. `subject` and `day` are positions in the draft's `subjects` and `days`.
    struct Slot {
        let subject: Int
        let day: Int
        var minutes: Int
        /// A finished topic to revise in this slot; nil for new learning.
        var revision: SyllabusTopic?
    }

    /// A coming learning day and the room it still has.
    struct Day {
        let name: String
        let date: Date
        /// What the family made or already finished on this day. It uses up time first.
        let keptTasks: [WeekActivity]
        /// What the child usually finishes on this weekday, with a small stretch.
        let targetMinutes: Int
        /// Minutes left of the target.
        var targetLeft: Int
        /// Minutes left of the child's hours per day.
        var hoursLeft: Int
        var slotsLeft: Int
        /// Minutes left of the parent's support hours.
        var helpLeft: Int
        /// Subjects that already have a task this day.
        var subjectKeys: Set<String>
        /// The planned tasks, once every slot has its topic.
        var tasks: [WeekActivity] = []

        init(name: String, request: PlanRequest, profile: LearnerProfile) {
            let date = request.week.date(for: name)
            let kept = request.kept.filter { Calendar.current.isDate($0.date, inSameDayAs: date) }
            let hoursPerDay = request.child.hoursPerDay
            let fullDay = Double(hoursPerDay * 60)
            let usual = profile.capacity(on: name, hoursPerDay: hoursPerDay) * PlanningConfig.capacityStretch
            let target = min(fullDay, max(fullDay * PlanningConfig.capacityFloor, usual))
            self.name = name
            self.date = date
            keptTasks = kept
            targetMinutes = Int(target) / 5 * 5
            targetLeft = targetMinutes - kept.totalMinutes
            hoursLeft = hoursPerDay * 60 - kept.totalMinutes
            slotsLeft = PlanningConfig.maxTasksPerDay - kept.count
            helpLeft = request.child.supportHours * 60 - kept.totalHelpMinutes
            subjectKeys = Set(kept.map { LearningProgress.subjectKey($0.subject) })
        }

        mutating func use(minutes: Int) {
            targetLeft -= minutes
            hoursLeft -= minutes
        }
    }

    /// A subject to plan and the work waiting in it.
    struct Subject {
        let name: String
        let key: String
        /// False when NIOS has no verified outline for it. Its tasks then get general titles.
        let hasTopics: Bool
        /// Missed tasks first, then the next unused topics in syllabus order.
        var newWork: [NewWork]
        /// Finished topics to go back to, the hardest and longest waiting first.
        var revisions: [DueRevision]
        /// Its tasks this week so far.
        var taskCount: Int
        /// How many slots of new learning it has so far.
        var newSlotCount = 0

        var hasMoreNewWork: Bool { !hasTopics || newWork.count > newSlotCount }

        init(name: String, request: PlanRequest, missedTasks: [WeekActivity], fixedTasks: [WeekActivity],
             profile: LearnerProfile) {
            let key = LearningProgress.subjectKey(name)
            let topics = NIOSSyllabus.planningTopics(for: name, level: request.child.level)
            func syllabusPosition(_ task: WeekActivity) -> Int { topics.firstIndex { $0.id == task.syllabusTopicID } ?? .max }
            let missed = missedTasks.filter { LearningProgress.subjectKey($0.subject) == key }
                .sorted { syllabusPosition($0) < syllabusPosition($1) }
            let plannedTopics = Set((request.kept + missed).compactMap(\.syllabusTopicID))
            let nextTopics = topics.filter { !request.completedTopicIDs.contains($0.id) && !plannedTopics.contains($0.id) }

            self.name = name
            self.key = key
            hasTopics = !topics.isEmpty
            newWork = missed.map { .missed($0) } + nextTopics.map { .topic($0) }
            taskCount = fixedTasks.filter { LearningProgress.subjectKey($0.subject) == key }.count
            let topicsThisWeek = Set(fixedTasks.compactMap(\.syllabusTopicID))
            revisions = topics
                .filter { request.completedTopicIDs.contains($0.id) && !topicsThisWeek.contains($0.id) }
                .compactMap { DueRevision(topic: $0, profile: profile) }
                .sorted { $0.urgency == $1.urgency ? $0.topic.id < $1.topic.id : $0.urgency < $1.urgency }
        }
    }

    /// New learning: a missed task that moves forward, or a syllabus topic not planned yet.
    enum NewWork {
        case missed(WeekActivity)
        case topic(SyllabusTopic)
    }

    /// A finished topic and the day it should come back.
    struct DueRevision {
        let topic: SyllabusTopic
        let dueDate: Date
        let isHard: Bool

        /// Hard topics come first, then the one waiting longest.
        var urgency: (Int, Date) { (isHard ? 0 : 1, dueDate) }

        init?(topic: SyllabusTopic, profile: LearnerProfile) {
            guard let review = profile.topicReviews[topic.id] else { return nil }
            self.topic = topic
            isHard = profile.hardTopicIDs.contains(topic.id)
            dueDate = RevisionSchedule.dueDate(for: review, hard: isHard)
        }
    }

    /// What the planner made earlier for this week, sorted by what happens to it now.
    struct EarlierTasks {
        let comingDays: [String]
        /// On days that have passed; they stay there.
        var past: [WeekActivity] = []
        /// Syllabus tasks that were missed; they move forward to the coming days.
        var missed: [WeekActivity] = []
        /// On coming days; they are planned again.
        var coming: [WeekActivity] = []

        init(request: PlanRequest, today: Date) {
            let today = Calendar.current.startOfDay(for: today)
            comingDays = request.days.filter { request.week.date(for: $0) >= today }
            var usedTopics = request.completedTopicIDs.union(request.kept.compactMap(\.syllabusTopicID))
            for task in request.reusing {
                if Calendar.current.startOfDay(for: task.date) >= today {
                    coming.append(task)
                    continue
                }
                guard request.days.contains(request.week.day(for: task.date)) else { continue }
                // A missed revision stays on its day (an outcome to learn from); the topic comes back when due again.
                guard let topicID = task.syllabusTopicID, !task.isRevision else {
                    past.append(task)
                    continue
                }
                if usedTopics.contains(topicID) { continue }
                if comingDays.isEmpty {
                    usedTopics.insert(topicID)
                    past.append(task)
                } else {
                    missed.append(task)
                }
            }
        }
    }
}
