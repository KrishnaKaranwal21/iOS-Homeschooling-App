import Foundation

/// Plans the coming days from what the child really does (`LearnerProfile`), following section 4 of
/// `Docs/AdaptivePlanner-HybridPlan.md`:
///
/// - days before `today` keep their tasks, except missed syllabus tasks, which move forward to the next days;
/// - each day is sized to what the child usually finishes on that weekday, with a small stretch so it can grow;
/// - task length follows how long the child really takes, and tasks they would likely leave undone are kept short;
///   both come from `LearnerPredictor` (the Core ML model blended with the profile), or the profile alone without it;
/// - every chosen subject appears at least once a week, at most one task per subject a day, five tasks a day;
/// - topics follow syllabus order, and parent help stays within the support hours;
/// - finished topics come back for revision when due (`RevisionSchedule`): near the exam they take a growing share of
///   the tasks (at most `PlanningConfig.maxRevisionShare`), and children who finish their days get short revision
///   in the spare time;
/// - `TaskBandit` may shorten a task by one length bucket when shorter tasks clearly work better for the child.
///
/// Until the child has enough history, and whenever a planned week breaks a `PlanValidator` rule, the rule-based
/// plan is used instead.
struct AdaptivePlanEngine: PlanEngine {
    let profile: LearnerProfile
    var today: Date = .now
    var fallback: any PlanEngine = RuleBasedPlanEngine()
    /// Stage B predictions. Nil plans from the learner profile alone (stage A).
    var predictor: LearnerPredictor? = LearnerPredictor.shared

    func plannedActivities(for request: PlanRequest) -> [WeekActivity] {
        guard profile.hasEnoughHistory else { return fallback.plannedActivities(for: request) }
        let planned = draft(for: request)
        var week = request.week
        week.activities = request.kept + planned
        let issues = PlanValidator().issues(in: week, for: request.child, completedTopicIDs: request.completedTopicIDs)
        return issues.isEmpty ? planned : fallback.plannedActivities(for: request)
    }

    // MARK: - Draft

    /// One task slot on a future day, before a topic is put in it.
    private struct Slot {
        let day: String
        let subject: String
        var minutes: Int
        /// A finished topic to revise in this slot; nil for new learning.
        var revision: SyllabusTopic? = nil
    }

    /// The adaptive week before validation. Internal so tests can check it directly.
    func draft(for request: PlanRequest) -> [WeekActivity] {
        let child = request.child
        let calendar = Calendar.current
        let week = request.week
        let todayStart = calendar.startOfDay(for: today)
        let subjects = Array(Set(child.subjectNames + NIOSSyllabus.selectedSubjects(for: child).map(\.name))).sorted()
        guard !subjects.isEmpty, !request.days.isEmpty else { return [] }
        func key(_ subject: String) -> String { LearningProgress.subjectKey(subject) }
        func onDay(_ activity: WeekActivity, _ day: String) -> Bool { calendar.isDate(activity.date, inSameDayAs: week.date(for: day)) }

        let dailyLimit = child.hoursPerDay * 60
        let futureDays = request.days.filter { week.date(for: $0) >= todayStart }
        var used = request.completedTopicIDs.union(request.kept.compactMap(\.syllabusTopicID))
        var result: [WeekActivity] = []
        var carried: [String: [WeekActivity]] = [:]
        var reusable: [WeekActivity] = []

        // Past days: keep what was planned, but move missed syllabus tasks forward.
        for task in request.reusing {
            let day = week.day(for: task.date)
            if calendar.startOfDay(for: task.date) >= todayStart { reusable.append(task); continue }
            guard request.days.contains(day) else { continue }
            // A missed revision stays on its day (an outcome to learn from); the topic comes back when due again.
            if task.isRevision { result.append(task); continue }
            if let topic = task.syllabusTopicID {
                if used.contains(topic) { continue }
                if !futureDays.isEmpty { carried[key(task.subject), default: []].append(task); continue }
                used.insert(topic)
            }
            result.append(task)
        }

        // Topic queues: carried tasks first, then the next unused topics in syllabus order.
        var queues: [String: [Either]] = [:]
        for subject in subjects {
            let topics = NIOSSyllabus.subject(named: subject, level: child.level)?.planningTopics ?? []
            let carriedTasks = (carried[key(subject)] ?? []).sorted { left, right in
                (topics.firstIndex { $0.id == left.syllabusTopicID } ?? .max) < (topics.firstIndex { $0.id == right.syllabusTopicID } ?? .max)
            }
            let carriedTopics = Set(carriedTasks.compactMap(\.syllabusTopicID))
            queues[key(subject)] = carriedTasks.map(Either.carried)
                + topics.filter { !used.contains($0.id) && !carriedTopics.contains($0.id) }.map(Either.topic)
        }
        let hasTopics = Dictionary(uniqueKeysWithValues: subjects.map {
            (key($0), !(NIOSSyllabus.subject(named: $0, level: child.level)?.planningTopics.isEmpty ?? true))
        })

        // Day budgets.
        var budget: [String: Int] = [:]
        var target: [String: Int] = [:]
        var room: [String: Int] = [:]
        var openSlots: [String: Int] = [:]
        var daySubjects: [String: Set<String>] = [:]
        var weekCount: [String: Int] = [:]
        for activity in request.kept + result { weekCount[key(activity.subject), default: 0] += 1 }
        for day in futureDays {
            let dayKept = request.kept.filter { onDay($0, day) }
            let keptMinutes = dayKept.reduce(0) { $0 + $1.minutes }
            let usual = profile.capacity(on: day, hoursPerDay: child.hoursPerDay) * PlanningConfig.capacityStretch
            let size = min(Double(dailyLimit), max(Double(dailyLimit) * PlanningConfig.capacityFloor, usual))
            target[day] = (Int(size) / 5) * 5
            budget[day] = (Int(size) / 5) * 5 - keptMinutes
            room[day] = dailyLimit - keptMinutes
            openSlots[day] = PlanningConfig.maxTasksPerDay - dayKept.count
            daySubjects[day] = Set(dayKept.map { key($0.subject) })
        }

        let base = min(PlanningConfig.maxTaskMinutes,
                       max(PlanningConfig.minTaskMinutes, (dailyLimit / subjects.count / 5) * 5))
        let examDate = child.examDate
        let tasksPerDay = min(PlanningConfig.maxTasksPerDay, subjects.count)
        let bandit = TaskBandit(profile: profile, seed: LearningEvent.day(week.weekStart, calendar: calendar))
        let dayOrder = Dictionary(uniqueKeysWithValues: WeeklyPlan.dayNames.enumerated().map { ($1, $0) })
        /// What to expect from a task of the usual length in this subject on this day.
        func outcome(_ subject: String, on day: String, type: TaskType = .new) -> LearnerPredictor.Outcome {
            guard let predictor else { return LearnerPredictor.stageA(profile: profile, subject: subject) }
            let features = LearnerFeatures(
                profile: profile, subject: subject, date: week.date(for: day), plannedMinutes: base,
                helpMinutes: child.supportHours > 0 ? min(15, base) : 0, dayTasks: tasksPerDay,
                dayMinutes: target[day] ?? dailyLimit, examDate: examDate, isRevision: type == .revision,
                calendar: calendar)
            return predictor.outcome(for: features, profile: profile, subject: subject)
        }
        func length(_ subject: String, on day: String, type: TaskType = .new) -> Int {
            let expected = outcome(subject, on: day, type: type)
            var minutes = Double(base) * expected.pace
            if expected.completion < PlanningConfig.shortTaskBelowCompletion {
                minutes = min(minutes, Double(PlanningConfig.shortTaskMinutes))
            }
            if type == .revision { minutes = min(minutes, Double(PlanningConfig.revisionMaxMinutes)) }
            let rounded = min(PlanningConfig.maxTaskMinutes, max(PlanningConfig.minTaskMinutes, Int((minutes / 5).rounded()) * 5))
            return bandit.shorter(than: rounded, type: type, key: "\(day)|\(subject)") ?? rounded
        }

        var slots: [Slot] = []
        var assigned: [String: Int] = [:]
        func available(_ subject: String) -> Bool {
            hasTopics[key(subject)] == false || (queues[key(subject)]?.count ?? 0) > (assigned[key(subject)] ?? 0)
        }
        func place(_ subject: String, on day: String, minutes: Int) {
            slots.append(Slot(day: day, subject: subject, minutes: minutes))
            budget[day, default: 0] -= minutes
            room[day, default: 0] -= minutes
            openSlots[day, default: 0] -= 1
            daySubjects[day, default: []].insert(key(subject))
            weekCount[key(subject), default: 0] += 1
            assigned[key(subject), default: 0] += 1
        }

        // Coverage: every subject at least once this week, on the day with the most time left.
        for subject in subjects where (weekCount[key(subject)] ?? 0) == 0 && available(subject) {
            let options = futureDays.filter {
                (openSlots[$0] ?? 0) > 0 && !(daySubjects[$0]?.contains(key(subject)) ?? false) && (room[$0] ?? 0) >= 5
            }
            guard let day = options.max(by: { (budget[$0] ?? 0) < (budget[$1] ?? 0) }) else { continue }
            let wanted = min(length(subject, on: day), max(budget[day] ?? 0, PlanningConfig.minTaskMinutes))
            place(subject, on: day, minutes: max(5, min(wanted, room[day] ?? 0)))
        }

        // Fill each day up to its budget, the least-planned subject first.
        for day in futureDays {
            while (openSlots[day] ?? 0) > 0 {
                let options = subjects.filter { !(daySubjects[day]?.contains(key($0)) ?? false) && available($0) }
                guard let subject = options.min(by: {
                    ((weekCount[key($0)] ?? 0), $0) < ((weekCount[key($1)] ?? 0), $1)
                }) else { break }
                let minutes = min(length(subject, on: day), budget[day] ?? 0, room[day] ?? 0)
                guard minutes >= PlanningConfig.minTaskMinutes else { break }
                place(subject, on: day, minutes: minutes)
            }
        }

        // Revision: finished topics that are due, the hardest and longest waiting first.
        let weekTopics = Set((request.kept + result).compactMap(\.syllabusTopicID))
        var due: [String: [(topic: SyllabusTopic, date: Date, hard: Bool)]] = [:]
        for subject in subjects {
            for topic in NIOSSyllabus.subject(named: subject, level: child.level)?.planningTopics ?? [] {
                guard request.completedTopicIDs.contains(topic.id), !weekTopics.contains(topic.id),
                      let review = profile.topicReviews[topic.id] else { continue }
                let hard = profile.hardTopicIDs.contains(topic.id)
                due[key(subject), default: []].append(
                    (topic, RevisionSchedule.dueDate(for: review, hard: hard, calendar: calendar), hard))
            }
        }
        for subjectKey in due.keys {
            due[subjectKey]?.sort { ($0.hard ? 0 : 1, $0.date, $0.topic.id) < ($1.hard ? 0 : 1, $1.date, $1.topic.id) }
        }
        /// The most pressing topic of `subject` due by `day`: hard first, then the one waiting longest.
        func firstDue(_ subject: String, by day: String) -> (index: Int, hard: Bool, date: Date)? {
            let date = week.date(for: day)
            guard let index = due[key(subject)]?.firstIndex(where: { $0.date <= date }),
                  let entry = due[key(subject)]?[index] else { return nil }
            return (index, entry.hard, entry.date)
        }
        // The revision share is counted over the whole week, as `PlanValidator` does.
        let pastAuto = request.kept.count + result.count
        var revisions = (request.kept + result).filter(\.isRevision).count
        func revisionFits(total: Int) -> Bool {
            Double(revisions + 1) <= PlanningConfig.maxRevisionShare * Double(total)
        }

        // A subject whose topics are all planned or finished still appears every week, as revision of the finished
        // topic due soonest. This comes before the exam share and spare time, which could otherwise fill the days.
        for subject in subjects where hasTopics[key(subject)] == true && (weekCount[key(subject)] ?? 0) == 0
            && !slots.contains(where: { key($0.subject) == key(subject) }) {
            guard let index = due[key(subject)]?.indices.min(by: {
                (due[key(subject)]![$0].date, $0) < (due[key(subject)]![$1].date, $1)
            }), revisionFits(total: pastAuto + slots.count + 1) else { continue }
            let options = futureDays.filter { (openSlots[$0] ?? 0) > 0 && (room[$0] ?? 0) >= PlanningConfig.minTaskMinutes }
            guard let day = options.max(by: { ((budget[$0] ?? 0), -(dayOrder[$0] ?? 0)) < ((budget[$1] ?? 0), -(dayOrder[$1] ?? 0)) })
            else { continue }
            let minutes = min(length(subject, on: day, type: .revision), room[day] ?? 0)
            slots.append(Slot(day: day, subject: subject, minutes: minutes, revision: due[key(subject)]?.remove(at: index).topic))
            budget[day, default: 0] -= minutes
            room[day, default: 0] -= minutes
            openSlots[day, default: 0] -= 1
            revisions += 1
        }

        // Near the exam, a growing share of each day's slots becomes revision (each day on its own, so re-planning
        // every morning does not pile revision onto the next day). The bandit settles the odd slot.
        let share = RevisionSchedule.share(daysUntilExam: RevisionSchedule.daysUntilExam(child, from: today, calendar: calendar))
        if share > 0 {
            for day in futureDays {
                let daySlots = slots.indices.filter { slots[$0].day == day }
                let exact = share * Double(daySlots.count)
                var wanted = Int(exact)
                if exact > Double(wanted), bandit.prefersRevision(share: exact - Double(wanted), key: "type|\(day)") {
                    wanted += 1
                }
                wanted = min(wanted, Int(PlanningConfig.maxRevisionShare * Double(daySlots.count)))
                var converted = 0
                while converted < wanted, revisionFits(total: pastAuto + slots.count) {
                    let options = daySlots.compactMap { index -> (slot: Int, hard: Int, date: Date)? in
                        let slot = slots[index]
                        guard slot.revision == nil, let first = firstDue(slot.subject, by: day) else { return nil }
                        return (index, first.hard ? 0 : 1, first.date)
                    }
                    guard let pick = options.min(by: { ($0.hard, $0.date, $0.slot) < ($1.hard, $1.date, $1.slot) }),
                          let first = firstDue(slots[pick.slot].subject, by: day) else { break }
                    let slot = slots[pick.slot]
                    slots[pick.slot].revision = due[key(slot.subject)]?.remove(at: first.index).topic
                    let minutes = min(slot.minutes, length(slot.subject, on: day, type: .revision))
                    budget[day, default: 0] += slot.minutes - minutes
                    room[day, default: 0] += slot.minutes - minutes
                    slots[pick.slot].minutes = minutes
                    revisions += 1
                    converted += 1
                }
            }
        }

        // Spare time: a child who finishes their days gets short revision where a day still has room, one subject
        // at a time and at most one task over the usual daily limit.
        if profile.overallCompletion >= PlanningConfig.spareRevisionMinCompletion {
            for day in futureDays {
                var extra = 1
                while (openSlots[day] ?? 0) > 0 || extra > 0 {
                    let wanted = min(PlanningConfig.spareRevisionMinutes, budget[day] ?? 0, room[day] ?? 0)
                    guard wanted >= PlanningConfig.minTaskMinutes, revisionFits(total: pastAuto + slots.count + 1) else { break }
                    let revisedToday = Set(slots.filter { $0.day == day && $0.revision != nil }.map { key($0.subject) })
                    let options = subjects.filter { !revisedToday.contains(key($0)) }
                        .compactMap { subject in firstDue(subject, by: day).map { (subject: subject, due: $0) } }
                    guard let pick = options.min(by: {
                        ($0.due.hard ? 0 : 1, $0.due.date, $0.subject) < ($1.due.hard ? 0 : 1, $1.due.date, $1.subject)
                    }) else { break }
                    let minutes = min((wanted / 5) * 5, length(pick.subject, on: day, type: .revision))
                    slots.append(Slot(day: day, subject: pick.subject, minutes: minutes,
                                      revision: due[key(pick.subject)]?.remove(at: pick.due.index).topic))
                    budget[day, default: 0] -= minutes
                    room[day, default: 0] -= minutes
                    if (openSlots[day] ?? 0) > 0 { openSlots[day, default: 0] -= 1 } else { extra -= 1 }
                    revisions += 1
                }
            }
        }

        // Top-up: a day that still has room lengthens new-learning tasks the child usually finishes, 5 minutes at a
        // time and never past the usual plan's even split (`base`). Without it, quick children's shorter tasks left
        // their days short and they learned less than with the usual plan (18 Dec 2026 audit).
        for day in futureDays {
            while (budget[day] ?? 0) >= 5, (room[day] ?? 0) >= 5 {
                let options = slots.indices.filter { index in
                    let slot = slots[index]
                    return slot.day == day && slot.revision == nil && slot.minutes + 5 <= max(base, PlanningConfig.minTaskMinutes)
                        && outcome(slot.subject, on: day).completion >= PlanningConfig.shortTaskBelowCompletion
                }
                guard let pick = options.min(by: { (slots[$0].minutes, $0) < (slots[$1].minutes, $1) }) else { break }
                slots[pick].minutes += 5
                budget[day, default: 0] -= 5
                room[day, default: 0] -= 5
            }
        }

        // Topics go into each subject's slots in day order, so syllabus order holds through the week.
        var helpLeft: [String: Int] = [:]
        for day in futureDays {
            helpLeft[day] = child.supportHours * 60 - request.kept.filter { onDay($0, day) }.reduce(0) { $0 + $1.helpMinutes }
        }
        let weekOfYear = calendar.component(.weekOfYear, from: week.weekStart)
        var reused: Set<WeekActivity.ID> = []
        for subject in subjects {
            var queue = queues[key(subject)] ?? []
            let subjectSlots = slots.filter { key($0.subject) == key(subject) }
                .sorted { (dayOrder[$0.day] ?? 0) < (dayOrder[$1.day] ?? 0) }
            for slot in subjectSlots {
                let date = week.date(for: slot.day)
                let help = max(0, min(15, slot.minutes, helpLeft[slot.day] ?? 0))
                helpLeft[slot.day, default: 0] -= help
                var activity: WeekActivity
                let type: TaskType = slot.revision == nil ? .new : .revision
                func reuseID(of activity: inout WeekActivity) {
                    if let previous = reusable.first(where: {
                        !reused.contains($0.id) && onDay($0, slot.day) && key($0.subject) == key(subject)
                            && ($0.taskType ?? .new) == type
                    }) {
                        activity.id = previous.id
                        reused.insert(previous.id)
                    }
                }
                if let topic = slot.revision {
                    activity = WeekActivity(subject: subject, date: date)
                    reuseID(of: &activity)
                    activity.title = topic.title
                    activity.syllabusTopicID = topic.id
                    activity.isSyllabusGenerated = true
                } else if case .carried(let task)? = queue.first {
                    queue.removeFirst()
                    activity = task
                    activity.date = date
                } else {
                    activity = WeekActivity(subject: subject, date: date)
                    reuseID(of: &activity)
                    if hasTopics[key(subject)] == true, case .topic(let topic)? = queue.first {
                        queue.removeFirst()
                        activity.title = topic.title
                        activity.syllabusTopicID = topic.id
                        activity.isSyllabusGenerated = true
                    } else {
                        activity.title = TaskIdeas.title(for: subject, level: child.level,
                                                         slot: weekOfYear + (dayOrder[slot.day] ?? 0))
                    }
                }
                activity.minutes = slot.minutes
                activity.helpMinutes = help
                activity.isPlannedByModel = true
                activity.taskType = type
                result.append(activity)
            }
            // Carried tasks that found no slot stay on the day they were missed.
            for case .carried(let task) in queue { result.append(task) }
        }
        let coming = Set(futureDays)
        let past = result.filter { !coming.contains(week.day(for: $0.date)) || !$0.isAutoPlanned }
        return past + futureDays.flatMap { day in
            ordered(result.filter { $0.isAutoPlanned && week.day(for: $0.date) == day && coming.contains(day) },
                     on: day, week: week, kept: request.kept.filter { onDay($0, day) })
        }
    }

    /// The order of a coming day's planned tasks: harder new work first, revision last. When the family set a start
    /// time for the day, the hardest task is moved to start as near as it can to the hour the child usually finishes
    /// tasks (`LearnerProfile.preferredHour`), with the easiest tasks before it.
    func ordered(_ tasks: [WeekActivity], on day: String, week: WeeklyPlan, kept: [WeekActivity]) -> [WeekActivity] {
        func difficulty(_ task: WeekActivity) -> Double {
            (1 - profile.completionProbability(subject: task.subject)) + profile.hardShare(subject: task.subject)
        }
        var new = tasks.filter { !$0.isRevision }.sorted {
            (-difficulty($0), $0.subject, $0.title) < (-difficulty($1), $1.subject, $1.title)
        }
        let revision = tasks.filter(\.isRevision).sorted { ($0.subject, $0.title) < ($1.subject, $1.title) }
        guard let hour = profile.preferredHour, let start = week.startTimes[day], new.count > 1 else { return new + revision }
        let calendar = Calendar.current
        let startMinute = calendar.component(.hour, from: start) * 60 + calendar.component(.minute, from: start)
        // Family tasks without a time come first in the day (`WeeklyPlan.activities(on:)`), so they use time first.
        var gap = hour * 60 - startMinute - kept.filter { $0.time == nil }.reduce(0) { $0 + $1.minutes }
        var before: [WeekActivity] = []
        while new.count > 1, let easiest = new.last, easiest.minutes < 2 * gap {
            before.append(new.removeLast())
            gap -= easiest.minutes
        }
        return before + new + revision
    }

    /// A queue entry: a missed task carried forward, or a syllabus topic not yet planned.
    private enum Either {
        case carried(WeekActivity)
        case topic(SyllabusTopic)
    }
}
