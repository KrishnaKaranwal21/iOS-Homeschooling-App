import Foundation

/// Starter tasks built only from the subjects the family chose: one task per subject on every learning day,
/// sharing the child's hours per day. Verified syllabus topics are used in order when available; once a subject's
/// topics are all used, its tasks revise finished topics (or, with none finished, review the subject's notes).
/// A day never holds more than the child's hours, and parent help stays within the support hours.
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
        var weekTopics = Set(kept.compactMap(\.syllabusTopicID))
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
            var helpLeft = child.supportHours * 60 - dayKept.reduce(0) { $0 + $1.helpMinutes }
            // Every chosen subject gets a task on every learning day, as many as fit at 5 minutes each; the title
            // rotates so days differ.
            let chosen = Array(subjects.filter { !usedKeys.contains(LearningProgress.subjectKey($0)) }.prefix(budget / 5))
            guard !chosen.isEmpty else { continue }
            let base = max(5, (budget / chosen.count / 5) * 5)
            var remaining = budget
            for (index, subject) in chosen.enumerated() {
                let minutes = index == chosen.count - 1 ? max(5, remaining) : base
                remaining -= minutes
                let slot = week + position + index
                let topics = NIOSSyllabus.subject(named: subject, level: child.level)?.planningTopics ?? []
                // A topic title is only ever used with its topic link, so a task never looks family-made.
                let generic = TaskIdeas.genericTitles(for: subject)
                let help = max(0, min(15, minutes, helpLeft))
                helpLeft -= help
                var activity = WeekActivity(
                    title: topics.isEmpty ? TaskIdeas.title(for: subject, level: child.level, slot: slot)
                        : generic[slot % generic.count],
                    subject: subject, date: date, minutes: minutes, helpMinutes: help)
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
                if activity.syllabusTopicID == nil {
                    // Every topic is used: revise a finished one this week has not touched yet.
                    let finished = topics.filter { request.completedTopicIDs.contains($0.id) && !weekTopics.contains($0.id) }
                    if !finished.isEmpty {
                        let topic = finished[slot % finished.count]
                        activity.title = topic.title
                        activity.syllabusTopicID = topic.id
                        activity.isSyllabusGenerated = true
                        activity.taskType = .revision
                        activity.minutes = min(minutes, PlanningConfig.revisionMaxMinutes)
                    }
                }
                if let topicID = activity.syllabusTopicID {
                    usedTopics.insert(topicID)
                    weekTopics.insert(topicID)
                }
                result.append(activity)
            }
        }
        return result
    }
}
