import Foundation

/// Starter tasks built only from the subjects the family chose: one task per subject on every learning day,
/// sharing the child's hours per day. Verified syllabus topics are used in order when available; once a subject's
/// topics are all used, its tasks revise finished topics (or, with none finished, review the subject's notes).
/// A day never holds more than the child's hours, and parent help stays within the support hours.
struct RuleBasedPlanEngine: PlanEngine {
    func plannedActivities(for request: PlanRequest) -> [WeekActivity] {
        let subjects = request.child.subjectsToPlan
        let weekNumber = Calendar.current.component(.weekOfYear, from: request.week.weekStart)
        var topicsThisWeek = Set(request.kept.compactMap(\.syllabusTopicID))
        var result: [WeekActivity] = []
        for (dayIndex, day) in request.days.enumerated() {
            for (taskIndex, emptyTask) in emptyTasks(on: day, subjects: subjects, request: request).enumerated() {
                // Goes up from day to day and from subject to subject, so titles that take turns don't repeat.
                let turn = weekNumber + dayIndex + taskIndex
                let task = addingTopic(to: emptyTask, turn: turn, topicsThisWeek: topicsThisWeek, request: request)
                if let topicID = task.syllabusTopicID { topicsThisWeek.insert(topicID) }
                result.append(task)
            }
        }
        return result
    }

    /// A day's tasks before they get a topic: one per subject, sharing the time the family's own tasks leave free.
    private func emptyTasks(on day: String, subjects: [String], request: PlanRequest) -> [WeekActivity] {
        let child = request.child
        let date = request.week.date(for: day)
        let keptTasks = request.kept.filter { Calendar.current.isDate($0.date, inSameDayAs: date) }
        let keptSubjects = Set(keptTasks.map { LearningProgress.subjectKey($0.subject) })
        let freeMinutes = child.hoursPerDay * 60 - keptTasks.totalMinutes
        guard freeMinutes >= 10 else { return [] }

        // As many subjects as fit at 5 minutes each.
        let daySubjects = subjects.filter { !keptSubjects.contains(LearningProgress.subjectKey($0)) }.prefix(freeMinutes / 5)
        var tasks: [WeekActivity] = []
        var minutesLeft = freeMinutes
        var helpLeft = child.supportHours * 60 - keptTasks.totalHelpMinutes
        for subject in daySubjects {
            // Equal shares in steps of 5 minutes. The last subject takes what is left over.
            let isLast = tasks.count == daySubjects.count - 1
            let minutes = max(5, isLast ? minutesLeft : freeMinutes / daySubjects.count / 5 * 5)
            let help = max(0, min(PlanningConfig.helpMinutesPerTask, minutes, helpLeft))
            minutesLeft -= minutes
            helpLeft -= help
            tasks.append(WeekActivity(subject: subject, date: date, minutes: minutes, helpMinutes: help))
        }
        return tasks
    }

    private func addingTopic(to emptyTask: WeekActivity, turn: Int, topicsThisWeek: Set<String>,
                             request: PlanRequest) -> WeekActivity {
        var task = emptyTask
        // The same day and subject planned earlier: keep its id, and its topic while that is still free.
        let earlier = request.reusing.first {
            Calendar.current.isDate($0.date, inSameDayAs: task.date)
                && LearningProgress.subjectKey($0.subject) == LearningProgress.subjectKey(task.subject)
        }
        if let earlier { task.id = earlier.id }

        let topics = NIOSSyllabus.planningTopics(for: task.subject, level: request.child.level)
            .filter { !topicsThisWeek.contains($0.id) }
        let newTopics = topics.filter { !request.completedTopicIDs.contains($0.id) }
        if let topic = newTopics.first(where: { $0.id == earlier?.syllabusTopicID }) ?? newTopics.first {
            task.setTopic(topic)
        } else if !topics.isEmpty {
            // Nothing new is left, so these are all finished topics: revise one of them.
            task.setTopic(topics[turn % topics.count])
            task.taskType = .revision
            task.minutes = min(task.minutes, PlanningConfig.revisionMaxMinutes)
        } else {
            // A topic title is only ever used with its topic link, so a task never looks family-made.
            task.title = TaskIdeas.genericTitle(for: task.subject, turn: turn)
        }
        return task
    }
}
