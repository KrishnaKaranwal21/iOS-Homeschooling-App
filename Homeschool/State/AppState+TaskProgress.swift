import Foundation

/// Ticking tasks and syllabus topics, and the family's answers about how a task went.
extension AppState {
    // MARK: - Tasks

    /// Ticks a task, or takes the tick back, in whichever week it belongs to.
    @discardableResult
    func toggleLearningActivity(_ id: WeekActivity.ID, for childID: Child.ID) -> WeeklyPlan? {
        updateLearningActivity(id, for: childID) { $0.setCompleted(!$0.isDone) }
    }

    /// Sets whether a task is done. Used for ticks from a widget, which carry the time they were made.
    @discardableResult
    func setLearningActivity(_ id: WeekActivity.ID, done: Bool, at date: Date, for childID: Child.ID) -> WeeklyPlan? {
        updateLearningActivity(id, for: childID) { $0.setCompleted(done, at: date) }
    }

    /// Stores how long a finished task took and how hard it felt.
    @discardableResult
    func setFeedback(timeTaken: TimeTaken?, difficulty: TaskDifficulty?,
                     for id: WeekActivity.ID, childID: Child.ID) -> WeeklyPlan? {
        updateLearningActivity(id, for: childID) { activity in
            guard activity.isDone else { return }
            activity.timeTaken = timeTaken
            activity.difficulty = difficulty
        }
    }

    /// Whether to ask "How did it go?" right after a task is ticked. Only Smart planning uses the answers. In the pilot
    /// every family is asked, so both kinds of plan can be compared.
    func asksFeedbackAfterTicking(_ activity: WeekActivity) -> Bool {
        let needsAnswers = preferences.smartPlanning || pilot.enrollment != nil
        return needsAnswers && preferences.askAfterTicking && activity.needsFeedback
    }

    /// Changes one task and saves the week it is in. Returns that week.
    private func updateLearningActivity(_ id: WeekActivity.ID, for childID: Child.ID,
                                        _ change: (inout WeekActivity) -> Void) -> WeeklyPlan? {
        for key in weekKeys(for: childID) {
            guard var plan = weeklyPlans[key],
                  let index = plan.activities.firstIndex(where: { $0.id == id }) else { continue }
            change(&plan.activities[index])
            saveFamilyChange(plan, key: key, for: childID)
            return plan
        }
        return nil
    }

    // MARK: - Syllabus topics

    /// Ticks a syllabus topic, or takes the tick back, straight from the syllabus page. The topic's own tasks follow it.
    /// A topic without a task gets a finished one for today. Returns false when the topic isn't in the child's syllabus.
    @discardableResult
    func setSyllabusTopicCompleted(_ topic: SyllabusTopic, subject: SyllabusSubject,
                                   completed: Bool, for childID: Child.ID) -> Bool {
        guard let child = findChild(childID),
              let chosen = NIOSSyllabus.selectedSubjects(for: child).first(where: { $0.id == subject.id }),
              chosen.topics.contains(topic) else { return false }

        guard completed else {
            reopenTasks(for: topic, in: subject, childID: childID)
            return true
        }
        return completeTasks(for: topic, in: subject, childID: childID)
            || addFinishedTask(for: topic, in: subject, childID: childID)
    }

    /// Finishes every task on the topic, in all weeks. Returns false when there is none.
    private func completeTasks(for topic: SyllabusTopic, in subject: SyllabusSubject, childID: Child.ID) -> Bool {
        var hasTask = false
        updateWeeks(of: childID) { plan in
            for index in plan.activities.indices where plan.activities[index].isAbout(topic, in: subject) {
                hasTask = true
                if !plan.activities[index].isDone { plan.activities[index].setCompleted(true) }
            }
        }
        return hasTask
    }

    /// Opens the topic's finished tasks again. Tasks that only exist because the topic was ticked are removed.
    private func reopenTasks(for topic: SyllabusTopic, in subject: SyllabusSubject, childID: Child.ID) {
        updateWeeks(of: childID) { plan in
            plan.activities.removeAll { $0.isDone && $0.isQuickCompletion == true && $0.isAbout(topic, in: subject) }
            for index in plan.activities.indices
            where plan.activities[index].isDone && plan.activities[index].isAbout(topic, in: subject) {
                plan.activities[index].setCompleted(false)
            }
        }
    }

    /// Adds a finished task for today, for a topic that was ticked without ever being planned.
    private func addFinishedTask(for topic: SyllabusTopic, in subject: SyllabusSubject, childID: Child.ID) -> Bool {
        prepareHomeWeek(for: childID)
        guard var plan = currentWeek(for: childID) else { return false }
        let today = Calendar.current.startOfDay(for: .now)
        var activity = WeekActivity(title: topic.title, subject: subject.name,
                                    date: max(plan.weekStart, min(today, plan.weekEnd)), syllabusTopicID: topic.id)
        activity.isSyllabusGenerated = false
        activity.isQuickCompletion = true
        plan.add(activity)
        // `add` puts an unfinished copy at the end of the list.
        plan.activities[plan.activities.count - 1].setCompleted(true)
        saveWeek(plan, for: childID)
        return true
    }

    /// Applies a change to each of the child's weeks, and saves the ones that are different afterwards.
    private func updateWeeks(of childID: Child.ID, _ change: (inout WeeklyPlan) -> Void) {
        for key in weekKeys(for: childID) {
            guard let saved = weeklyPlans[key] else { continue }
            var plan = saved
            change(&plan)
            if plan != saved { saveFamilyChange(plan, key: key, for: childID) }
        }
    }
}
