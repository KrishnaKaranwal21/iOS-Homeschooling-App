import Foundation

extension WidgetSnapshot {
    /// The widget view of each child's current week: every day of the week with its tasks in Home's order.
    static func make(children: [Homeschool.Child], plans: [String: WeeklyPlan], selectedChildID: UUID?,
                     calendar: Calendar = .current) -> WidgetSnapshot {
        let entries = children.compactMap { child -> WidgetSnapshot.Child? in
            guard let plan = plans[child.id.uuidString] else { return nil }
            var days: [String: [Task]] = [:]
            for name in WeeklyPlan.dayNames {
                let tasks = plan.activities(on: name)
                guard !tasks.isEmpty else { continue }
                days[dayKey(plan.date(for: name), calendar: calendar)] = tasks.map { task in
                    Task(id: task.id, title: task.title, subject: task.subject,
                         symbol: SubjectCardPalette.symbol(for: task.subject), minutes: task.minutes,
                         isDone: task.isDone, isRevision: task.isRevision)
                }
            }
            return WidgetSnapshot.Child(id: child.id, name: child.displayName, examDate: child.examDate,
                                        daysOff: plan.offDays.map { dayKey(plan.date(for: $0), calendar: calendar) }.sorted(),
                                        days: days)
        }
        return WidgetSnapshot(children: entries, selectedChildID: selectedChildID)
    }
}
