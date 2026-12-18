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
        return PlanNoteFacts.make(child: child, plan: plan, profile: learnerProfile(for: childID, today: today), today: today)
    }
}
