import Foundation

/// Weekly plans, shared by Home, the week planner, Progress and the Syllabus tab.
///
/// `weeklyPlans` keeps every saved week under a text key. A child's current week is saved under the child's id, a past
/// week under "history|<child's id>|<start of that week>".
extension AppState {
    // MARK: - Finding weeks

    /// The child's saved plan for this week, if there is one.
    func currentWeek(for childID: Child.ID) -> WeeklyPlan? {
        weeklyPlans[childID.uuidString]
    }

    /// All saved weeks of a child: the current one, then the past ones from newest to oldest. The current week comes
    /// first because its tasks are the ones that count if a past week still has an old copy of them.
    func learningPlans(for childID: Child.ID) -> [WeeklyPlan] {
        let pastWeeks = pastWeekKeys(for: childID)
            .compactMap { weeklyPlans[$0] }
            .sorted { $0.weekStart > $1.weekStart }
        guard let current = currentWeek(for: childID) else { return pastWeeks }
        return [current] + pastWeeks
    }

    /// The syllabus topics the child has finished, in any week.
    func completedTopicIDs(for childID: Child.ID) -> Set<String> {
        let finishedTasks = learningPlans(for: childID).flatMap(\.activities).filter(\.isDone)
        return Set(finishedTasks.compactMap(\.syllabusTopicID))
    }

    /// The keys of all the child's saved weeks, the current week first.
    func weekKeys(for childID: Child.ID) -> [String] {
        [childID.uuidString] + pastWeekKeys(for: childID)
    }

    private func pastWeekKeys(for childID: Child.ID) -> [String] {
        let prefix = pastWeekPrefix(for: childID)
        return weeklyPlans.keys.filter { $0.hasPrefix(prefix) }.sorted()
    }

    private func pastWeekPrefix(for childID: Child.ID) -> String {
        "history|\(childID.uuidString)|"
    }

    // MARK: - Saving weeks

    /// Saves the child's current week and brings their reminders up to date.
    /// `cause` says who made the change, the family or the planner; it goes into the learning log.
    func saveWeek(_ plan: WeeklyPlan, for childID: Child.ID, cause: PlanChangeCause = .family) {
        storeWeek(plan, key: childID.uuidString, for: childID, cause: cause)
        if let child = findChild(childID) {
            Task { await WeekReminders.sync(plan: plan, child: child) }
        }
    }

    /// Saves a change the family made to one of the child's weeks, which can also be a past one.
    func saveFamilyChange(_ plan: WeeklyPlan, key: String, for childID: Child.ID) {
        if key == childID.uuidString {
            saveWeek(plan, for: childID)
        } else {
            storeWeek(plan, key: key, for: childID, cause: .family)
        }
    }

    private func storeWeek(_ plan: WeeklyPlan, key: String, for childID: Child.ID, cause: PlanChangeCause) {
        // Logged first, because the log compares the new week with the one saved before it.
        let changes = LearningEvent.changes(from: weeklyPlans[key], to: plan, childID: childID, cause: cause)
        learningEvents.record(changes, for: childID)
        weeklyPlans[key] = plan
    }

    /// Forgets every saved week of these children.
    func removeWeeks(of childIDs: [Child.ID]) {
        let keys = Set(childIDs.flatMap { weekKeys(for: $0) })
        weeklyPlans = weeklyPlans.filter { !keys.contains($0.key) }
    }

    // MARK: - Planning

    /// Adds a day to the child's usual learning days. Its tasks are planned separately. Returns the date it falls on.
    @discardableResult
    func addLearningDay(_ day: String, for childID: Child.ID) -> Date? {
        guard let index = children.firstIndex(where: { $0.id == childID }) else { return nil }
        var plan = currentWeek(for: childID) ?? .firstWeek(for: children[index])
        guard plan.includeLearningDay(day) else { return nil }
        children[index].learningDays.insert(day)
        saveWeek(plan, for: childID)
        return plan.date(for: day)
    }

    /// What the planner has learned about a child from their learning log.
    func learnerProfile(for childID: Child.ID, today: Date = .now) -> LearnerProfile {
        LearnerProfile(events: learningEvents.events(for: childID), now: today)
    }

    /// The adaptive planner when Smart planning is on, otherwise the rule-based one. The adaptive planner also keeps to
    /// the rules until it knows the child well enough.
    func planEngine(for child: Child, today: Date = .now) -> any PlanEngine {
        guard usesAdaptivePlanning(child.id) else { return RuleBasedPlanEngine() }
        return AdaptivePlanEngine(profile: learnerProfile(for: child.id, today: today), today: today)
    }

    /// Makes sure the child has a plan for this calendar week, and keeps the week before it as a past week.
    /// With Smart planning the coming days are also planned again once a day, so they take in what was missed.
    func prepareHomeWeek(for childID: Child.ID, today: Date = .now) {
        guard let child = findChild(childID) else { return }
        pilot.includeNewChildren(children.map(\.id), on: today)

        let previous = currentWeek(for: childID)
        let completedTopics = completedTopicIDs(for: childID)
        let engine = planEngine(for: child, today: today)
        var week = WeeklyPlan.homeWeek(for: child, savedPlan: previous, now: today, completedTopicIDs: completedTopics,
                                       engine: engine)
        if replansDaily(with: engine), !week.wasReplanned(on: today) {
            week = week.reconciled(with: child, completedTopicIDs: completedTopics, engine: engine)
            week.replannedOn = Calendar.current.startOfDay(for: today)
        }
        guard week != previous else { return }

        if let previous, !Calendar.current.isDate(previous.weekStart, inSameDayAs: week.weekStart) {
            keepAsPastWeek(previous, for: childID)
        }
        saveWeek(week, for: childID, cause: .planner)
    }

    /// Only the adaptive planner plans again every day, and only once it knows the child well enough.
    private func replansDaily(with engine: any PlanEngine) -> Bool {
        guard let adaptive = engine as? AdaptivePlanEngine else { return false }
        return adaptive.profile.hasEnoughHistory
    }

    private func keepAsPastWeek(_ plan: WeeklyPlan, for childID: Child.ID) {
        let start = Int(plan.weekStart.timeIntervalSince1970)
        weeklyPlans[pastWeekPrefix(for: childID) + "\(start)"] = plan
    }
}
