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

    /// Days after `day` this week that are not learning days, so a shifted week can end on one (a Saturday catch-up).
    func freeDays(after day: String, child: Child) -> [String] {
        daysAfter(day).filter { !child.learningDays.contains($0) && !child.isBeforeStart(date(for: $0)) }
    }

    /// Takes `day` off by shifting the schedule one day later, in order: its unfinished tasks go to the next learning
    /// day, that day's to the one after, and so on. With `freeDay` (a later day that is not a learning day), the
    /// chain stops there: it joins the week and keeps what it is given. Without one, the last learning day's planner
    /// tasks have no day left this week and are dropped (their topics come back next week); the family's own tasks
    /// stay on that last day. Finished tasks never move.
    func shiftingDays(from day: String, child: Child, freeDay: String? = nil) -> DayOffResult {
        var result = DayOffResult(plan: self)
        let start = order(of: day)
        var chain = Self.dayNames.enumerated()
            .filter { $0.offset > start && !offDays.contains($0.element) && !child.isBeforeStart(date(for: $0.element))
                && (child.learningDays.contains($0.element) || $0.element == freeDay) }
            .map(\.element)
        if let freeDay, let stop = chain.firstIndex(of: freeDay) { chain = Array(chain[...stop]) }
        let calendar = Calendar.current
        func unfinished(on name: String) -> [Int] {
            result.plan.activities.indices.filter {
                !result.plan.activities[$0].isDone && calendar.isDate(result.plan.activities[$0].date, inSameDayAs: date(for: name))
            }
        }
        // Work back from the end of the chain so each day's tasks land on a day that has already been emptied.
        let days = [day] + chain
        for position in stride(from: days.count - 1, through: 0, by: -1) {
            let from = days[position]
            let indices = unfinished(on: from)
            guard !indices.isEmpty else { continue }
            if position + 1 < days.count {
                let to = days[position + 1]
                for index in indices {
                    result.plan.activities[index].date = date(for: to)
                    // The free day is not a learning day, so planners would clear it: the family chose it.
                    if to == freeDay { result.plan.activities[index].isPinned = true }
                    result.moved.append(result.plan.activities[index])
                }
            } else if from != freeDay {
                // The last day has nowhere to go this week: planner tasks come back next week, the family's own stay.
                for index in indices.reversed() where result.plan.activities[index].isAutoPlanned {
                    result.dropped.append(result.plan.activities.remove(at: index))
                }
            }
        }
        result.plan.daysOff = offDays.union([day])
        if let freeDay, result.moved.contains(where: { calendar.isDate($0.date, inSameDayAs: date(for: freeDay)) }),
           !result.plan.days.contains(freeDay) {
            result.plan.days = Self.dayNames.filter { result.plan.days.contains($0) || $0 == freeDay }
        }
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
