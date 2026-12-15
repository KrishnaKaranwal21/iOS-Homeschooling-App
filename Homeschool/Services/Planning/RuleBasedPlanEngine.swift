import Foundation

/// Starter tasks built only from the subjects the family chose: one task per subject on every learning day,
/// sharing the child's hours per day. Verified syllabus topics are used in order when available.
struct RuleBasedPlanEngine: PlanEngine {
    func plannedActivities(for request: PlanRequest) -> [WeekActivity] {
        let child = request.child
        let days = request.days
        let kept = request.kept
        let old = request.reusing
        let calendar = Calendar.current
        let syllabusSubjects = NIOSSyllabus.selectedSubjects(for: child)
        let subjects = Array(Set(child.subjectNames + syllabusSubjects.map(\.name))).sorted()
        var usedTopics = request.completedTopicIDs.union(kept.compactMap(\.syllabusTopicID))
        guard !subjects.isEmpty, !days.isEmpty else { return [] }
        let total = child.hoursPerDay * 60
        let week = calendar.component(.weekOfYear, from: request.week.weekStart)
        var result: [WeekActivity] = []
        for (position, day) in days.enumerated() {
            let date = request.week.date(for: day)
            let dayKept = kept.filter { calendar.isDate($0.date, inSameDayAs: date) }
            let usedKeys = Set(dayKept.map { LearningProgress.subjectKey($0.subject) })
            let budget = total - dayKept.reduce(0) { $0 + $1.minutes }
            guard budget >= 10 else { continue }
            // Every chosen subject gets a task on every learning day; the title rotates so days differ.
            let chosen = subjects.filter { !usedKeys.contains(LearningProgress.subjectKey($0)) }
            guard !chosen.isEmpty else { continue }
            let base = max(5, (budget / chosen.count / 5) * 5)
            var remaining = budget
            for (index, subject) in chosen.enumerated() {
                let minutes = index == chosen.count - 1 ? max(5, remaining) : base
                remaining -= minutes
                var activity = WeekActivity(
                    title: TaskIdeas.title(for: subject, level: child.level, slot: week + position + index),
                    subject: subject, date: date, minutes: minutes, helpMinutes: min(15, minutes))
                if let previous = old.first(where: {
                    calendar.isDate($0.date, inSameDayAs: date)
                        && LearningProgress.subjectKey($0.subject) == LearningProgress.subjectKey(subject)
                }) {
                    activity.id = previous.id
                    if let topicID = previous.syllabusTopicID,
                       let topic = NIOSSyllabus.subject(named: subject, level: child.level)?.planningTopics.first(where: { $0.id == topicID }),
                       !usedTopics.contains(topicID) {
                        activity.title = topic.title
                        activity.syllabusTopicID = topic.id
                        activity.isSyllabusGenerated = true
                    }
                }
                if activity.syllabusTopicID == nil,
                   let topic = NIOSSyllabus.subject(named: subject, level: child.level)?.planningTopics.first(where: { !usedTopics.contains($0.id) }) {
                    activity.title = topic.title
                    activity.syllabusTopicID = topic.id
                    activity.isSyllabusGenerated = true
                }
                if let topicID = activity.syllabusTopicID { usedTopics.insert(topicID) }
                result.append(activity)
            }
        }
        return result
    }
}
