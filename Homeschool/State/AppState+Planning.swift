import SwiftUI

/// Weekly plans and learning activities shared by Home, the planner, Progress and the Syllabus tab.
extension AppState {
    /// An added day becomes part of this child's routine; its activities are planned separately.
    @discardableResult
    func addLearningDay(_ day: String, for childID: Child.ID) -> Date? {
        guard let index = children.firstIndex(where: { $0.id == childID }) else { return nil }
        var plan = weeklyPlans[childID.uuidString] ?? .firstWeek(for: children[index])
        guard plan.includeLearningDay(day) else { return nil }
        children[index].learningDays.insert(day)
        saveWeek(plan, for: childID)
        return plan.date(for: day)
    }

    /// Saves shared planner edits and asynchronously resynchronises that child's learning reminders.
    /// What changed is logged as learning events; `cause` says whether the family or the planner changed it.
    func saveWeek(_ plan: WeeklyPlan, for childID: Child.ID, cause: PlanChangeCause = .family) {
        let key = childID.uuidString
        learningEvents.record(LearningEvent.changes(from: weeklyPlans[key], to: plan, childID: childID, cause: cause),
                              for: childID)
        weeklyPlans[key] = plan
        if let child = children.first(where: { $0.id == childID }) {
            Task { await WeekReminders.sync(plan: plan, child: child) }
        }
    }

    /// What the planner has learned about a child from their learning log.
    func learnerProfile(for childID: Child.ID, today: Date = .now) -> LearnerProfile {
        LearnerProfile(events: learningEvents.events(for: childID), now: today)
    }

    /// The adaptive planner when Smart planning is on (it keeps to the rules until a child has enough history),
    /// otherwise the rule-based planner.
    func planEngine(for child: Child, today: Date = .now) -> any PlanEngine {
        guard usesAdaptivePlanning(child.id) else { return RuleBasedPlanEngine() }
        return AdaptivePlanEngine(profile: learnerProfile(for: child.id, today: today), today: today)
    }

    /// Keeps Home, First Week, and Progress on the current calendar week without discarding the previous saved week.
    /// With Smart planning, the coming days are also re-planned once a day, so a missed day is absorbed by the next.
    func prepareHomeWeek(for childID: Child.ID, today: Date = .now) {
        guard let child = children.first(where: { $0.id == childID }) else { return }
        let key = childID.uuidString
        let previous = weeklyPlans[key]
        let completedTopics = Set(learningPlans(for: childID).flatMap(\.activities)
            .filter(\.isDone).compactMap(\.syllabusTopicID))
        pilot.includeNewChildren(children.map(\.id), on: today)
        let adaptive = usesAdaptivePlanning(childID)
        let profile = learnerProfile(for: childID, today: today)
        let engine: any PlanEngine = adaptive ? AdaptivePlanEngine(profile: profile, today: today) : RuleBasedPlanEngine()
        var current = WeeklyPlan.homeWeek(for: child, savedPlan: previous, now: today, completedTopicIDs: completedTopics,
                                          engine: engine)
        // Only once the planner has learned enough: during cold start the week behaves exactly as before.
        if adaptive, profile.hasEnoughHistory {
            let day = Calendar.current.startOfDay(for: today)
            if !(current.replannedOn.map { Calendar.current.isDate($0, inSameDayAs: day) } ?? false) {
                current = current.reconciled(with: child, completedTopicIDs: completedTopics, engine: engine)
                current.replannedOn = day
            }
        }
        guard current != previous else { return }
        // Rebuilding the same calendar week (syllabus migration) updates it in place; only a new week archives the
        // old one.
        if let previous, !Calendar.current.isDate(previous.weekStart, inSameDayAs: current.weekStart) {
            let archiveKey = "history|\(key)|\(Int(previous.weekStart.timeIntervalSince1970))"
            weeklyPlans[archiveKey] = previous
        }
        saveWeek(current, for: childID, cause: .planner)
    }

    /// Whether to ask "How did it go?" right after `activity` is ticked: only with Smart planning (or in the pilot,
    /// where both plans need the answers) and the setting on, and only for a finished task without both answers yet.
    func asksFeedbackAfterTicking(_ activity: WeekActivity) -> Bool {
        (preferences.smartPlanning || pilot.enrollment != nil) && preferences.askAfterTicking && activity.needsFeedback
    }

    /// Saves a change to an archived week (completing an older task from Progress or the syllabus) and logs it.
    func saveArchivedWeek(_ plan: WeeklyPlan, key: String, for childID: Child.ID) {
        learningEvents.record(LearningEvent.changes(from: weeklyPlans[key], to: plan, childID: childID, cause: .family),
                              for: childID)
        weeklyPlans[key] = plan
    }

    /// Current occurrences take precedence over any older archived copies.
    func learningPlans(for childID: Child.ID) -> [WeeklyPlan] {
        let key = childID.uuidString
        let history = weeklyPlans.filter { $0.key.hasPrefix("history|\(key)|") }
            .map(\.value).sorted { $0.weekStart > $1.weekStart }
        return weeklyPlans[key].map { [$0] + history } ?? history
    }

    /// Ticks a syllabus topic complete, or takes it back, straight from the syllabus page.
    /// Activities already tied to the topic follow it; a topic with none gets one completed entry for today.
    @discardableResult
    func setSyllabusTopicCompleted(_ topic: SyllabusTopic, subject: SyllabusSubject,
                                   completed: Bool, for childID: Child.ID) -> Bool {
        guard let child = children.first(where: { $0.id == childID }),
              MockData.syllabus(for: child).contains(where: { $0.id == subject.id && $0.topics.contains(topic) }) else { return false }
        let childKey = childID.uuidString
        let subjectKey = NIOSSyllabus.subjectKey(subject.name)
        func isLinked(_ activity: WeekActivity) -> Bool {
            activity.syllabusTopicID == topic.id && NIOSSyllabus.subjectKey(activity.subject) == subjectKey
        }
        var foundLinked = false
        let keys = [childKey] + weeklyPlans.keys.filter { $0.hasPrefix("history|\(childKey)|") }.sorted()
        for key in keys {
            guard var plan = weeklyPlans[key] else { continue }
            var changed = false
            if completed {
                for index in plan.activities.indices where isLinked(plan.activities[index]) {
                    foundLinked = true
                    if !plan.activities[index].isDone { plan.activities[index].setCompleted(true); changed = true }
                }
            } else {
                for index in plan.activities.indices.reversed() where isLinked(plan.activities[index]) && plan.activities[index].isDone {
                    foundLinked = true
                    if plan.activities[index].isQuickCompletion == true { plan.activities.remove(at: index) }
                    else { plan.activities[index].setCompleted(false) }
                    changed = true
                }
            }
            if changed { if key == childKey { saveWeek(plan, for: childID) } else { saveArchivedWeek(plan, key: key, for: childID) } }
        }
        guard completed, !foundLinked else { return true }
        prepareHomeWeek(for: childID)
        guard var plan = weeklyPlans[childKey] else { return false }
        let today = Calendar.current.startOfDay(for: .now)
        var activity = WeekActivity(title: topic.title, subject: subject.name,
                                    date: max(plan.weekStart, min(today, plan.weekEnd)), syllabusTopicID: topic.id)
        activity.isSyllabusGenerated = false
        activity.isQuickCompletion = true
        let existing = Set(plan.activities.map(\.id))
        plan.add(activity)
        for index in plan.activities.indices where !existing.contains(plan.activities[index].id) {
            plan.activities[index].setCompleted(true)
        }
        saveWeek(plan, for: childID)
        return true
    }

    /// Completion from a historical chart updates that saved week without replacing the current plan.
    @discardableResult
    func toggleLearningActivity(_ id: WeekActivity.ID, for childID: Child.ID) -> WeeklyPlan? {
        updateLearningActivity(id, for: childID) { $0.setCompleted(!$0.isDone) }
    }

    /// Sets whether a task is done (a tick from a widget, at the time it was made).
    @discardableResult
    func setLearningActivity(_ id: WeekActivity.ID, done: Bool, at date: Date, for childID: Child.ID) -> WeeklyPlan? {
        updateLearningActivity(id, for: childID) { $0.setCompleted(done, at: date) }
    }

    /// Stores how long a completed task took and how hard it felt, in whichever week holds it.
    @discardableResult
    func setFeedback(timeTaken: TimeTaken?, difficulty: TaskDifficulty?,
                     for id: WeekActivity.ID, childID: Child.ID) -> WeeklyPlan? {
        updateLearningActivity(id, for: childID) { activity in
            guard activity.isDone else { return }
            activity.timeTaken = timeTaken
            activity.difficulty = difficulty
        }
    }

    /// Changes one activity in the current week or an archived one, saving and logging the change.
    private func updateLearningActivity(_ id: WeekActivity.ID, for childID: Child.ID,
                                        _ change: (inout WeekActivity) -> Void) -> WeeklyPlan? {
        let childKey = childID.uuidString
        let keys = [childKey] + weeklyPlans.keys.filter { $0.hasPrefix("history|\(childKey)|") }.sorted()
        for key in keys {
            guard var plan = weeklyPlans[key], let index = plan.activities.firstIndex(where: { $0.id == id }) else { continue }
            change(&plan.activities[index])
            if key == childKey { saveWeek(plan, for: childID) }
            else { saveArchivedWeek(plan, key: key, for: childID) }
            return plan
        }
        return nil
    }
}
