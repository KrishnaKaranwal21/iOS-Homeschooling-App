import Foundation

/// One-tap day off (sick day, holiday): the day's tasks move on, and the day does not count as skipped.
extension AppState {
    /// How "Take today off" moves the day's tasks.
    enum DayOffChoice: Equatable {
        /// Everything shifts one day later, in order, optionally ending on a free day that joins the week.
        case shift(freeDay: String?)
        /// The whole day moves to this later day.
        case move(to: String)
    }

    /// Takes `today` off for the child and returns what happened (with the week before, for undo), or nil when there
    /// is nothing to move.
    func takeDayOff(for childID: Child.ID, today: Date = .now,
                    _ choice: DayOffChoice) -> (result: WeeklyPlan.DayOffResult, before: WeeklyPlan)? {
        guard let child = children.first(where: { $0.id == childID }), let before = weeklyPlans[childID.uuidString] else {
            return nil
        }
        let day = before.day(for: today)
        guard !before.offDays.contains(day), before.activities(on: day).contains(where: { !$0.isDone }) else { return nil }
        switch choice {
        case .move(let target):
            let result = before.movingDay(day, to: target)
            saveWeek(result.plan, for: childID, cause: .family)
            return (result, before)
        case .shift(let freeDay):
            let result = before.shiftingDays(from: day, child: child, freeDay: freeDay)
            // Moves are the family's (logged as moved, never as missed); dropped planner tasks are the planner's
            // (withdrawn, so their topics are not counted as skipped either).
            var moved = result.plan
            moved.activities += result.dropped
            saveWeek(moved, for: childID, cause: .family)
            saveWeek(result.plan, for: childID, cause: .planner)
            return (result, before)
        }
    }

    /// Puts the week back as it was before the day off.
    func undoDayOff(_ before: WeeklyPlan, for childID: Child.ID) {
        saveWeek(before, for: childID, cause: .family)
    }
}
