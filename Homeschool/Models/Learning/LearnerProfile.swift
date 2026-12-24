import Foundation

/// What the planner has learned about one child, read from their learning events (stage A of
/// `Docs/AdaptivePlanner-HybridPlan.md`). Every estimate starts from a neutral value and moves with evidence; older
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

    /// One task's known outcome on one day.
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

    // MARK: - Estimates

    /// Before this, the planner keeps to the rule-based plan (cold start).
    var hasEnoughHistory: Bool {
        resolvedTasks >= PlanningConfig.minimumResolvedTasks && historyDays >= PlanningConfig.minimumHistoryDays
    }

    /// Share of tasks finished across all subjects, starting from one half.
    var overallCompletion: Double {
        let successes = subjects.values.reduce(0) { $0 + $1.successes }
        let failures = subjects.values.reduce(0) { $0 + $1.failures }
        return (1 + successes) / (2 + successes + failures)
    }

    /// Share of tasks finished lately (`PlanningConfig.recentDays`), unweighted. It shows a child whose effort is
    /// changing sooner than the slowly fading estimates do.
    var recentCompletion: Double {
        Double(1 + recentSuccesses) / Double(2 + recentSuccesses + recentFailures)
    }

    /// Chance the child finishes a task in this subject. With little evidence it stays near their overall rate.
    func completionProbability(subject: String) -> Double {
        let stats = stats(for: subject)
        let startingWeight = 2.0
        return (startingWeight * overallCompletion + stats.successes)
            / (startingWeight + stats.successes + stats.failures)
    }

    /// Weighted outcomes known for this subject (finished plus not finished).
    func evidence(subject: String) -> Double {
        let stats = stats(for: subject)
        return stats.successes + stats.failures
    }

    /// How long tasks in this subject really take compared with the plan (1 = as planned).
    func pace(subject: String) -> Double {
        let stats = stats(for: subject)
        return exp(stats.paceLogSum / (stats.paceWeight + 2))
    }

    /// Share of rated tasks in this subject the family marked hard, starting from none.
    func hardShare(subject: String) -> Double {
        let stats = stats(for: subject)
        return stats.hardWeight / (stats.ratedWeight + 1)
    }

    private func stats(for subject: String) -> SubjectStats {
        subjects[LearningProgress.subjectKey(subject)] ?? SubjectStats()
    }

    /// Minutes the child usually finishes on this weekday ("Mon"), starting from the hours the family set.
    func capacity(on day: String, hoursPerDay: Int) -> Double {
        let stats = weekdays[day] ?? WeekdayStats()
        return (stats.finished + Double(hoursPerDay * 60)) / (stats.days + 1)
    }

    /// Share of planned minutes finished on this weekday ("Mon"), starting from one fully finished hour.
    func weekdayFinishShare(on day: String) -> Double {
        let stats = weekdays[day] ?? WeekdayStats()
        return (stats.finished + 60) / (stats.planned + 60)
    }

    /// The hour of day the child most often finishes tasks; the earlier one when two are equal.
    var preferredHour: Int? {
        completionHours.min { (-$0.value, $0.key) < (-$1.value, $1.key) }?.key
    }

    // MARK: - Reading the log

    init(events: [LearningEvent], now: Date = .now, calendar: Calendar = .current) {
        let today = LearningEvent.day(now, calendar: calendar)
        var minutesByDay: [String: DayMinutes] = [:]

        for task in Self.taskHistories(from: events, calendar: calendar).values {
            for outcome in task.outcomes(before: today) {
                let age = Self.age(of: outcome.day, now: now, calendar: calendar)
                add(outcome, of: task, age: age)
                minutesByDay[outcome.day, default: DayMinutes()].add(task.minutes, finished: outcome.finished)
            }
            if let completedAt = task.completedAt {
                addCompletion(of: task, at: completedAt, now: now, calendar: calendar)
            }
        }

        // Today is still going on, so only earlier days say what the child manages on a weekday.
        for (day, minutes) in minutesByDay where day < today {
            guard let date = Self.date(day, calendar: calendar) else { continue }
            let name = WeeklyPlan.dayNames[calendar.mondayBasedWeekday(of: date)]
            let weight = Self.weight(age: calendar.wholeDays(from: date, to: now))
            weekdays[name, default: WeekdayStats()].finished += weight * minutes.finished
            weekdays[name, default: WeekdayStats()].planned += weight * minutes.planned
            weekdays[name, default: WeekdayStats()].days += weight
        }

        outcomes.sort { ($0.day, $0.subject) > ($1.day, $1.subject) }
        if let firstDay = outcomes.last?.day, let start = Self.date(firstDay, calendar: calendar) {
            historyDays = max(0, calendar.wholeDays(from: start, to: now))
        }
    }

    /// Minutes planned and finished on one date.
    private struct DayMinutes {
        var planned = 0.0
        var finished = 0.0

        mutating func add(_ minutes: Int, finished isFinished: Bool) {
            planned += Double(minutes)
            if isFinished { finished += Double(minutes) }
        }
    }

    /// Adds one outcome to the running totals. `age` is how many days ago it was, or nil when the day is unreadable.
    private mutating func add(_ outcome: Outcome, of task: TaskHistory, age: Int?) {
        let weight = Self.weight(age: age)
        outcomes.append(outcome)
        resolvedTasks += 1
        if let age, (1...PlanningConfig.recentDays).contains(age) {
            if outcome.finished { recentSuccesses += 1 } else { recentFailures += 1 }
        }

        var subject = stats(for: outcome.subject)
        var arm = arms[task.arm] ?? ArmStats()
        arm.weight += weight
        if outcome.finished {
            arm.reward += weight * (outcome.difficulty == .hard ? PlanningConfig.hardReward : 1)
            subject.successes += weight
            if let timeTaken = task.timeTaken {
                subject.paceLogSum += weight * log(PlanningConfig.paceRatio(timeTaken))
                subject.paceWeight += weight
            }
            if outcome.difficulty != nil { subject.ratedWeight += weight }
            if outcome.difficulty == .hard { subject.hardWeight += weight }
        } else {
            subject.failures += weight
        }
        arms[task.arm] = arm
        subjects[LearningProgress.subjectKey(outcome.subject)] = subject
    }

    /// Adds what only a finished task shows: the hour it was finished and the topic it covered.
    private mutating func addCompletion(of task: TaskHistory, at date: Date, now: Date, calendar: Calendar) {
        let age = Self.age(of: task.scheduledDay, now: now, calendar: calendar)
        completionHours[calendar.component(.hour, from: date), default: 0] += Self.weight(age: age)

        guard let topic = task.topicID else { return }
        if task.difficulty == .hard { hardTopicIDs.insert(topic) }
        let day = calendar.startOfDay(for: date)
        var review = topicReviews[topic] ?? TopicReview(subject: task.subject, lastDone: day, completions: 0)
        review.lastDone = max(review.lastDone, day)
        review.completions += 1
        topicReviews[topic] = review
    }

    // MARK: - Days in the log

    /// Parses a "yyyy-MM-dd" day from the log in the local calendar.
    static func date(_ day: String, calendar: Calendar = .current) -> Date? {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    /// Whole days from a day in the log to now.
    private static func age(of day: String, now: Date, calendar: Calendar) -> Int? {
        guard let date = date(day, calendar: calendar) else { return nil }
        return calendar.wholeDays(from: date, to: now)
    }

    /// How much an outcome counts: 1 today, half as much after every `PlanningConfig.halfLifeDays`, and nothing when
    /// its day is unreadable.
    private static func weight(age: Int?) -> Double {
        guard let age else { return 0 }
        return pow(0.5, Double(max(0, age)) / PlanningConfig.halfLifeDays)
    }

    // MARK: - One task's history

    /// Replays the log in time order. Events at the same moment keep the order they were logged in.
    private static func taskHistories(from events: [LearningEvent], calendar: Calendar) -> [UUID: TaskHistory] {
        var tasks: [UUID: TaskHistory] = [:]
        let ordered = events.enumerated().sorted {
            ($0.element.occurredAt, $0.offset) < ($1.element.occurredAt, $1.offset)
        }
        for event in ordered.map(\.element) {
            if tasks[event.taskID] == nil {
                tasks[event.taskID] = TaskHistory(firstEvent: event)
            } else {
                tasks[event.taskID]?.apply(event, calendar: calendar)
            }
        }
        return tasks
    }

    /// Where one task stands after its events so far.
    private struct TaskHistory {
        let subject: String
        var topicID: String?
        var scheduledDay: String
        var minutes: Int
        var taskType: TaskType
        var completedAt: Date?
        /// The family took it off the day.
        var isRemoved = false
        /// The planner dropped it, which says nothing about the child.
        var isWithdrawn = false
        var timeTaken: TimeTaken?
        var difficulty: TaskDifficulty?
        /// Days the planner moved the task away from after they had passed undone.
        var missedDays: [String] = []

        var arm: TaskArm { TaskArm(type: taskType, minutes: minutes) }

        /// Nil when the first event about a task does not say which day it was planned for.
        init?(firstEvent event: LearningEvent) {
            guard let day = event.scheduledDate else { return nil }
            subject = event.subject ?? ""
            topicID = event.topicID
            scheduledDay = day
            minutes = event.plannedMinutes ?? 0
            taskType = event.taskType ?? .new
            completedAt = event.kind == .completed ? event.occurredAt : nil
            isRemoved = event.kind == .removed
            isWithdrawn = event.kind == .withdrawn
        }

        mutating func apply(_ event: LearningEvent, calendar: Calendar) {
            switch event.kind {
            case .planned:
                replan(with: event, calendar: calendar)
            case .restored:
                replan(with: event, calendar: calendar)
                isRemoved = false
            case .completed:
                completedAt = event.occurredAt
            case .uncompleted:
                completedAt = nil
                timeTaken = nil
                difficulty = nil
            case .removed:
                isRemoved = true
            case .withdrawn:
                isWithdrawn = true
            case .moved:
                scheduledDay = event.toDate ?? scheduledDay
            case .minutesEdited:
                minutes = event.newMinutes ?? minutes
            case .timeReported:
                timeTaken = event.actualEstimate
            case .rated:
                difficulty = event.rating
            }
        }

        /// Takes the latest day, length and topic from a new plan.
        private mutating func replan(with event: LearningEvent, calendar: Calendar) {
            if let newDay = event.scheduledDate {
                // Moved to a later day after its own day had passed: the child missed it.
                if newDay > scheduledDay, completedAt == nil,
                   scheduledDay < LearningEvent.day(event.occurredAt, calendar: calendar) {
                    missedDays.append(scheduledDay)
                }
                scheduledDay = newDay
            }
            minutes = event.plannedMinutes ?? minutes
            topicID = event.topicID
            taskType = event.taskType ?? taskType
            isWithdrawn = false
        }

        /// Every known outcome: a miss for each day the task was moved away from, then how it ended.
        /// A pending task whose day has not passed has no ending yet.
        func outcomes(before today: String) -> [Outcome] {
            var outcomes = missedDays.map { day in
                Outcome(day: day, subject: subject, finished: false, removed: false, difficulty: nil)
            }
            if completedAt != nil {
                outcomes.append(Outcome(day: scheduledDay, subject: subject, finished: true, removed: false,
                                        difficulty: difficulty))
            } else if !isWithdrawn && (isRemoved || scheduledDay < today) {
                outcomes.append(Outcome(day: scheduledDay, subject: subject, finished: false, removed: isRemoved,
                                        difficulty: nil))
            }
            return outcomes
        }
    }
}
