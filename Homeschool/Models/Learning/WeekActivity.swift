import Foundation

// MARK: - WeekActivity

/// One dated task in a child's week, such as "Fractions" on Tuesday.
///
/// The optional fields were added over time, so they are nil in weeks saved by older versions of the app.
struct WeekActivity: Identifiable, Codable, Equatable {
    var id = UUID()
    var title = ""
    var subject = "Coding"
    var date: Date
    /// The start time, if the family set one.
    var time: Date? = nil
    var minutes = 45
    /// How long a parent helps.
    var helpMinutes = 15
    var repeatRule: ActivityRepeat = .never
    var reminder = false
    var smallSteps = ""
    var notes = ""
    var isDone = false
    var completedAt: Date? = nil
    /// The NIOS topic this task is about.
    var syllabusTopicID: String? = nil
    /// True when the planner made the task from a syllabus topic, false when the family made it.
    var isSyllabusGenerated: Bool? = nil
    /// Made by ticking a topic's circle on the syllabus page, so un-ticking it removes it again.
    var isQuickCompletion: Bool? = nil
    /// The family's answer to "how long did it take?" once the task is done. Cleared if it is undone.
    var timeTaken: TimeTaken? = nil
    /// How hard the task felt, once it is done. Cleared if it is undone.
    var difficulty: TaskDifficulty? = nil
    /// Planned by the adaptive planner rather than the rules; logged as `source: adaptive`.
    var isPlannedByModel: Bool? = nil
    /// New learning, revision or past-paper practice. Nil means new learning.
    var taskType: TaskType? = nil
    /// The family moved this task to its day on purpose ("Take today off"), so planners leave it there.
    var isPinned: Bool? = nil

    /// A planned revision of a topic the child has already finished.
    var isRevision: Bool { taskType == .revision }

    /// A finished task still missing one of the "How did it go?" answers.
    var needsFeedback: Bool { isDone && (timeTaken == nil || difficulty == nil) }

    /// The day a finished task counts for. Older saves have no finish time, so they count for their planned day.
    var creditDate: Date? { isDone ? (completedAt ?? date) : nil }

    /// Time really spent on a finished task, to the nearest 5 minutes: the planned minutes adjusted by the family's
    /// "Time it took" answer. Without an answer it is the planned minutes.
    var learnedMinutes: Int {
        guard let timeTaken else { return minutes }
        let realMinutes = Double(minutes) * PlanningConfig.paceRatio(timeTaken)
        let toNearestFive = Int((realMinutes / 5).rounded()) * 5
        return max(5, toNearestFive)
    }

    /// A pending task the planner made and the family has not changed. These follow the child's profile;
    /// completed and hand-made tasks never do.
    var isAutoPlanned: Bool {
        let isUntouched = !isDone && time == nil && smallSteps.isEmpty && notes.isEmpty && !reminder && isPinned != true
        guard isUntouched else { return false }
        if isSyllabusGenerated == true { return true }

        // Older versions did not mark their tasks, so the title shows whether the planner wrote it.
        guard syllabusTopicID == nil else { return false }
        return TaskIdeas.isStock(title: title, subject: subject)
            || (isSyllabusGenerated == nil && TaskIdeas.isUnlinkedTopicTitle(title, subject: subject))
    }

    /// Whether this task is about the given syllabus topic.
    func isAbout(_ topic: SyllabusTopic, in subject: SyllabusSubject) -> Bool {
        syllabusTopicID == topic.id && NIOSSyllabus.subjectKey(self.subject) == NIOSSyllabus.subjectKey(subject.name)
    }

    mutating func setCompleted(_ completed: Bool, at date: Date = .now) {
        if completed && !isDone { completedAt = date }
        if !completed {
            completedAt = nil
            timeTaken = nil
            difficulty = nil
        }
        isDone = completed
    }
}

// MARK: - Totals

extension [WeekActivity] {
    /// Planned minutes of all these tasks together.
    var totalMinutes: Int { reduce(0) { $0 + $1.minutes } }

    /// Time really spent on all these tasks together (`WeekActivity.learnedMinutes`).
    var totalLearnedMinutes: Int { reduce(0) { $0 + $1.learnedMinutes } }

    /// Minutes of parent help in all these tasks together.
    var totalHelpMinutes: Int { reduce(0) { $0 + $1.helpMinutes } }
}

// MARK: - ActivityRepeat

enum ActivityRepeat: String, Codable, CaseIterable {
    case never = "Does not repeat"
    case learningDays = "Every learning day"
    case daily = "Every day"
}
