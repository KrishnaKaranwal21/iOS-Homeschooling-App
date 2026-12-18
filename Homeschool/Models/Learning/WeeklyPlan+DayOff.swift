import Foundation

// MARK: - Day off

extension WeeklyPlan {
    /// What taking a day off did, for the notice on Home.
    struct DayOffResult {
        var plan: WeeklyPlan
        /// Tasks moved to a later day this week.
        var moved: [WeekActivity] = []
        /// Planner tasks with no room left this week; their topics come back next week.
        var dropped: [WeekActivity] = []
    }

    /// Days the family took off this week (sick day, holiday). Planners leave them empty.
    var offDays: Set<String> { daysOff ?? [] }

    /// Takes `day` off: its unfinished tasks move to the next learning days of this week where there is time (the
    /// least busy day first). The family's own tasks always move if there is a later day; planner tasks that do not
    /// fit are dropped, and their topics come back in later plans. Finished tasks stay.
    func takingDayOff(_ day: String, child: Child) -> DayOffResult {
        var result = DayOffResult(plan: self)
        let dayIndex = Self.dayNames.firstIndex(of: day) ?? 0
        let later = Self.dayNames.enumerated()
            .filter { $0.offset > dayIndex && child.learningDays.contains($0.element) && !offDays.contains($0.element) }
            .map(\.element)
        let limit = child.hoursPerDay * 60
        var load = Dictionary(uniqueKeysWithValues: later.map { ($0, minutes(on: $0)) })
        // The family's own tasks first, so they get the room; then planner tasks, longest first.
        let pending = activities(on: day).filter { !$0.isDone }
            .sorted { ($0.isAutoPlanned ? 1 : 0, -$0.minutes) < ($1.isAutoPlanned ? 1 : 0, -$1.minutes) }
        for task in pending {
            let fitting = later.filter { (load[$0] ?? 0) + task.minutes <= limit }
            let target = fitting.min { ((load[$0] ?? 0), order(of: $0)) < ((load[$1] ?? 0), order(of: $1)) }
                ?? (task.isAutoPlanned ? nil : later.min { ((load[$0] ?? 0), order(of: $0)) < ((load[$1] ?? 0), order(of: $1)) })
            guard let index = result.plan.activities.firstIndex(where: { $0.id == task.id }) else { continue }
            if let target {
                result.plan.activities[index].date = date(for: target)
                load[target, default: 0] += task.minutes
                result.moved.append(result.plan.activities[index])
            } else if task.isAutoPlanned {
                result.plan.activities.remove(at: index)
                result.dropped.append(task)
            }
        }
        result.plan.daysOff = offDays.union([day])
        return result
    }

    /// Days after `day` this week that a whole day can move to, learning days or not (a Saturday catch-up).
    func daysAfter(_ day: String) -> [String] {
        Array(Self.dayNames.drop { $0 != day }.dropFirst()).filter { !offDays.contains($0) }
    }

    /// Takes `day` off by moving all its unfinished tasks to `target` together. They are pinned there (the family
    /// chose the day), so planners keep them; `target` joins the week if it was not a learning day.
    func movingDay(_ day: String, to target: String) -> DayOffResult {
        var result = DayOffResult(plan: self)
        let targetDate = date(for: target)
        for index in result.plan.activities.indices {
            let task = result.plan.activities[index]
            guard !task.isDone, Calendar.current.isDate(task.date, inSameDayAs: date(for: day)) else { continue }
            result.plan.activities[index].date = targetDate
            result.plan.activities[index].isPinned = true
            result.moved.append(result.plan.activities[index])
        }
        result.plan.daysOff = offDays.union([day])
        if !result.plan.days.contains(target) {
            result.plan.days = Self.dayNames.filter { result.plan.days.contains($0) || $0 == target }
        }
        return result
    }

    private func order(of day: String) -> Int { Self.dayNames.firstIndex(of: day) ?? 0 }
}
