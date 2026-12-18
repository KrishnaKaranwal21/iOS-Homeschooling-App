import Foundation

// MARK: - HomeLearningTask

/// Each dated activity keeps its own card identity, even when several activities share a curriculum subject.
struct HomeLearningTask: Identifiable {
    let activity: WeekActivity
    let subjectName: String
    let subjectIndex: Int
    let showsActivityTitle: Bool
    var id: WeekActivity.ID { activity.id }
}

// MARK: - LearningProgress extensions

extension LearningProgress {
    func homeTasks(on date: Date) -> [HomeLearningTask] {
        let scheduled = plan.activities(on: plan.day(for: date)).filter {
            Calendar.current.isDate($0.date, inSameDayAs: date)
        }
        // In the day's own order (the planner puts harder work first), keeping each subject's colour.
        let position = Dictionary(scheduled.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
        return subjects.enumerated().flatMap { index, subject in
            let activities = scheduled.filter { Self.subjectKey($0.subject) == subject.id }
            return activities.map { activity in
                HomeLearningTask(activity: activity, subjectName: subject.name,
                                 subjectIndex: index, showsActivityTitle: activities.count > 1)
            }
        }.sorted { (position[$0.id] ?? .max) < (position[$1.id] ?? .max) }
    }
}

// MARK: - TaskItem

struct TaskItem: Identifiable, Equatable {
    let id = UUID()
    let subject: String
    let title: String
    var isDone = false
}
