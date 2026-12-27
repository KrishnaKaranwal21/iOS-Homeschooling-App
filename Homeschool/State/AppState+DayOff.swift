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
        guard let child = findChild(childID), let before = currentWeek(for: childID) else { return nil }
        let day = before.day(for: today)
        guard !before.offDays.contains(day), !before.remainingActivities(on: day).isEmpty else { return nil }
        switch choice {
        case .move(let target):
            let result = before.movingDay(day, to: target)
            saveWeek(result.plan, for: childID)
            return (result, before)
        case .shift(let freeDay):
            let result = before.shiftingDays(from: day, child: child, freeDay: freeDay)
            // Saved in two steps, so the learning log is right about who did what. The family moved the tasks (they were
            // not missed), and the planner took back the ones that no longer fit (their topics were not skipped).
            var moved = result.plan
            moved.activities += result.dropped
            saveWeek(moved, for: childID)
            saveWeek(result.plan, for: childID, cause: .planner)
            return (result, before)
        }
    }

    /// Puts the week back as it was before the day off.
    func undoDayOff(_ before: WeeklyPlan, for childID: Child.ID) {
        saveWeek(before, for: childID)
    }
}
