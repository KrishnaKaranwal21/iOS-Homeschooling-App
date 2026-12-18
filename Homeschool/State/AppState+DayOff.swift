import Foundation

/// One-tap day off (sick day, holiday): the day's tasks move on, and the day does not count as skipped.
extension AppState {
    /// Takes `today` off for the child and returns what happened (with the week before, for undo), or nil when there
    /// is nothing to move.
    /// - Parameter moveTo: a later day of this week to move the whole day to; nil fits the tasks into the coming
    ///   learning days instead.
    func takeDayOff(for childID: Child.ID, today: Date = .now,
                    moveTo: String? = nil) -> (result: WeeklyPlan.DayOffResult, before: WeeklyPlan)? {
        guard let child = children.first(where: { $0.id == childID }), let before = weeklyPlans[childID.uuidString] else {
            return nil
        }
        let day = before.day(for: today)
        guard !before.offDays.contains(day), before.activities(on: day).contains(where: { !$0.isDone }) else { return nil }
        if let moveTo {
            let result = before.movingDay(day, to: moveTo)
            saveWeek(result.plan, for: childID, cause: .family)
            return (result, before)
        }
        let result = before.takingDayOff(day, child: child)
        // Moves are the family's (logged as moved, never as missed); dropped planner tasks are the planner's
        // (withdrawn, so their topics are not counted as skipped either).
        var moved = result.plan
        moved.activities += result.dropped
        saveWeek(moved, for: childID, cause: .family)
        saveWeek(result.plan, for: childID, cause: .planner)
        return (result, before)
    }

    /// Puts the week back as it was before the day off.
    func undoDayOff(_ before: WeeklyPlan, for childID: Child.ID) {
        saveWeek(before, for: childID, cause: .family)
    }
}
