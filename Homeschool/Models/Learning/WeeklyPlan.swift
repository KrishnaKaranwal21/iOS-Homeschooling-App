import Foundation

// MARK: - WeekActivity

struct WeekActivity: Identifiable, Codable, Equatable {
    var id = UUID()
    var title = ""
    var subject = "Coding"
    var date: Date
    var time: Date? = nil
    var minutes = 45
    var helpMinutes = 15
    var repeatRule: ActivityRepeat = .never
    var reminder = false
    var smallSteps = ""
    var notes = ""
    var isDone = false
    var completedAt: Date? = nil
    /// Stable NIOS topic identity; absent in plans saved before the syllabus feature.
    var syllabusTopicID: String? = nil
    var isSyllabusGenerated: Bool? = nil
    /// Made by ticking a topic's circle on the syllabus page, so un-ticking it removes it again.
    var isQuickCompletion: Bool? = nil
    /// The family's answer to "how long did it take?" once the task is done. Cleared if it is undone.
    var timeTaken: TimeTaken? = nil
    /// How hard the task felt, once it is done. Cleared if it is undone.
    var difficulty: TaskDifficulty? = nil
    /// Planned by the adaptive planner rather than the rules; logged as `source: adaptive`.
    var isPlannedByModel: Bool? = nil
    /// New learning, revision or past-paper practice. Nil in older plans, which means new learning.
    var taskType: TaskType? = nil
    /// The family moved this task to its day on purpose (a whole day moved with "Take today off"), so planners
    /// keep it where it is.
    var isPinned: Bool? = nil

    /// A planned revision of a topic the child has already finished.
    var isRevision: Bool { taskType == .revision }

    /// Time really spent on a finished task: the planned minutes adjusted by the family's "Time it took" answer
    /// (`PlanningConfig.paceRatio`), to the nearest 5 minutes; the planned minutes without an answer.
    var learnedMinutes: Int {
        guard let timeTaken else { return minutes }
        return max(5, Int((Double(minutes) * PlanningConfig.paceRatio(timeTaken) / 5).rounded()) * 5)
    }

    /// A finished task still missing one of the "How did it go?" answers.
    var needsFeedback: Bool { isDone && (timeTaken == nil || difficulty == nil) }

    /// Older saves have no completion timestamp; retain their original scheduled-day credit.
    var creditDate: Date? { isDone ? (completedAt ?? date) : nil }

    /// A pending task the planner generated and the family has not customised. These follow the child's profile;
    /// completed and hand-made tasks never do.
    var isAutoPlanned: Bool {
        !isDone && time == nil && smallSteps.isEmpty && notes.isEmpty && !reminder && isPinned != true
            && (isSyllabusGenerated == true
                || (syllabusTopicID == nil && TaskIdeas.isStock(title: title, subject: subject))
                || (isSyllabusGenerated == nil && syllabusTopicID == nil
                    && TaskIdeas.isUnlinkedTopicTitle(title, subject: subject)))
    }

    mutating func setCompleted(_ completed: Bool, at date: Date = .now) {
        if completed && !isDone { completedAt = date }
        if !completed {
            completedAt = nil
            timeTaken = nil
            difficulty = nil
        }
        isDone = completed
    }
}

// MARK: - ActivityRepeat

enum ActivityRepeat: String, Codable, CaseIterable {
    case never = "Does not repeat"
    case learningDays = "Every learning day"
    case daily = "Every day"
}

// MARK: - WeeklyPlan

/// A dated week belongs to one child; every saved edit and completion feeds Home and Progress.
struct WeeklyPlan: Codable, Equatable {
    static let dayNames = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    static let fullDayNames = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]

    var weekStart: Date
    var days: [String]
    var hoursPerDay: Int
    var activities: [WeekActivity]
    var startTimes: [String: Date] = [:]
    /// The day the adaptive planner last re-planned this week's coming days, so it runs once a day.
    var replannedOn: Date? = nil
    /// Days the family took off (`shiftingDays`, `movingDay`); nil in plans saved before 18 Dec 2026. Read through `offDays`.
    var daysOff: Set<String>? = nil

    var weekEnd: Date { Calendar.current.date(byAdding: .day, value: 6, to: weekStart)! }

    func date(for day: String) -> Date {
        Calendar.current.date(byAdding: .day, value: Self.dayNames.firstIndex(of: day) ?? 0, to: weekStart)!
    }

    func day(for date: Date) -> String {
        let weekday = Calendar.current.component(.weekday, from: date)
        return Self.dayNames[(weekday + 5) % 7]
    }

    func activities(on day: String) -> [WeekActivity] {
        activities.filter { Calendar.current.isDate($0.date, inSameDayAs: date(for: day)) }
            .sorted { left, right in
                switch (left.time, right.time) {
                case let (a?, b?):
                    let calendar = Calendar.current
                    let leftMinute = calendar.component(.hour, from: a) * 60 + calendar.component(.minute, from: a)
                    let rightMinute = calendar.component(.hour, from: b) * 60 + calendar.component(.minute, from: b)
                    return leftMinute < rightMinute
                case (_?, nil): return true
                default: return false
                }
            }
    }

    func remainingActivities(on day: String) -> [WeekActivity] {
        activities(on: day).filter { !$0.isDone }
    }

    func completedActivities(on day: String) -> [WeekActivity] {
        activities(on: day).filter(\.isDone)
    }

    func learningSummary(on day: String, childName: String) -> DayLearningSummary {
        let completed = completedActivities(on: day)
        return DayLearningSummary(day: day, childName: childName,
                                  minutes: completed.reduce(0) { $0 + $1.learnedMinutes },
                                  activityCount: completed.count)
    }

    /// Completion keeps the activity in the learning log while the pending list hides it.
    @discardableResult
    mutating func complete(_ id: WeekActivity.ID) -> Bool {
        guard let index = activities.firstIndex(where: { $0.id == id }), !activities[index].isDone else { return false }
        activities[index].setCompleted(true)
        return true
    }

    /// Repeated activities have separate IDs, so removing this occurrence leaves other days alone.
    @discardableResult
    mutating func removeForDay(_ id: WeekActivity.ID) -> WeekActivity? {
        guard let index = activities.firstIndex(where: { $0.id == id }) else { return nil }
        return activities.remove(at: index)
    }

    func minutes(on day: String) -> Int {
        activities(on: day).reduce(0) { $0 + $1.minutes }
    }

    var plannedMinutes: Int { activities.reduce(0) { $0 + $1.minutes } }

    /// Adding a learning day leaves existing tasks and completion untouched.
    @discardableResult
    mutating func includeLearningDay(_ day: String) -> Bool {
        guard Self.dayNames.contains(day), !days.contains(day) else { return false }
        days = Self.dayNames.filter { days.contains($0) || $0 == day }
        return true
    }

    mutating func add(_ activity: WeekActivity) {
        var dates = [activity.date]
        if activity.repeatRule != .never {
            dates += Self.dayNames.compactMap { day in
                let date = date(for: day)
                guard date > activity.date,
                      activity.repeatRule == .daily || days.contains(day) else { return nil }
                return date
            }
        }
        for date in dates {
            var copy = activity
            copy.id = UUID()
            copy.date = date
            copy.setCompleted(false)
            activities.append(copy)
            let day = day(for: date)
            if !days.contains(day) { days.append(day) }
        }
        days.sort { Self.dayNames.firstIndex(of: $0)! < Self.dayNames.firstIndex(of: $1)! }
    }

    /// The current calendar week for a child, planned from scratch by `engine`.
    static func firstWeek(for child: Child, now: Date = .now, completedTopicIDs: Set<String> = [],
                          engine: any PlanEngine = RuleBasedPlanEngine()) -> WeeklyPlan {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let mondayOffset = (calendar.component(.weekday, from: today) + 5) % 7
        let start = calendar.date(byAdding: .day, value: -mondayOffset, to: today)!
        // Days before the family's chosen start get nothing.
        let days = dayNames.filter { child.learningDays.contains($0) }
            .filter { !child.isBeforeStart(calendar.date(byAdding: .day, value: dayNames.firstIndex(of: $0) ?? 0, to: start)!) }
        var plan = WeeklyPlan(weekStart: start, days: days, hoursPerDay: child.hoursPerDay, activities: [])
        plan.activities = engine.plannedActivities(for: PlanRequest(
            child: child, days: days, week: plan, kept: [], reusing: [], completedTopicIDs: completedTopicIDs))
        return plan
    }

    /// Brings this week in line with an edited child profile (learning days, hours per day, subjects).
    /// Completed tasks and tasks the family wrote themselves stay; auto-planned pending tasks are rebuilt
    /// from the child's current subjects. Running it twice gives the same plan.
    func reconciled(with child: Child, completedTopicIDs: Set<String> = [],
                    engine: any PlanEngine = RuleBasedPlanEngine()) -> WeeklyPlan {
        var plan = self
        // A day the family took off gets no planned tasks, but stays in the week.
        let wanted = Self.dayNames.filter {
            child.learningDays.contains($0) && !offDays.contains($0) && !child.isBeforeStart(date(for: $0))
        }
        let stock = activities.filter(\.isAutoPlanned)
        let kept = activities.filter { !$0.isAutoPlanned }
        plan.hoursPerDay = child.hoursPerDay
        plan.activities = kept
        let generated = engine.plannedActivities(for: PlanRequest(
            child: child, days: wanted, week: plan, kept: kept, reusing: stock, completedTopicIDs: completedTopicIDs))
        plan.activities = kept + generated
        let calendar = Calendar.current
        plan.days = Self.dayNames.filter { name in
            wanted.contains(name) || offDays.contains(name)
                || plan.activities.contains { calendar.isDate($0.date, inSameDayAs: plan.date(for: name)) }
        }
        return plan
    }

    /// Reuses this calendar week's saved edits and completion; a new week starts from the child's current curriculum and rhythm.
    static func homeWeek(for child: Child, savedPlan: WeeklyPlan?, now: Date = .now, completedTopicIDs: Set<String> = [],
                         engine: any PlanEngine = RuleBasedPlanEngine()) -> WeeklyPlan {
        let generated = firstWeek(for: child, now: now, completedTopicIDs: completedTopicIDs, engine: engine)
        if let savedPlan, Calendar.current.isDate(savedPlan.weekStart, inSameDayAs: generated.weekStart) {
            // Weeks saved before to-dos followed the syllabus are rebuilt once; edits and completions stay.
            return savedPlan.hasOffSyllabusAutoTasks(for: child)
                ? savedPlan.reconciled(with: child, completedTopicIDs: completedTopicIDs, engine: engine) : savedPlan
        }
        return generated
    }

    /// True when a pending, untouched planner task names something the child's syllabus does not:
    /// an old hand-written title, or a title that no longer matches the subject's verified topics.
    func hasOffSyllabusAutoTasks(for child: Child) -> Bool {
        activities.contains { activity in
            activity.isAutoPlanned && activity.syllabusTopicID == nil
                && !TaskIdeas.titles(for: activity.subject, level: child.level).contains(activity.title)
        }
    }
}
