import Foundation

/// Everything the task page shows. Home and Progress fill it from a planned task, the syllabus from a topic.
struct TaskDetailContent {
    var subject: String
    var title: String
    /// Picks the colours in `SubjectCardPalette`, so the page matches the card it was opened from.
    var paletteIndex: Int
    /// "Revision" beside the subject. Nil for new learning.
    var typeLabel: String?
    /// A line under the title: the chapter, or a friendly name written on this device.
    var detail: String?
    var detailSymbol = "book.closed"

    var isDone: Bool
    var statusText: String
    var statusSymbol: String
    /// Nil hides the time tiles.
    var minutes: Int?
    var helpMinutes: Int?

    var overview: String
    /// Says that the description was written on this device. Nil for built-in text.
    var guideSource: String?
    var stepsTitle = "Try it step by step"
    var steps: [String]
    var materialsTitle = "What you’ll need"
    var materials: String
    var materialsSymbol = "backpack"
    /// The official NIOS page.
    var link: URL?

    /// The family's answers to "How did it go?".
    var timeTaken: TimeTaken?
    var difficulty: TaskDifficulty?

    /// Shows the family's own steps and notes in place of the suggested ones. Empty ones change nothing.
    mutating func useOwn(steps ownSteps: [String], notes: String) {
        if !ownSteps.isEmpty {
            stepsTitle = "Your steps"
            steps = ownSteps
        }
        if !notes.isBlank {
            materialsTitle = "Your notes"
            materials = notes
            materialsSymbol = "note.text"
        }
    }

    /// The steps a family typed in, one on each line.
    static func lines(of text: String) -> [String] {
        text.split(whereSeparator: \.isNewline).map(\.trimmed).filter { !$0.isEmpty }
    }
}

// MARK: - From a planned task

extension TaskDetailContent {
    /// `written` is the guide the on-device model wrote for this topic. It takes the place of the built-in one.
    init(activity: WeekActivity, paletteIndex: Int, written: TopicGuide? = nil, isWriting: Bool = false) {
        let builtIn = ActivityGuide.suggested(for: activity)
        self.init(subject: activity.subject, title: activity.title, paletteIndex: paletteIndex,
                  typeLabel: activity.taskType?.label, detailSymbol: "sparkles",
                  isDone: activity.isDone, statusText: Self.status(of: activity),
                  statusSymbol: activity.isDone ? "checkmark" : "clock",
                  minutes: activity.minutes, helpMinutes: activity.helpMinutes,
                  overview: written?.overview ?? builtIn.overview, steps: written?.steps ?? builtIn.steps,
                  materials: written?.materials ?? builtIn.materials,
                  timeTaken: activity.timeTaken, difficulty: activity.difficulty)

        let ownSteps = Self.lines(of: activity.smallSteps)
        useOwn(steps: ownSteps, notes: activity.notes)
        if let written {
            guideSource = "Written on this iPhone for this topic"
            if ownSteps.isEmpty { detail = written.childTitle }
        } else {
            if isWriting { guideSource = "Writing a description on this iPhone…" }
            // A written guide for a revision says so itself. The built-in text needs this line.
            if activity.isRevision && ownSteps.isEmpty {
                overview = "Going back over a topic already finished, so it stays fresh. \(overview)"
            }
        }
    }

    /// "To do · 9:30" or "Completed · 10:15", without the time when it isn't known.
    private static func status(of activity: WeekActivity) -> String {
        let time = activity.isDone ? activity.completedAt : activity.time
        return [activity.isDone ? "Completed" : "To do", time?.formatted(date: .omitted, time: .shortened)]
            .compactMap(\.self).joined(separator: " · ")
    }
}
