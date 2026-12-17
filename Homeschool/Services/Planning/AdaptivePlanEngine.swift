import Foundation

/// Plans the coming days from what the child really does (`LearnerProfile`), following section 4 of
/// `Docs/AdaptivePlanner-HybridPlan.md`:
///
/// - days before `today` keep their tasks, except missed syllabus tasks, which move forward to the next days;
/// - each day is sized to what the child usually finishes on that weekday, with a small stretch so it can grow;
/// - task length follows how long the child really takes, and tasks they would likely leave undone are kept short;
///   both come from `LearnerPredictor` (the Core ML model blended with the profile), or the profile alone without it;
/// - every chosen subject appears at least once a week, at most one task per subject a day, five tasks a day;
/// - topics follow syllabus order, and parent help stays within the support hours.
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
        let minutes: Int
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
        /// What to expect from a task of the usual length in this subject on this day.
        func outcome(_ subject: String, on day: String) -> LearnerPredictor.Outcome {
            guard let predictor else { return LearnerPredictor.stageA(profile: profile, subject: subject) }
            let features = LearnerFeatures(
                profile: profile, subject: subject, date: week.date(for: day), plannedMinutes: base,
                helpMinutes: child.supportHours > 0 ? min(15, base) : 0, dayTasks: tasksPerDay,
                dayMinutes: target[day] ?? dailyLimit, examDate: examDate, calendar: calendar)
            return predictor.outcome(for: features, profile: profile, subject: subject)
        }
        func length(_ subject: String, on day: String) -> Int {
            let expected = outcome(subject, on: day)
            var minutes = Double(base) * expected.pace
            if expected.completion < PlanningConfig.shortTaskBelowCompletion {
                minutes = min(minutes, Double(PlanningConfig.shortTaskMinutes))
            }
            let rounded = Int((minutes / 5).rounded()) * 5
            return min(PlanningConfig.maxTaskMinutes, max(PlanningConfig.minTaskMinutes, rounded))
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

        // Topics go into each subject's slots in day order, so syllabus order holds through the week.
        let dayOrder = Dictionary(uniqueKeysWithValues: WeeklyPlan.dayNames.enumerated().map { ($1, $0) })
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
                if case .carried(let task)? = queue.first {
                    queue.removeFirst()
                    activity = task
                    activity.date = date
                } else {
                    activity = WeekActivity(subject: subject, date: date)
                    if let previous = reusable.first(where: {
                        !reused.contains($0.id) && onDay($0, slot.day) && key($0.subject) == key(subject)
                    }) {
                        activity.id = previous.id
                        reused.insert(previous.id)
                    }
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
                result.append(activity)
            }
            // Carried tasks that found no slot stay on the day they were missed.
            for case .carried(let task) in queue { result.append(task) }
        }
        return result
    }

    /// A queue entry: a missed task carried forward, or a syllabus topic not yet planned.
    private enum Either {
        case carried(WeekActivity)
        case topic(SyllabusTopic)
    }
}
