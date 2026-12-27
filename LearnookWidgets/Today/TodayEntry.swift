import WidgetKit

/// One moment of the widget: a day, and the chosen child's tasks for it.
struct TodayEntry: TimelineEntry {
    let date: Date
    /// Nil until the app has a child with a plan.
    let child: WidgetSnapshot.Child?
    var showName = true

    var name: String? { showName ? child?.name : nil }
    var tasks: [WidgetSnapshot.Task] { child?.tasks(on: date) ?? [] }
    var isDayOff: Bool { child?.isDayOff(date) ?? false }
    /// False on a day off and on a day without tasks. Then `statusText` says so instead of a list.
    var hasLearning: Bool { !tasks.isEmpty && !isDayOff }

    var doneCount: Int { tasks.filter(\.isDone).count }
    var openTasks: [WidgetSnapshot.Task] { tasks.filter { !$0.isDone } }
    /// The few rows a widget has are for the tasks that are still open.
    var openTasksFirst: [WidgetSnapshot.Task] { openTasks + tasks.filter(\.isDone) }
    var minutesLeft: Int { openTasks.reduce(0) { $0 + $1.minutes } }

    /// Nil without an exam date, and from the day of the exam on.
    var daysUntilExam: Int? {
        guard let days = child?.daysUntilExam(from: date), days > 0 else { return nil }
        return days
    }

    /// What to say when there is no list to show.
    var statusText: String {
        if child == nil { return "Open Learnook to set up a child." }
        if isDayOff { return "Day off. Rest well." }
        return tasks.isEmpty ? "No learning today." : "All done today. Well done!"
    }

    /// "45 min", "2h" or "1h 30m".
    static func duration(_ minutes: Int) -> String {
        let (hours, rest) = minutes.quotientAndRemainder(dividingBy: 60)
        if hours == 0 { return "\(rest) min" }
        return rest == 0 ? "\(hours)h" : "\(hours)h \(rest)m"
    }
}

extension WidgetSnapshot.Child {
    /// For the widget gallery.
    static let sample = WidgetSnapshot.Child(
        id: UUID(), name: "Maya", examDate: nil, daysOff: [],
        days: [Date.now.dayKey(): [
            .init(id: UUID(), title: "Fractions", subject: "Mathematics", symbol: "function",
                  minutes: 30, isDone: true, isRevision: false, tint: 0),
            .init(id: UUID(), title: "Tall Trees", subject: "English", symbol: "character.book.closed",
                  minutes: 45, isDone: false, isRevision: false, tint: 1),
            .init(id: UUID(), title: "Medieval India", subject: "Indian Culture & Heritage", symbol: "building.columns",
                  minutes: 45, isDone: false, isRevision: true, tint: 2)
        ]])
}
