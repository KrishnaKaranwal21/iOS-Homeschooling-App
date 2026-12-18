import Foundation

/// What the planner has learned about one child, read from their learning events (stage A of
/// `Docs/AdaptivePlanner-HybridPlan.md`). Every estimate starts from a neutral prior and moves with evidence; older
/// evidence counts less (`PlanningConfig.halfLifeDays`).
///
/// `MLBackend/src/learnook_ml/learner_profile.py` is a copy used for training the Core ML model; both are checked
/// against the same fixture (`LearnerPredictorTests`), so change both together.
struct LearnerProfile: Equatable {
    // MARK: - Evidence

    /// Weighted outcomes for one subject.
    struct SubjectStats: Equatable {
        var successes = 0.0
        var failures = 0.0
        /// Weighted sum of log(time taken ÷ planned time) and its weight.
        var paceLogSum = 0.0
        var paceWeight = 0.0
        /// Weighted finished tasks the family rated, and those rated hard.
        var ratedWeight = 0.0
        var hardWeight = 0.0
    }

    /// Weighted minutes planned and finished on one weekday, over the days observed.
    struct WeekdayStats: Equatable {
        var finished = 0.0
        var planned = 0.0
        var days = 0.0
    }

    /// Weighted rewards for one kind of task at one length, for `TaskBandit`: 1 when finished, less when it felt
    /// hard (`PlanningConfig.hardReward`), 0 when left undone.
    struct ArmStats: Equatable {
        var reward = 0.0
        var weight = 0.0
    }

    /// When a finished topic was last done and how often, for spaced revision.
    struct TopicReview: Equatable {
        var subject: String
        /// Start of the day the topic was last finished (first time or as revision).
        var lastDone: Date
        /// Finished tasks for this topic: 1 after the first time, then one more per revision.
        var completions: Int
    }

    /// One task's known outcome on one day, for spotting habits (`LearningInsights`).
    struct Outcome: Equatable {
        /// "yyyy-MM-dd".
        let day: String
        let subject: String
        let finished: Bool
        /// The family took it off the day.
        let removed: Bool
        let difficulty: TaskDifficulty?
    }

    private(set) var subjects: [String: SubjectStats] = [:]
    private(set) var weekdays: [String: WeekdayStats] = [:]
    private(set) var completionHours: [Int: Double] = [:]
    /// Topics the family marked hard.
    private(set) var hardTopicIDs: Set<String> = []
    /// Tasks with a known outcome: completed, removed, or left undone after their day.
    private(set) var resolvedTasks = 0
    /// Days from the first known outcome to today.
    private(set) var historyDays = 0
    /// Unweighted outcomes of tasks whose day was in the last `PlanningConfig.recentDays` days.
    private(set) var recentSuccesses = 0
    private(set) var recentFailures = 0
    /// Outcomes by task type and length bucket (`TaskArm`).
    private(set) var arms: [TaskArm: ArmStats] = [:]
    /// Finished topics by topic id.
    private(set) var topicReviews: [String: TopicReview] = [:]
    /// Every known outcome, unweighted, newest day first.
    private(set) var outcomes: [Outcome] = []

    /// Before this, the planner keeps to the rule-based plan (cold start).
    var hasEnoughHistory: Bool {
        resolvedTasks >= PlanningConfig.minimumResolvedTasks && historyDays >= PlanningConfig.minimumHistoryDays
    }

    // MARK: - Estimates

    /// Share of tasks finished across all subjects, with a uniform prior.
    var overallCompletion: Double {
        let successes = subjects.values.reduce(0) { $0 + $1.successes }
        let failures = subjects.values.reduce(0) { $0 + $1.failures }
        return (1 + successes) / (2 + successes + failures)
    }

    /// Chance the child finishes a task in this subject, shrunk towards their overall rate.
    func completionProbability(subject: String) -> Double {
        let stats = subjects[LearningProgress.subjectKey(subject)] ?? SubjectStats()
        let prior = 2.0
        return (prior * overallCompletion + stats.successes) / (prior + stats.successes + stats.failures)
    }

    /// Weighted outcomes known for this subject (finished plus not finished).
    func evidence(subject: String) -> Double {
        let stats = subjects[LearningProgress.subjectKey(subject)] ?? SubjectStats()
        return stats.successes + stats.failures
    }

    /// How long tasks in this subject really take compared with the plan (1 = as planned), shrunk towards 1.
    func pace(subject: String) -> Double {
        let stats = subjects[LearningProgress.subjectKey(subject)] ?? SubjectStats()
        return exp(stats.paceLogSum / (stats.paceWeight + 2))
    }

    /// Minutes the child usually finishes on this weekday ("Mon"), shrunk towards the hours the family set.
    func capacity(on day: String, hoursPerDay: Int) -> Double {
        let stats = weekdays[day] ?? WeekdayStats()
        let set = Double(hoursPerDay * 60)
        return (stats.finished + set) / (stats.days + 1)
    }

    /// Share of tasks finished lately (`PlanningConfig.recentDays`), unweighted, with a uniform prior. Shows a child
    /// whose effort is changing sooner than the slowly fading estimates do.
    var recentCompletion: Double {
        Double(1 + recentSuccesses) / Double(2 + recentSuccesses + recentFailures)
    }

    /// Share of planned minutes finished on this weekday ("Mon"), starting from one fully finished hour.
    func weekdayFinishShare(on day: String) -> Double {
        let stats = weekdays[day] ?? WeekdayStats()
        return (stats.finished + 60) / (stats.planned + 60)
    }

    /// Share of rated tasks in this subject the family marked hard, shrunk towards none.
    func hardShare(subject: String) -> Double {
        let stats = subjects[LearningProgress.subjectKey(subject)] ?? SubjectStats()
        return stats.hardWeight / (stats.ratedWeight + 1)
    }

    /// The hour of day the child most often finishes tasks.
    var preferredHour: Int? {
        completionHours.max { $0.value == $1.value ? $0.key > $1.key : $0.value < $1.value }?.key
    }

    // MARK: - Reading the log

    private struct TaskState {
        var subject: String
        var topicID: String?
        var scheduledDay: String
        var minutes: Int
        var completedAt: Date?
        var removed = false
        var withdrawn = false
        var timeTaken: TimeTaken?
        var difficulty: TaskDifficulty?
        var taskType: TaskType = .new
        /// Days the planner moved the task away from after they had passed undone.
        var missedDays: [String] = []
    }

    init(events: [LearningEvent], now: Date = .now, calendar: Calendar = .current) {
        let today = LearningEvent.day(now, calendar: calendar)
        var tasks: [UUID: TaskState] = [:]
        let ordered = events.enumerated().sorted { ($0.element.occurredAt, $0.offset) < ($1.element.occurredAt, $1.offset) }
        for event in ordered.map(\.element) {
            if var task = tasks[event.taskID] {
                switch event.kind {
                case .planned, .restored:
                    if let day = event.scheduledDate, day > task.scheduledDay, task.completedAt == nil,
                       task.scheduledDay < LearningEvent.day(event.occurredAt, calendar: calendar) {
                        task.missedDays.append(task.scheduledDay)
                    }
                    task.scheduledDay = event.scheduledDate ?? task.scheduledDay
                    task.minutes = event.plannedMinutes ?? task.minutes
                    task.topicID = event.topicID
                    task.taskType = event.taskType ?? task.taskType
                    task.withdrawn = false
                    if event.kind == .restored { task.removed = false }
                case .completed: task.completedAt = event.occurredAt
                case .uncompleted:
                    task.completedAt = nil
                    task.timeTaken = nil
                    task.difficulty = nil
                case .removed: task.removed = true
                case .withdrawn: task.withdrawn = true
                case .moved: task.scheduledDay = event.toDate ?? task.scheduledDay
                case .minutesEdited: task.minutes = event.newMinutes ?? task.minutes
                case .timeReported: task.timeTaken = event.actualEstimate
                case .rated: task.difficulty = event.rating
                }
                tasks[event.taskID] = task
            } else if let day = event.scheduledDate {
                var task = TaskState(subject: event.subject ?? "", topicID: event.topicID, scheduledDay: day,
                                     minutes: event.plannedMinutes ?? 0, taskType: event.taskType ?? .new)
                if event.kind == .completed { task.completedAt = event.occurredAt }
                if event.kind == .removed { task.removed = true }
                if event.kind == .withdrawn { task.withdrawn = true }
                tasks[event.taskID] = task
            }
        }

        func weight(_ day: String) -> Double {
            guard let date = Self.date(day, calendar: calendar) else { return 0 }
            let age = Double(calendar.dateComponents([.day], from: date, to: calendar.startOfDay(for: now)).day ?? 0)
            return pow(0.5, max(0, age) / PlanningConfig.halfLifeDays)
        }

        var byDate: [String: (planned: Double, finished: Double)] = [:]
        var earliest: String?
        func note(_ day: String) { if earliest.map({ day < $0 }) ?? true { earliest = day } }
        func noteRecent(_ day: String, finished: Bool) {
            guard let date = Self.date(day, calendar: calendar),
                  let age = calendar.dateComponents([.day], from: date, to: calendar.startOfDay(for: now)).day,
                  (1...PlanningConfig.recentDays).contains(age) else { return }
            if finished { recentSuccesses += 1 } else { recentFailures += 1 }
        }

        func reward(_ task: TaskState, _ value: Double, on day: String) {
            let arm = TaskArm(type: task.taskType, minutes: task.minutes)
            arms[arm, default: ArmStats()].reward += weight(day) * value
            arms[arm, default: ArmStats()].weight += weight(day)
        }

        for task in tasks.values {
            let key = LearningProgress.subjectKey(task.subject)
            for missed in task.missedDays {
                reward(task, 0, on: missed)
                outcomes.append(Outcome(day: missed, subject: task.subject, finished: false, removed: false, difficulty: nil))
                subjects[key, default: SubjectStats()].failures += weight(missed)
                byDate[missed, default: (0, 0)].planned += Double(task.minutes)
                resolvedTasks += 1
                noteRecent(missed, finished: false)
                note(missed)
            }
            if task.withdrawn && task.completedAt == nil { continue }
            if let completedAt = task.completedAt {
                let w = weight(task.scheduledDay)
                subjects[key, default: SubjectStats()].successes += w
                if let timeTaken = task.timeTaken {
                    subjects[key, default: SubjectStats()].paceLogSum += w * log(PlanningConfig.paceRatio(timeTaken))
                    subjects[key, default: SubjectStats()].paceWeight += w
                }
                if let difficulty = task.difficulty {
                    subjects[key, default: SubjectStats()].ratedWeight += w
                    if difficulty == .hard { subjects[key, default: SubjectStats()].hardWeight += w }
                }
                byDate[task.scheduledDay, default: (0, 0)].planned += Double(task.minutes)
                byDate[task.scheduledDay, default: (0, 0)].finished += Double(task.minutes)
                completionHours[calendar.component(.hour, from: completedAt), default: 0] += w
                if task.difficulty == .hard, let topic = task.topicID { hardTopicIDs.insert(topic) }
                reward(task, task.difficulty == .hard ? PlanningConfig.hardReward : 1, on: task.scheduledDay)
                outcomes.append(Outcome(day: task.scheduledDay, subject: task.subject, finished: true, removed: false,
                                        difficulty: task.difficulty))
                if let topic = task.topicID {
                    let day = calendar.startOfDay(for: completedAt)
                    var review = topicReviews[topic] ?? TopicReview(subject: task.subject, lastDone: day, completions: 0)
                    review.lastDone = max(review.lastDone, day)
                    review.completions += 1
                    topicReviews[topic] = review
                }
                resolvedTasks += 1
                noteRecent(task.scheduledDay, finished: true)
                note(task.scheduledDay)
            } else if task.removed || task.scheduledDay < today {
                subjects[key, default: SubjectStats()].failures += weight(task.scheduledDay)
                reward(task, 0, on: task.scheduledDay)
                outcomes.append(Outcome(day: task.scheduledDay, subject: task.subject, finished: false,
                                        removed: task.removed, difficulty: nil))
                byDate[task.scheduledDay, default: (0, 0)].planned += Double(task.minutes)
                resolvedTasks += 1
                noteRecent(task.scheduledDay, finished: false)
                note(task.scheduledDay)
            }
        }

        for (day, totals) in byDate where day < today {
            guard let date = Self.date(day, calendar: calendar) else { continue }
            let name = WeeklyPlan.dayNames[(calendar.component(.weekday, from: date) + 5) % 7]
            let w = weight(day)
            weekdays[name, default: WeekdayStats()].finished += w * totals.finished
            weekdays[name, default: WeekdayStats()].planned += w * totals.planned
            weekdays[name, default: WeekdayStats()].days += w
        }

        outcomes.sort { ($0.day, $0.subject) > ($1.day, $1.subject) }
        if let earliest, let start = Self.date(earliest, calendar: calendar) {
            historyDays = max(0, calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: now)).day ?? 0)
        }
    }

    /// Parses a "yyyy-MM-dd" day from the log in the local calendar.
    static func date(_ day: String, calendar: Calendar = .current) -> Date? {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
}
