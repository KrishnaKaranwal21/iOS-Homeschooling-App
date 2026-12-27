import Foundation

// MARK: - ProgressRange

/// The period chosen on the Progress page.
enum ProgressRange: String, Identifiable, CaseIterable {
    case day = "Day", week = "Week", month = "Month"
    var id: String { rawValue }
    /// "day", "week" or "month", for the middle of a sentence.
    var name: String { rawValue.lowercased() }

    /// The day, the week (from Monday) or the month that `date` is in. It ends at the first moment after it.
    func interval(around date: Date, calendar: Calendar) -> DateInterval {
        switch self {
        case .day:
            let start = calendar.startOfDay(for: date)
            return DateInterval(start: start, end: calendar.adding(days: 1, to: start))
        case .week:
            let monday = calendar.startOfLearningWeek(for: date)
            return DateInterval(start: monday, end: calendar.adding(days: 7, to: monday))
        case .month:
            return calendar.dateInterval(of: .month, for: date)!
        }
    }
}

// MARK: - ProgressTimeline

/// A child's tasks in one day, week or month, taken from the current and the past weeks, and the bars of the chart.
struct ProgressTimeline {
    let interval: DateInterval
    let buckets: [ProgressChartBucket]
    /// Tasks planned in the period.
    let activities: [WeekActivity]
    /// Tasks finished in the period, whichever day they were planned for.
    let creditedActivities: [WeekActivity]

    init(plans: [WeeklyPlan], range: ProgressRange, selectedDate: Date, calendar: Calendar = .current) {
        let interval = range.interval(around: selectedDate, calendar: calendar)
        func isInside(_ date: Date) -> Bool { date >= interval.start && date < interval.end }

        let allTasks = Self.uniqueTasks(in: plans, calendar: calendar)
        let planned = allTasks.filter { isInside($0.date) }.sorted { $0.date < $1.date }
        let credited = allTasks.filter { task in
            guard let date = task.creditDate else { return false }
            return isInside(date)
        }

        self.interval = interval
        activities = planned
        creditedActivities = credited
        if range == .day {
            buckets = Self.taskBuckets(on: interval.start, planned: planned, credited: credited)
        } else {
            buckets = Self.dayBuckets(in: interval, range: range, planned: planned, credited: credited, calendar: calendar)
        }
    }

    var plannedMinutes: Int { activities.totalMinutes }
    /// Time really learned, from the "Time it took" answers.
    var loggedMinutes: Int { creditedActivities.totalLearnedMinutes }
    var completionPercentage: Int { LearningProgress.completionPercentage(for: activities) }

    /// Every task once. The current week comes first in `plans`, so an older copy of a week or task is ignored.
    private static func uniqueTasks(in plans: [WeeklyPlan], calendar: Calendar) -> [WeekActivity] {
        var seenWeeks: Set<Date> = []
        let weeks = plans.filter { seenWeeks.insert(calendar.startOfDay(for: $0.weekStart)).inserted }
        var seenTasks: Set<WeekActivity.ID> = []
        return weeks.flatMap(\.activities).filter { seenTasks.insert($0.id).inserted }
    }

    /// The chart for one day: a bar for each task.
    private static func taskBuckets(on date: Date, planned: [WeekActivity], credited: [WeekActivity]) -> [ProgressChartBucket] {
        let plannedIDs = Set(planned.map(\.id))
        let creditedIDs = Set(credited.map(\.id))
        let tasks = planned + credited.filter { !plannedIDs.contains($0.id) }
        return tasks.enumerated().map { index, task in
            ProgressChartBucket(id: task.id.uuidString, date: date, label: "\(index + 1)", title: task.title,
                                activities: plannedIDs.contains(task.id) ? [task] : [],
                                creditedActivities: creditedIDs.contains(task.id) ? [task] : [])
        }
    }

    /// The chart for a week or a month: a bar for each day.
    private static func dayBuckets(in interval: DateInterval, range: ProgressRange, planned: [WeekActivity],
                                   credited: [WeekActivity], calendar: Calendar) -> [ProgressChartBucket] {
        let dayCount = calendar.wholeDays(from: interval.start, to: interval.end)
        return (0..<dayCount).map { offset in
            let date = calendar.adding(days: offset, to: interval.start)
            let weekday = WeeklyPlan.dayNames[calendar.mondayBasedWeekday(of: date)]
            let dayOfMonth = "\(calendar.component(.day, from: date))"
            return ProgressChartBucket(
                id: "day-\(date.timeIntervalSince1970)", date: date,
                label: range == .week ? weekday : dayOfMonth,
                title: date.formatted(.dateTime.weekday(.wide).day().month()),
                activities: planned.filter { calendar.isDate($0.date, inSameDayAs: date) },
                creditedActivities: credited.filter { calendar.isDate($0.creditDate ?? $0.date, inSameDayAs: date) })
        }
    }
}

// MARK: - ProgressChartBucket

/// One bar of the progress chart: a task on the day chart, a day on the week and month charts.
struct ProgressChartBucket: Identifiable {
    let id: String
    let date: Date
    let label: String
    let title: String
    let activities: [WeekActivity]
    let creditedActivities: [WeekActivity]

    var plannedMinutes: Int { activities.totalMinutes }
    /// Time really learned, from the "Time it took" answers.
    var loggedMinutes: Int { creditedActivities.totalLearnedMinutes }
    var isComplete: Bool { !activities.isEmpty && activities.allSatisfy(\.isDone) }
}
