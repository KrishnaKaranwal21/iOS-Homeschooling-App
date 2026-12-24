import Foundation

/// One task card on Home. Two tasks in the same subject get a card each.
struct HomeLearningTask: Identifiable {
    let activity: WeekActivity
    let subjectName: String
    /// The subject's place in the child's list, which picks the card's colour.
    let subjectIndex: Int

    var id: WeekActivity.ID { activity.id }
}

extension LearningProgress {
    /// The task cards for one day, in the day's own order (the planner puts harder work first).
    func homeTasks(on date: Date) -> [HomeLearningTask] {
        let dayTasks = plan.activities(on: plan.day(for: date))
            .filter { Calendar.current.isDate($0.date, inSameDayAs: date) }
        return dayTasks.compactMap { activity in
            let key = Self.subjectKey(activity.subject)
            guard let index = subjects.firstIndex(where: { $0.id == key }) else { return nil }
            return HomeLearningTask(activity: activity, subjectName: subjects[index].name, subjectIndex: index)
        }
    }
}
