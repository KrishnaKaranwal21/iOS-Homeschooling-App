import Foundation

/// One child's tasks for one week, Monday to Sunday. Home, Progress and the week planner all read and change
/// this plan.
struct WeeklyPlan: Codable, Equatable {
    static let dayNames = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    static let fullDayNames = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]

    /// "Monday" for "Mon".
    static func fullName(of day: String) -> String { fullDayNames[dayNames.firstIndex(of: day) ?? 0] }

    /// The Monday the week starts on.
    var weekStart: Date
    /// The days with learning, as short names ("Mon"), in week order.
    var days: [String]
    var hoursPerDay: Int
    var activities: [WeekActivity]
    /// When each day starts, for days the family set a time for.
    var startTimes: [String: Date] = [:]
    /// The day the adaptive planner last re-planned this week's coming days, so it runs once a day.
    var replannedOn: Date? = nil
    /// Days the family took off. Nil in plans saved before 18 Dec 2026, so read it through `offDays`.
    var daysOff: Set<String>? = nil

    // MARK: - Days and dates

    var weekEnd: Date { Calendar.current.adding(days: 6, to: weekStart) }

    /// The date of a day in this week, for example "Wed".
    func date(for day: String) -> Date {
        Calendar.current.adding(days: Self.dayNames.firstIndex(of: day) ?? 0, to: weekStart)
    }

    /// The short name of a date's weekday, for example "Wed".
    func day(for date: Date) -> String {
        Self.dayNames[Calendar.current.mondayBasedWeekday(of: date)]
    }

    /// Whether the adaptive planner has already re-planned this week on that day.
    func wasReplanned(on date: Date) -> Bool {
        guard let replannedOn else { return false }
        return Calendar.current.isDate(replannedOn, inSameDayAs: date)
    }

    // MARK: - Reading a day

    /// The day's tasks. Those with a set time come first, in time order.
    func activities(on day: String) -> [WeekActivity] {
        let calendar = Calendar.current
        let date = date(for: day)
        func startMinute(_ activity: WeekActivity) -> Int {
            guard let time = activity.time else { return .max }
            return calendar.minuteOfDay(time)
        }
        return activities
            .filter { calendar.isDate($0.date, inSameDayAs: date) }
            .sorted { startMinute($0) < startMinute($1) }
    }

    func remainingActivities(on day: String) -> [WeekActivity] {
        activities(on: day).filter { !$0.isDone }
    }

    func completedActivities(on day: String) -> [WeekActivity] {
        activities(on: day).filter(\.isDone)
    }

    func minutes(on day: String) -> Int {
        activities(on: day).totalMinutes
    }

    var plannedMinutes: Int { activities.totalMinutes }

    /// What was learned on a day, for the card shown when the day's work is done.
    func learningSummary(on day: String, childName: String) -> DayLearningSummary {
        let completed = completedActivities(on: day)
        return DayLearningSummary(day: day, childName: childName, minutes: completed.totalLearnedMinutes,
                                  activityCount: completed.count)
    }

    // MARK: - Changing the week

    /// Marks a task as done. It stays in the plan, so it counts as learning.
    @discardableResult
    mutating func complete(_ id: WeekActivity.ID) -> Bool {
        guard let index = activities.firstIndex(where: { $0.id == id }), !activities[index].isDone else { return false }
        activities[index].setCompleted(true)
        return true
    }

    /// Removes one task. Copies of a repeating task have their own ids, so the other days keep theirs.
    @discardableResult
    mutating func removeForDay(_ id: WeekActivity.ID) -> WeekActivity? {
        guard let index = activities.firstIndex(where: { $0.id == id }) else { return nil }
        return activities.remove(at: index)
    }

    /// Adds a learning day. Existing tasks stay as they are.
    @discardableResult
    mutating func includeLearningDay(_ day: String) -> Bool {
        guard Self.dayNames.contains(day), !days.contains(day) else { return false }
        days = Self.dayNames.filter { days.contains($0) || $0 == day }
        return true
    }

    /// Adds a task and, when it repeats, a copy on each later day it falls on this week.
    mutating func add(_ activity: WeekActivity) {
        for date in [activity.date] + repeatDates(of: activity) {
            var copy = activity
            copy.id = UUID()
            copy.date = date
            copy.setCompleted(false)
            activities.append(copy)
            includeLearningDay(day(for: date))
        }
    }

    /// The later days this week that a repeating task also falls on.
    private func repeatDates(of activity: WeekActivity) -> [Date] {
        guard activity.repeatRule != .never else { return [] }
        let repeatDays = activity.repeatRule == .daily ? Self.dayNames : Self.dayNames.filter { days.contains($0) }
        return repeatDays.map { date(for: $0) }.filter { $0 > activity.date }
    }

    // MARK: - Planning

    /// This week for a child, planned from scratch by `engine`.
    static func firstWeek(for child: Child, now: Date = .now, completedTopicIDs: Set<String> = [],
                          engine: any PlanEngine = RuleBasedPlanEngine()) -> WeeklyPlan {
        let monday = Calendar.current.startOfLearningWeek(for: now)
        var plan = WeeklyPlan(weekStart: monday, days: [], hoursPerDay: child.hoursPerDay, activities: [])
        // Days before the family's chosen start get nothing.
        plan.days = dayNames.filter { child.learningDays.contains($0) && !child.isBeforeStart(plan.date(for: $0)) }
        plan.activities = engine.plannedActivities(for: PlanRequest(
            child: child, days: plan.days, week: plan, kept: [], reusing: [], completedTopicIDs: completedTopicIDs))
        return plan
    }

    /// The saved week if it is still this week, otherwise a new one from the child's current subjects and days.
    static func homeWeek(for child: Child, savedPlan: WeeklyPlan?, now: Date = .now, completedTopicIDs: Set<String> = [],
                         engine: any PlanEngine = RuleBasedPlanEngine()) -> WeeklyPlan {
        let calendar = Calendar.current
        guard let savedPlan, calendar.isDate(savedPlan.weekStart, inSameDayAs: calendar.startOfLearningWeek(for: now)) else {
            return firstWeek(for: child, now: now, completedTopicIDs: completedTopicIDs, engine: engine)
        }
        // Weeks saved before tasks followed the syllabus are rebuilt once; edits and finished tasks stay.
        guard savedPlan.hasOffSyllabusAutoTasks(for: child) else { return savedPlan }
        return savedPlan.reconciled(with: child, completedTopicIDs: completedTopicIDs, engine: engine)
    }

    /// Brings this week in line with an edited child profile (learning days, hours per day, subjects).
    /// Finished tasks and tasks the family wrote stay; the planner's own pending tasks are rebuilt.
    /// Running it twice gives the same plan.
    func reconciled(with child: Child, completedTopicIDs: Set<String> = [],
                    engine: any PlanEngine = RuleBasedPlanEngine()) -> WeeklyPlan {
        let kept = activities.filter { !$0.isAutoPlanned }
        let replaceable = activities.filter(\.isAutoPlanned)
        // A day the family took off gets no planned tasks, but stays in the week.
        let daysToPlan = Self.dayNames.filter {
            child.learningDays.contains($0) && !offDays.contains($0) && !child.isBeforeStart(date(for: $0))
        }

        var plan = self
        plan.hoursPerDay = child.hoursPerDay
        plan.activities = kept
        plan.activities += engine.plannedActivities(for: PlanRequest(
            child: child, days: daysToPlan, week: plan, kept: kept, reusing: replaceable,
            completedTopicIDs: completedTopicIDs))

        plan.days = Self.dayNames.filter { day in
            daysToPlan.contains(day) || offDays.contains(day) || !plan.activities(on: day).isEmpty
        }
        return plan
    }

    /// True when a planner task names something that is not in the child's syllabus: a title from an old version of
    /// the app, or one that no longer matches the subject's topics.
    func hasOffSyllabusAutoTasks(for child: Child) -> Bool {
        activities.contains { activity in
            activity.isAutoPlanned && activity.syllabusTopicID == nil
                && !TaskIdeas.titles(for: activity.subject, level: child.level).contains(activity.title)
        }
    }
}
