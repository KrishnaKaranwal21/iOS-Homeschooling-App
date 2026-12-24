import Foundation

// MARK: - TimeTaken

/// The family's quick answer to "how long did it take?", compared with the planned minutes.
enum TimeTaken: String, Codable, CaseIterable, Identifiable {
    case less, aboutRight, more
    var id: String { rawValue }

    var title: String {
        switch self {
        case .less: "Quicker"
        case .aboutRight: "About right"
        case .more: "Took longer"
        }
    }
}

// MARK: - TaskDifficulty

/// How hard the task felt.
enum TaskDifficulty: String, Codable, CaseIterable, Identifiable {
    case easy, okay, hard
    var id: String { rawValue }

    var title: String {
        switch self {
        case .easy: "Easy"
        case .okay: "Okay"
        case .hard: "Hard"
        }
    }
}

// MARK: - RatedBy

/// Who answered "How did it go?". The app is used by parents only, so this is always the parent for now.
enum RatedBy: String, Codable {
    case parent, child
}

// MARK: - PlanChangeCause

/// Who changed a week. A task the family removes says "too much" or "not this"; one the planner drops after a
/// profile edit says nothing about the child, so the two are logged differently.
enum PlanChangeCause {
    case family, planner
}

// MARK: - LearningEvent

/// One entry in a child's on-device learning log, the evidence the adaptive planner learns from.
/// The encoded shape is `MLBackend/schema/learning_event.schema.json`; change both together.
struct LearningEvent: Codable, Equatable, Identifiable {
    enum Kind: String, Codable {
        /// A task was added to a week (or re-planned by the planner, with its latest day and minutes).
        case planned
        case completed
        case uncompleted
        /// The family removed the task from its day.
        case removed
        /// The planner dropped the task, for example after the learning days changed.
        case withdrawn
        /// A removed task was put back (undo).
        case restored
        /// The family moved the task to another day.
        case moved
        /// The family changed the planned minutes.
        case minutesEdited
        /// The family said how long it took.
        case timeReported
        /// The family said how hard it was.
        case rated
    }

    enum Source: String, Codable {
        case rules, adaptive, family, syllabusTick
    }

    static let currentSchemaVersion = 1

    var schemaVersion = LearningEvent.currentSchemaVersion
    var id = UUID()
    var childID: UUID
    var kind: Kind
    let occurredAt: Date
    let taskID: UUID
    var subject: String? = nil
    var topicID: String? = nil
    /// Local calendar day, "yyyy-MM-dd".
    var scheduledDate: String? = nil
    var plannedMinutes: Int? = nil
    var helpMinutes: Int? = nil
    var source: Source? = nil
    var actualMinutes: Int? = nil
    var actualEstimate: TimeTaken? = nil
    var fromDate: String? = nil
    var toDate: String? = nil
    var oldMinutes: Int? = nil
    var newMinutes: Int? = nil
    var rating: TaskDifficulty? = nil
    /// Who gave the rating (kind = rated).
    var ratedBy: RatedBy? = nil
    /// New learning, revision or practice. Absent for tasks without a type (older plans, which are new learning).
    var taskType: TaskType? = nil
}

// MARK: - Recording changes

extension LearningEvent {
    /// Local calendar day as "yyyy-MM-dd", the schema's `date` format.
    static func day(_ date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    init(_ kind: Kind, for activity: WeekActivity, childID: UUID, at date: Date) {
        self.init(childID: childID, kind: kind, occurredAt: date, taskID: activity.id,
                  subject: activity.subject, topicID: activity.syllabusTopicID,
                  scheduledDate: Self.day(activity.date), plannedMinutes: activity.minutes,
                  helpMinutes: activity.helpMinutes, taskType: activity.taskType)
    }

    /// Where a newly seen task came from, judged from the task itself.
    static func source(of activity: WeekActivity) -> Source {
        if activity.isQuickCompletion == true { return .syllabusTick }
        if activity.isPlannedByModel == true { return .adaptive }
        if activity.isSyllabusGenerated == true || activity.isAutoPlanned { return .rules }
        return .family
    }

    /// The events that turn `old` into `new`. A plan for another calendar week counts as no plan, so starting a
    /// new week logs its tasks as planned and does not log last week's tasks as removed.
    static func changes(from old: WeeklyPlan?, to new: WeeklyPlan, childID: UUID,
                        cause: PlanChangeCause, now: Date = .now) -> [LearningEvent] {
        var oldActivities: [WeekActivity] = []
        if let old, Calendar.current.isDate(old.weekStart, inSameDayAs: new.weekStart) {
            oldActivities = old.activities
        }
        let oldByID = Dictionary(oldActivities.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var events: [LearningEvent] = []

        for activity in new.activities {
            if let previous = oldByID[activity.id] {
                events += planEdits(from: previous, to: activity, childID: childID, cause: cause, now: now)
                events += outcomeChanges(from: previous, to: activity, childID: childID, now: now)
            } else {
                events.append(planned(activity, source: source(of: activity), childID: childID, now: now))
                if activity.isDone {
                    events.append(LearningEvent(.completed, for: activity, childID: childID, at: activity.completedAt ?? now))
                }
            }
        }

        let newIDs = Set(new.activities.map(\.id))
        let kind: Kind = cause == .family ? .removed : .withdrawn
        for activity in oldActivities where !newIDs.contains(activity.id) {
            events.append(LearningEvent(kind, for: activity, childID: childID, at: now))
        }
        return events
    }

    private static func planned(_ activity: WeekActivity, source: Source, childID: UUID, now: Date) -> LearningEvent {
        var event = LearningEvent(.planned, for: activity, childID: childID, at: now)
        event.source = source
        return event
    }

    /// Events for a task whose day, length or topic changed. The planner's changes are logged as one new `planned`
    /// event; the family's are logged one by one, because each says something about the child.
    private static func planEdits(from previous: WeekActivity, to activity: WeekActivity, childID: UUID,
                                  cause: PlanChangeCause, now: Date) -> [LearningEvent] {
        let isMoved = !Calendar.current.isDate(previous.date, inSameDayAs: activity.date)
        let isResized = previous.minutes != activity.minutes
        let hasNewTopic = previous.syllabusTopicID != activity.syllabusTopicID
            || (previous.taskType ?? .new) != (activity.taskType ?? .new)

        if cause == .planner {
            guard isMoved || isResized || hasNewTopic else { return [] }
            return [planned(activity, source: source(of: activity), childID: childID, now: now)]
        }

        var events: [LearningEvent] = []
        if hasNewTopic {
            events.append(planned(activity, source: .family, childID: childID, now: now))
        }
        if isMoved {
            var event = LearningEvent(.moved, for: activity, childID: childID, at: now)
            event.fromDate = day(previous.date)
            event.toDate = day(activity.date)
            events.append(event)
        }
        if isResized {
            var event = LearningEvent(.minutesEdited, for: activity, childID: childID, at: now)
            event.oldMinutes = previous.minutes
            event.newMinutes = activity.minutes
            events.append(event)
        }
        return events
    }

    /// Events for a task that was finished or undone, or that got a "How did it go?" answer.
    private static func outcomeChanges(from previous: WeekActivity, to activity: WeekActivity,
                                       childID: UUID, now: Date) -> [LearningEvent] {
        var events: [LearningEvent] = []
        if activity.isDone && !previous.isDone {
            events.append(LearningEvent(.completed, for: activity, childID: childID, at: activity.completedAt ?? now))
        }
        if previous.isDone && !activity.isDone {
            events.append(LearningEvent(.uncompleted, for: activity, childID: childID, at: now))
        }
        if let timeTaken = activity.timeTaken, timeTaken != previous.timeTaken {
            var event = LearningEvent(.timeReported, for: activity, childID: childID, at: now)
            event.actualEstimate = timeTaken
            events.append(event)
        }
        if let difficulty = activity.difficulty, difficulty != previous.difficulty {
            var event = LearningEvent(.rated, for: activity, childID: childID, at: now)
            event.rating = difficulty
            event.ratedBy = .parent
            events.append(event)
        }
        return events
    }
}
