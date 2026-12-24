import Foundation

/// Checks a planned week against the rules every planning engine must keep. A week from the adaptive engine that
/// breaks a rule is replaced by the rule-based week (`Docs/AdaptivePlanner-HybridPlan.md`, section 4).
///
/// Only auto-planned tasks are judged: what the family made or completed is theirs, even when it breaks a rule.
struct PlanValidator {
    enum Rule: String, CaseIterable {
        /// An auto-planned task names a topic that is not in the child's verified syllabus.
        case unknownTopic
        /// An auto-planned task falls on a day that is not one of the child's learning days.
        case offLearningDay
        /// A day with auto-planned tasks is longer than the child's hours per day.
        case overDailyTime
        /// The planner asks for parent help on a day that already needs more than the parent's support hours.
        case overSupportTime
        /// A subject the family chose has no task at all this week.
        case subjectMissing
        /// A subject's auto-planned new topics do not follow syllabus order through the week (revision goes back on
        /// purpose, so it is not judged).
        case outOfSyllabusOrder
        /// The same topic is auto-planned twice, or again as new work after it was completed.
        case repeatedTopic
        /// A revision task names a topic the child has not finished yet.
        case revisionOfUnfinishedTopic
        /// More than `PlanningConfig.maxRevisionShare` of the week's tasks, and of its tasks still to do, are revision.
        case tooMuchRevision
        /// A completed or family-made task from the earlier version of the week was changed or dropped.
        case familyTaskChanged
    }

    struct Issue: Equatable, CustomStringConvertible {
        let rule: Rule
        /// Short day name ("Mon") when the issue belongs to one day.
        let day: String?
        let detail: String

        var description: String {
            let place = day.map { " [\($0)]" } ?? ""
            return "\(rule.rawValue)\(place): \(detail)"
        }
    }

    /// Every rule the week breaks. Empty when the plan is fine.
    /// - Parameters:
    ///   - previous: the week before planning ran, to confirm the family's tasks came through unchanged.
    ///   - completedTopicIDs: topics completed in any week, which must not be planned again as new work.
    func issues(in plan: WeeklyPlan, for child: Child, previous: WeeklyPlan? = nil,
                completedTopicIDs: Set<String> = []) -> [Issue] {
        var issues = dayIssues(in: plan, for: child)
        issues += WeeklyPlan.dayNames.flatMap { timeIssues(on: $0, in: plan, for: child) }
        issues += missingSubjects(in: plan, for: child)
        issues += topicIssues(in: plan, for: child, completedTopicIDs: completedTopicIDs)
        issues += orderIssues(in: plan, for: child)
        issues += revisionShareIssues(in: plan)
        if let previous { issues += familyTaskIssues(in: plan, previous: previous) }
        return issues
    }

    private func issue(_ rule: Rule, _ task: WeekActivity, in plan: WeeklyPlan) -> Issue {
        Issue(rule: rule, day: plan.day(for: task.date), detail: "\(task.subject): \(task.title)")
    }

    // MARK: - Days and time

    private func dayIssues(in plan: WeeklyPlan, for child: Child) -> [Issue] {
        plan.activities
            .filter { $0.isAutoPlanned && !child.learningDays.contains(plan.day(for: $0.date)) }
            .map { issue(.offLearningDay, $0, in: plan) }
    }

    private func timeIssues(on day: String, in plan: WeeklyPlan, for child: Child) -> [Issue] {
        let tasks = plan.activities(on: day)
        let plannedTasks = tasks.filter(\.isAutoPlanned)
        guard !plannedTasks.isEmpty else { return [] }
        var issues: [Issue] = []

        let minutes = tasks.totalMinutes
        let availableMinutes = child.hoursPerDay * 60
        if minutes > availableMinutes {
            issues.append(Issue(rule: .overDailyTime, day: day,
                                detail: "\(minutes) min planned, \(availableMinutes) min available"))
        }

        // Help the family put on their own tasks is theirs; only help the planner added can break this rule.
        let help = tasks.totalHelpMinutes
        let availableHelp = child.supportHours * 60
        if help > availableHelp, plannedTasks.totalHelpMinutes > 0 {
            issues.append(Issue(rule: .overSupportTime, day: day,
                                detail: "\(help) min of help planned, \(availableHelp) min available"))
        }
        return issues
    }

    // MARK: - Subjects and topics

    private func missingSubjects(in plan: WeeklyPlan, for child: Child) -> [Issue] {
        guard !child.learningDays.isEmpty else { return [] }
        let subjectsInWeek = Set(plan.activities.map { LearningProgress.subjectKey($0.subject) })
        return child.subjectsToPlan
            .filter { !subjectsInWeek.contains(LearningProgress.subjectKey($0)) }
            .map { Issue(rule: .subjectMissing, day: nil, detail: $0) }
    }

    private func topicIssues(in plan: WeeklyPlan, for child: Child, completedTopicIDs: Set<String>) -> [Issue] {
        var issues: [Issue] = []
        var seen: Set<String> = []
        for task in plan.activities where task.isAutoPlanned {
            guard let topicID = task.syllabusTopicID else { continue }
            let subjectTopics = NIOSSyllabus.planningTopics(for: task.subject, level: child.level)
            if !subjectTopics.contains(where: { $0.id == topicID }) {
                issues.append(Issue(rule: .unknownTopic, day: plan.day(for: task.date), detail: "\(task.subject): \(topicID)"))
            }

            let isFinished = completedTopicIDs.contains(topicID)
            let isRepeat = !seen.insert(topicID).inserted
            if isRepeat || (isFinished && !task.isRevision) { issues.append(issue(.repeatedTopic, task, in: plan)) }
            if task.isRevision && !isFinished { issues.append(issue(.revisionOfUnfinishedTopic, task, in: plan)) }
        }
        return issues
    }

    private func orderIssues(in plan: WeeklyPlan, for child: Child) -> [Issue] {
        let newTasks = plan.activities.filter { $0.isAutoPlanned && $0.syllabusTopicID != nil && !$0.isRevision }
        let tasksBySubject = Dictionary(grouping: newTasks) { LearningProgress.subjectKey($0.subject) }
        var issues: [Issue] = []
        for tasks in tasksBySubject.values {
            let topicIDs = NIOSSyllabus.planningTopics(for: tasks[0].subject, level: child.level).map(\.id)
            let inDayOrder = tasks.sorted {
                Calendar.current.startOfDay(for: $0.date) < Calendar.current.startOfDay(for: $1.date)
            }
            var furthest = -1
            for task in inDayOrder {
                guard let position = topicIDs.firstIndex(where: { $0 == task.syllabusTopicID }) else { continue }
                if position < furthest { issues.append(issue(.outOfSyllabusOrder, task, in: plan)) }
                furthest = max(furthest, position)
            }
        }
        return issues
    }

    // MARK: - Revision and family tasks

    /// Over the cap only when both the whole week and the tasks still to do are: a lone leftover revision on a weekend
    /// is fine, and so is a week whose finished tasks happened to be mostly revision.
    private func revisionShareIssues(in plan: WeeklyPlan) -> [Issue] {
        func isOverShare(_ tasks: [WeekActivity]) -> Bool {
            Double(tasks.filter(\.isRevision).count) > PlanningConfig.maxRevisionShare * Double(tasks.count)
        }
        guard isOverShare(plan.activities), isOverShare(plan.activities.filter(\.isAutoPlanned)) else { return [] }
        let revisions = plan.activities.filter(\.isRevision).count
        return [Issue(rule: .tooMuchRevision, day: nil,
                      detail: "\(revisions) of \(plan.activities.count) tasks this week are revision")]
    }

    private func familyTaskIssues(in plan: WeeklyPlan, previous: WeeklyPlan) -> [Issue] {
        previous.activities
            .filter { !$0.isAutoPlanned && !plan.activities.contains($0) }
            .map { issue(.familyTaskChanged, $0, in: previous) }
    }
}
