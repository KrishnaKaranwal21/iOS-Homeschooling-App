import Foundation

/// Taking a day off: its unfinished tasks either shift one day later in order, or all move to one chosen day.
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

    // MARK: - Days to choose from

    /// Days after `day` this week that a whole day can move to, learning days or not (a Saturday catch-up).
    func daysAfter(_ day: String) -> [String] {
        guard let index = Self.dayNames.firstIndex(of: day) else { return [] }
        return Self.dayNames[(index + 1)...].filter { !offDays.contains($0) }
    }

    /// Days after `day` this week that are not learning days, so a shifted week can end on one.
    func freeDays(after day: String, child: Child) -> [String] {
        daysAfter(day).filter { !child.learningDays.contains($0) && !child.isBeforeStart(date(for: $0)) }
    }

    // MARK: - Moving everything to one day

    /// Takes `day` off by moving all its unfinished tasks to `target`. The family chose that day, so the tasks are
    /// pinned there, and `target` joins the week if it was not a learning day.
    func movingDay(_ day: String, to target: String) -> DayOffResult {
        var result = DayOffResult(plan: self)
        for index in unfinishedIndices(on: day) {
            result.move(taskAt: index, to: target, pinned: true)
        }
        result.plan.daysOff = offDays.union([day])
        result.plan.includeLearningDay(target)
        return result
    }

    // MARK: - Shifting the schedule by a day

    /// Takes `day` off by shifting the schedule one day later: its unfinished tasks go to the next learning day,
    /// that day's tasks to the one after, and so on. Finished tasks never move.
    ///
    /// With `freeDay` (a later day without learning) the shift ends there, and that day joins the week. Without one,
    /// the planner's tasks on the last learning day are dropped, and the family's own tasks stay on it.
    func shiftingDays(from day: String, child: Child, freeDay: String? = nil) -> DayOffResult {
        var result = DayOffResult(plan: self)
        let chain = [day] + daysToShiftOnto(after: day, child: child, freeDay: freeDay)

        // Start with the last day, so every day has been emptied before the tasks of the day before arrive.
        for position in chain.indices.reversed() {
            let current = chain[position]
            let unfinished = result.plan.unfinishedIndices(on: current)
            if position + 1 < chain.count {
                let next = chain[position + 1]
                for index in unfinished {
                    // The free day is not a learning day, so planners would clear it if its tasks were not pinned.
                    result.move(taskAt: index, to: next, pinned: next == freeDay)
                }
            } else if current != freeDay {
                // Remove from the back, so the earlier positions stay correct.
                for index in unfinished.reversed() where result.plan.activities[index].isAutoPlanned {
                    result.dropped.append(result.plan.activities.remove(at: index))
                }
            }
        }

        result.plan.daysOff = offDays.union([day])
        if let freeDay {
            let freeDate = date(for: freeDay)
            let isUsed = result.moved.contains { Calendar.current.isDate($0.date, inSameDayAs: freeDate) }
            if isUsed { result.plan.includeLearningDay(freeDay) }
        }
        return result
    }

    /// The days after `day` that tasks shift onto, in order: the learning days, ending at `freeDay` if there is one.
    private func daysToShiftOnto(after day: String, child: Child, freeDay: String?) -> [String] {
        var days: [String] = []
        for next in daysAfter(day) where !child.isBeforeStart(date(for: next)) {
            if next == freeDay { return days + [next] }
            if child.learningDays.contains(next) { days.append(next) }
        }
        return days
    }

    /// Positions in `activities` of the day's tasks that are not done.
    private func unfinishedIndices(on day: String) -> [Int] {
        let date = date(for: day)
        return activities.indices.filter {
            !activities[$0].isDone && Calendar.current.isDate(activities[$0].date, inSameDayAs: date)
        }
    }
}

private extension WeeklyPlan.DayOffResult {
    mutating func move(taskAt index: Int, to day: String, pinned: Bool) {
        plan.activities[index].date = plan.date(for: day)
        if pinned { plan.activities[index].isPinned = true }
        moved.append(plan.activities[index])
    }
}
