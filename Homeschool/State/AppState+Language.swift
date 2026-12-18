import Foundation

/// On-device wording: task guides and the plan note (`Services/Language`). Everything here is optional; without the
/// model the app shows its built-in text.
extension AppState {
    /// The written guide for a task, when one exists.
    func topicGuide(for activity: WeekActivity, child: Child) -> TopicGuide? {
        TopicGuideRequest(activity: activity, child: child).flatMap { generatedText.guide(for: $0) }
    }

    /// True while the guide for this task is being written.
    func isWritingGuide(for activity: WeekActivity, child: Child) -> Bool {
        TopicGuideRequest(activity: activity, child: child).map { generatedText.isWriting($0) } ?? false
    }

    /// Writes the guide for one task if it is missing (a task page was opened).
    func prepareTopicGuide(for activity: WeekActivity, child: Child) async {
        guard let request = TopicGuideRequest(activity: activity, child: child) else { return }
        await generatedText.prepare([request])
    }

    /// Writes guides ahead for the next pending syllabus tasks, so task pages open with them ready.
    func prepareTopicGuides(for childID: Child.ID, today: Date = .now, limit: Int = 8) {
        guard let child = children.first(where: { $0.id == childID }), let plan = weeklyPlans[childID.uuidString] else { return }
        let start = Calendar.current.startOfDay(for: today)
        let requests = plan.activities
            .filter { !$0.isDone && $0.date >= start }
            .sorted { $0.date < $1.date }
            .compactMap { TopicGuideRequest(activity: $0, child: child) }
        Task { await generatedText.prepare(Array(requests.prefix(limit))) }
    }

    /// "Why this plan" for the coming days, once Smart planning has learned enough about the child.
    func planNoteFacts(for childID: Child.ID, today: Date = .now) -> PlanNoteFacts? {
        guard usesAdaptivePlanning(childID), let child = children.first(where: { $0.id == childID }),
              let plan = weeklyPlans[childID.uuidString] else { return nil }
        let profile = learnerProfile(for: childID, today: today)
        // The same blended chance the planner used, so the note explains what it really did.
        let subjects = max(1, Set(child.subjectNames + NIOSSyllabus.selectedSubjects(for: child).map(\.name)).count)
        let base = min(PlanningConfig.maxTaskMinutes, max(PlanningConfig.minTaskMinutes, (child.hoursPerDay * 60 / subjects / 5) * 5))
        let completion: (String) -> Double = { subject in
            guard let predictor = LearnerPredictor.shared else { return profile.completionProbability(subject: subject) }
            let features = LearnerFeatures(profile: profile, subject: subject, date: today, plannedMinutes: base,
                                           helpMinutes: child.supportHours > 0 ? min(15, base) : 0,
                                           dayTasks: min(PlanningConfig.maxTasksPerDay, subjects),
                                           dayMinutes: child.hoursPerDay * 60, examDate: child.examDate, calendar: .current)
            return predictor.outcome(for: features, profile: profile, subject: subject).completion
        }
        return PlanNoteFacts.make(child: child, plan: plan, profile: profile, today: today, completion: completion)
    }
}
