import Foundation

/// Checks a planned week against the rules every planning engine must keep. A week from the adaptive engine that
/// breaks a rule is replaced by the rule-based week (`Docs/AdaptivePlanner-HybridPlan.md`, section 4).
///
/// Only auto-planned tasks are judged: what the family made or completed is theirs, even when it breaks a rule.
struct PlanValidator {
    // MARK: - Rule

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

    // MARK: - Issue

    struct Issue: Equatable, CustomStringConvertible {
        let rule: Rule
        /// Short day name ("Mon") when the issue belongs to one day.
        let day: String?
        let detail: String

        var description: String { "\(rule.rawValue)\(day.map { " [\($0)]" } ?? ""): \(detail)" }
    }

    /// The rules to check. All of them by default.
    var rules: Set<Rule> = Set(Rule.allCases)

    // MARK: - Checking

    /// - Parameters:
    ///   - previous: the week before planning ran, to confirm the family's tasks came through unchanged.
    ///   - completedTopicIDs: topics completed in any week, which must not be planned again as new work.
    func issues(in plan: WeeklyPlan, for child: Child, previous: WeeklyPlan? = nil,
                completedTopicIDs: Set<String> = []) -> [Issue] {
        let auto = plan.activities.filter(\.isAutoPlanned)
        var found: [Issue] = []
        func add(_ rule: Rule, _ day: String?, _ detail: String) {
            if rules.contains(rule) { found.append(Issue(rule: rule, day: day, detail: detail)) }
        }

        for activity in auto {
            let day = plan.day(for: activity.date)
            if !child.learningDays.contains(day) {
                add(.offLearningDay, day, "\(activity.subject): \(activity.title)")
            }
            if let topicID = activity.syllabusTopicID,
               NIOSSyllabus.subject(named: activity.subject, level: child.level)?.planningTopics
                   .contains(where: { $0.id == topicID }) != true {
                add(.unknownTopic, day, "\(activity.subject): \(topicID)")
            }
        }

        for day in WeeklyPlan.dayNames {
            let activities = plan.activities(on: day)
            guard activities.contains(where: \.isAutoPlanned) else { continue }
            let minutes = activities.reduce(0) { $0 + $1.minutes }
            if minutes > child.hoursPerDay * 60 {
                add(.overDailyTime, day, "\(minutes) min planned, \(child.hoursPerDay * 60) min available")
            }
            let help = activities.reduce(0) { $0 + $1.helpMinutes }
            // Help the family put on their own tasks is theirs; only help the planner added can break this rule.
            let plannedHelp = activities.filter(\.isAutoPlanned).reduce(0) { $0 + $1.helpMinutes }
            if help > child.supportHours * 60, plannedHelp > 0 {
                add(.overSupportTime, day, "\(help) min of help planned, \(child.supportHours * 60) min available")
            }
        }

        if !child.learningDays.isEmpty {
            let planned = Set(plan.activities.map { LearningProgress.subjectKey($0.subject) })
            let chosen = child.subjectNames + NIOSSyllabus.selectedSubjects(for: child).map(\.name)
            var reported: Set<String> = []
            for subject in chosen {
                let key = LearningProgress.subjectKey(subject)
                if !planned.contains(key), reported.insert(key).inserted { add(.subjectMissing, nil, subject) }
            }
        }

        let calendar = Calendar.current
        let linked = auto.filter { $0.syllabusTopicID != nil && !$0.isRevision }
        for (_, tasks) in Dictionary(grouping: linked, by: { LearningProgress.subjectKey($0.subject) }) {
            guard let topics = NIOSSyllabus.subject(named: tasks[0].subject, level: child.level)?.planningTopics else { continue }
            let ordered = tasks.sorted { calendar.startOfDay(for: $0.date) < calendar.startOfDay(for: $1.date) }
            var last = -1
            for task in ordered {
                guard let index = topics.firstIndex(where: { $0.id == task.syllabusTopicID }) else { continue }
                if index < last {
                    add(.outOfSyllabusOrder, plan.day(for: task.date), "\(task.subject): \(task.title)")
                }
                last = max(last, index)
            }
        }

        var seen: Set<String> = []
        for activity in auto {
            guard let topicID = activity.syllabusTopicID else { continue }
            if (completedTopicIDs.contains(topicID) && !activity.isRevision) || !seen.insert(topicID).inserted {
                add(.repeatedTopic, plan.day(for: activity.date), "\(activity.subject): \(activity.title)")
            }
            if activity.isRevision && !completedTopicIDs.contains(topicID) {
                add(.revisionOfUnfinishedTopic, plan.day(for: activity.date), "\(activity.subject): \(activity.title)")
            }
        }
        // Over the cap only when both the whole week and the tasks still to plan are: a lone leftover revision on a
        // weekend is fine, and so is a week whose finished tasks happened to be mostly revision.
        let revision = plan.activities.filter(\.isRevision).count
        let pendingRevision = auto.filter(\.isRevision).count
        if Double(pendingRevision) > PlanningConfig.maxRevisionShare * Double(auto.count),
           Double(revision) > PlanningConfig.maxRevisionShare * Double(plan.activities.count) {
            add(.tooMuchRevision, nil, "\(revision) of \(plan.activities.count) tasks this week are revision")
        }

        if let previous {
            for activity in previous.activities where !activity.isAutoPlanned {
                if !plan.activities.contains(activity) {
                    add(.familyTaskChanged, previous.day(for: activity.date), "\(activity.subject): \(activity.title)")
                }
            }
        }
        return found
    }
}
