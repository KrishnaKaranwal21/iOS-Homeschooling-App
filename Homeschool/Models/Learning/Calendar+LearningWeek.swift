import Foundation

/// Date helpers for a learning week, which starts on Monday.
extension Calendar {
    /// `date` moved by whole days. A negative number goes back.
    func adding(days: Int, to date: Date) -> Date {
        self.date(byAdding: .day, value: days, to: date) ?? date
    }

    /// Whole days from one date to another, counted from midnight to midnight.
    func wholeDays(from start: Date, to end: Date) -> Int {
        dateComponents([.day], from: startOfDay(for: start), to: startOfDay(for: end)).day ?? 0
    }

    /// 0 for Monday up to 6 for Sunday, the order of `WeeklyPlan.dayNames`.
    func mondayBasedWeekday(of date: Date) -> Int {
        // The system counts from Sunday = 1, so Monday (2) has to become 0.
        (component(.weekday, from: date) + 5) % 7
    }

    /// Midnight on the Monday of the week `date` is in.
    func startOfLearningWeek(for date: Date) -> Date {
        adding(days: -mondayBasedWeekday(of: date), to: startOfDay(for: date))
    }

    /// Minutes after midnight, for example 570 for 9:30.
    func minuteOfDay(_ date: Date) -> Int {
        component(.hour, from: date) * 60 + component(.minute, from: date)
    }
}
